//! RLC : le lecteur et sa fenêtre. VLC dessine l'image, l'interface est posée dessus.
#![windows_subsystem = "windows"]
mod art;
mod convert;
mod library;
mod more;
mod keys;
mod net;
mod peek;
mod panel;
mod pics;
mod prefs;
mod pylon;
mod shelf;
mod stage;
mod store;
mod vlc;
use slint::winit_030::{winit, EventResult, WinitWindowAccessor};
use slint::{ComponentHandle, Image, ModelRc, Timer, TimerMode, VecModel};
use std::cell::{Cell, RefCell};
use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::rc::Rc;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering::SeqCst};
use std::sync::{Arc, Mutex};
use std::thread::JoinHandle;
use std::time::{Duration, Instant};
use vlc::{Kind, State, Vlc};
use windows::Win32::System::Power::*;
slint::include_modules!();

const VIDEO: [&str; 22] = ["mp4", "mkv", "avi", "mov", "webm", "wmv", "flv", "m4v", "mpg", "mpeg", "ts", "m2ts", "mts", "3gp", "ogv", "vob", "asf", "divx", "f4v", "mxf", "rmvb", "rm"];
const AUDIO: [&str; 12] = ["mp3", "flac", "wav", "ogg", "opus", "m4a", "aac", "wma", "aiff", "ape", "ac3", "mka"];
const SUBS: [&str; 8] = ["srt", "ass", "ssa", "vtt", "sub", "idx", "sup", "txt"];
fn is(p: &Path, l: &[&str]) -> bool { p.extension().is_some_and(|e| l.contains(&e.to_string_lossy().to_lowercase().as_str())) }
fn sound(p: &Path) -> bool { let s = p.to_string_lossy(); if net::url(&s) { net::ends(&s, &AUDIO) } else { is(p, &AUDIO) } }
/// Un fichier présent, ou une adresse.
fn alive(p: &Path) -> bool { net::url(&p.to_string_lossy()) || p.exists() }
fn clock(ms: i64) -> String { let s = ms / 1000; format!("{:02}:{:02}:{:02}", s / 3600, s / 60 % 60, s % 60) }
/// Clé de tri « naturelle » : Épisode 2 avant Épisode 10.
fn natural(s: &str) -> Vec<(u64, String)> {
    let mut out: Vec<(u64, String)> = vec![(0, String::new())];
    for c in s.to_lowercase().chars() {
        if let Some(d) = c.to_digit(10) {
            if !out.last().unwrap().1.is_empty() { out.push((0, String::new())) }
            let l = out.last_mut().unwrap(); l.0 = l.0.saturating_mul(10).saturating_add(d as u64);
        } else { out.last_mut().unwrap().1.push(c) }
    }
    out
}
type Place = (slint::PhysicalPosition, slint::PhysicalSize, bool);

struct App {
    ui: slint::Weak<Main>, engine: RefCell<Option<Arc<Vlc>>>, loading: Cell<Option<JoinHandle<Option<Vlc>>>>, quiet: bool, window: Cell<Option<Place>>,
    file: RefCell<Option<PathBuf>>, list: RefCell<Vec<PathBuf>>, job: Arc<AtomicU64>,
    level: Cell<f32>, before: Cell<f32>, sent: Cell<i32>,
    awake: Cell<Instant>, art: Cell<bool>, over: Cell<bool>,
    // geste gauche-droite : pixels parcourus, départ, dernier mouvement ; vrai si le dernier geste était horizontal
    slid: Cell<(f32, i64, Option<Instant>)>, side: Cell<bool>, slide: Timer, aim: Cell<Option<i64>>, hops: Cell<(i64, Option<Instant>)>, moved: Cell<Instant>, pinned: Cell<bool>, mini_ratio: Cell<f32>, mini_area: Cell<f32>,
    note: Timer, save: Timer, restyle: Timer,
    fr: Cell<bool>, set: store::Store, rows: Rc<VecModel<Row>>, unfolded: RefCell<String>, eq_names: RefCell<Vec<String>>,
    lengths: Arc<Mutex<HashMap<PathBuf, i64>>>, busy: Arc<AtomicBool>, shuffled: RefCell<Option<Vec<PathBuf>>>,
    added: RefCell<Vec<(i32, String)>>, waiting: RefCell<Vec<String>>, known: RefCell<Vec<i32>>, slaves: RefCell<Vec<PathBuf>>,
    sleep: Cell<Option<Instant>>, sleep_pick: Cell<u64>, fresh: Cell<bool>, again: Cell<Option<(i32, i32, bool)>>, beat: Cell<u32>, small: Cell<Option<Place>>,
    peek: peek::Peek, catching: RefCell<String>, news: net::News,
    more: more::More, shelf: shelf::Shelf, about: RefCell<String>, page: RefCell<(String, String)>, test: bool, saved: Cell<Instant>, resume: Cell<i64>, offered: Cell<Instant>, hold: Cell<bool>,
}
impl App {
    fn ui(&self) -> Main { self.ui.unwrap() }
    /// VLC se charge pendant que la fenêtre s'ouvre ; on ne l'attend que si on en a besoin.
    fn vlc(&self) -> Arc<Vlc> {
        if let Some(v) = &*self.engine.borrow() { return v.clone() }
        let Some(v) = self.loading.take().map_or_else(|| Vlc::new(self.quiet, &App::engine_options(&self.set)), |t| t.join().ok().flatten()) else {
            use windows::{core::w, Win32::UI::WindowsAndMessaging::*};
            unsafe { MessageBoxW(None, w!("VLC 3 (64 bits) est introuvable sur ce PC. RLC en a besoin pour lire les fichiers."), w!("RLC"), MB_ICONERROR) };
            std::process::exit(1)
        };
        v.hwnd(stage::video());
        if self.eq_names.borrow().is_empty() { *self.eq_names.borrow_mut() = v.eq_names() }
        let v = Arc::new(v);
        *self.engine.borrow_mut() = Some(v.clone());
        v
    }
    /// Vrai quand VLC peut servir sans faire attendre la fenêtre.
    fn engine_ready(self: &Rc<Self>) -> bool {
        if self.engine.borrow().is_some() { return true }
        let Some(t) = self.loading.take() else { return false };
        let ok = t.is_finished();
        self.loading.set(Some(t));
        if ok { self.vlc(); }
        ok
    }
    /// Retient la position du fichier en cours.
    fn record(&self, ended: bool) {
        let Some(f) = self.file.borrow().as_ref().map(|f| f.to_string_lossy().into_owned()) else { return };
        if self.fresh.get() || self.engine.borrow().is_none() || (self.over.get() && !ended) { return }
        let (t, n) = (self.vlc().time(), self.vlc().length());
        self.saved.set(Instant::now());
        if n > 0 && (t > 0 || ended) { self.shelf.lib.played(&f, t, n, ended, self.set.on("history"), self.set.on("remember")) }
    }
    fn close_file(self: &Rc<Self>) {
        self.record(false);
        self.vlc().stop();
        *self.file.borrow_mut() = None;
        stage::show(false);
        self.job.fetch_add(1, SeqCst);
        let ui = self.ui();
        ui.set_has_media(false); ui.set_playing(false); ui.set_video_shown(false); ui.set_failed(false); ui.set_audio(false); ui.set_name("".into()); ui.set_folder("".into()); ui.set_position(0.0); ui.set_now(clock(0).into()); ui.set_total(clock(0).into()); ui.set_levels(ModelRc::default()); ui.set_resume("".into()); ui.set_marks(ModelRc::default());
        self.ends();
        self.library(true)
    }
    /// Reprend là où on s'était arrêté, ou referme la question.
    fn resumed(self: &Rc<Self>, yes: bool) { self.ui().set_resume("".into()); if yes { self.seek(self.resume.get()) } }
    /// Relance VLC au même endroit : il ne lit certains réglages qu'à son démarrage.
    fn restart(self: &Rc<Self>) {
        let Some(old) = self.engine.borrow().clone() else { return };
        let (file, at, paused) = (self.file.borrow().clone(), old.time(), old.state() == State::Paused);
        let now = |k| old.tracks(k).iter().find(|t| t.2).map_or(-1, |t| t.0);
        let tracks = (now(Kind::Audio), now(Kind::Subs), paused);
        old.stop();
        *self.engine.borrow_mut() = None;
        let v = self.vlc();
        if let Some(p) = file {
            if self.over.get() { return }
            self.fresh.set(true);
            self.sent.set(-1);
            self.again.set(Some(tracks));
            v.open(&p.to_string_lossy(), at);
            for f in self.slaves.borrow().iter() { v.add_subs(&f.to_string_lossy()); }
        }
    }
    /// Ouvre un fichier : la liste devient celle de son dossier.
    fn open(self: &Rc<Self>, p: &Path) {
        if net::url(&p.to_string_lossy()) { *self.list.borrow_mut() = vec![p.into()]; *self.shuffled.borrow_mut() = None; return self.load(p, 0) }
        let p = std::path::absolute(p).unwrap_or(p.to_path_buf());
        let mut l: Vec<PathBuf> = p.parent().and_then(|d| std::fs::read_dir(d).ok()).into_iter().flatten().flatten().map(|e| e.path()).filter(|q| *q == p || is(q, &VIDEO) || is(q, &AUDIO)).collect();
        l.sort_by_cached_key(|q| natural(&q.file_name().unwrap_or_default().to_string_lossy()));
        *self.list.borrow_mut() = l;
        *self.shuffled.borrow_mut() = None;
        self.load(&p, 0);
    }
    /// Boutons précédent et suivant : actifs s'il y a où aller.
    fn ends(&self) {
        let (l, ui) = (self.list.borrow(), self.ui());
        let i = self.file.borrow().as_ref().and_then(|f| l.iter().position(|q| q == f));
        let turn = self.set.on("repeat") && l.len() > 1;
        ui.set_has_prev(i.is_some_and(|i| i > 0) || turn);
        ui.set_has_next(i.map_or(!l.is_empty(), |i| i + 1 < l.len()) || turn);
    }
    /// Lit un fichier sans changer la liste.
    fn load(self: &Rc<Self>, p: &Path, mut from: i64) {
        self.record(false);
        self.aim.set(None);
        let (ui, p) = (self.ui(), p.to_path_buf());
        let (pos, dur) = self.shelf.lib.read().media.get(&*p.to_string_lossy()).map_or((0, 0), |m| (m.pos, m.dur));
        ui.set_resume("".into());
        if from == 0 && pos > 5000 && self.set.on("remember") && (dur == 0 || pos < dur * 97 / 100) {
            match self.set.text("resumeMode").as_str() { "always" => from = pos, "never" => {} _ => { self.resume.set(pos); self.offered.set(Instant::now()); ui.set_resume(clock(pos).into()) } }
        }
        self.set.set("speed", self.set.num("defSpeed"));
        self.hold.set(!self.set.on("autoplay"));
        let name = self.label(&p);
        let audio = sound(&p);
        let web = net::url(&p.to_string_lossy());
        stage::show(false);
        let (svg, ground) = art::cover(&name, audio);
        ui.set_cover(Image::load_from_svg_data(svg.as_bytes()).unwrap_or_default());
        ui.set_ground(slint::Color::from_argb_encoded(0xff000000 | ground));
        {
            let lib = self.shelf.lib.read();
            let m = lib.media.get(&*p.to_string_lossy()).filter(|m| !m.title.is_empty());
            ui.set_song(m.map(|m| m.title.clone()).unwrap_or_else(|| if web { name.clone() } else { p.file_stem().unwrap_or_default().to_string_lossy().into_owned() }).into());
            ui.set_artist(m.map(|m| m.artist.clone()).unwrap_or_default().into());
        }
        ui.set_name(name.into());
        ui.set_folder(if web { net::host(&p.to_string_lossy()) } else { p.parent().and_then(|d| d.file_name()).unwrap_or_default().to_string_lossy().into_owned() }.into());
        ui.set_total(clock(0).into());
        ui.set_audio(audio);
        ui.set_levels(ModelRc::default());
        ui.set_peek_pic(Image::default());
        ui.set_has_media(true);
        ui.set_video_shown(false);
        ui.set_position(0.0);
        self.art.set(false);
        self.over.set(false);
        self.sent.set(-1);
        // ce qui ne vaut que pour un fichier repart de zéro
        self.set.clear(&["adelay", "sdelay", "aspect", "crop", "zoom"]);
        for id in ["aspect", "crop", "zoom"] { self.apply(id) }
        self.added.borrow_mut().clear(); self.waiting.borrow_mut().clear(); self.slaves.borrow_mut().clear();
        self.fresh.set(true);
        self.again.set(None);
        let ok = alive(&p) && self.vlc().open(&p.to_string_lossy(), from);
        ui.set_failed(!ok);
        *self.file.borrow_mut() = Some(p.clone());
        self.ends();
        self.show_marks();
        self.refresh();
        if ok && !audio && self.set.on("startFull") && !ui.get_full() && !ui.get_mini() && !ui.get_lib_open() { self.fullscreen() }
        let id = self.job.fetch_add(1, SeqCst) + 1;
        if audio && ok && !web {
            let (vlc, job, weak) = (self.vlc().clone(), self.job.clone(), self.ui.clone());
            std::thread::spawn(move || if let Some(v) = vlc.waveform(&p.to_string_lossy(), 512, || job.load(SeqCst) != id) {
                let _ = weak.upgrade_in_event_loop(move |ui| if job.load(SeqCst) == id { ui.set_levels(ModelRc::new(VecModel::from(v))) });
            });
        }
        self.wake();
        self.fill(true);
    }
    /// Aperçu au survol de la barre (`v` négatif : la souris en est partie).
    fn peek_at(&self, v: f32) {
        let ui = self.ui();
        if v < 0.0 { self.peek.forget(); return ui.set_peek_pic(Image::default()) }
        let n = self.vlc().length();
        let at = (v as f64 * n as f64) as i64;
        ui.set_peek(clock(at).into());
        if n <= 0 || ui.get_audio() { return }
        if let Some(p) = self.file.borrow().as_ref().filter(|p| !net::url(&p.to_string_lossy())) { self.peek.ask((self.vlc(), p.clone(), peek::step(at, n), self.job.load(SeqCst)), &self.job, &self.ui) }
    }
    /// Nom affiché d'un fichier ou d'une adresse.
    fn label(&self, p: &Path) -> String { let s = p.to_string_lossy(); if net::url(&s) { self.shelf.lib.read().titles.get(&*s).cloned().unwrap_or_else(|| net::name(&s)) } else { p.file_name().unwrap_or_default().to_string_lossy().into_owned() } }
    fn marks(&self) -> Vec<i64> { self.file.borrow().as_ref().map_or(vec![], |f| self.set.marks(&f.to_string_lossy())) }
    fn put_marks(self: &Rc<Self>, l: Vec<i64>) { if let Some(f) = &*self.file.borrow() { self.set.set_marks(&f.to_string_lossy(), l) } self.set.save(); self.show_marks(); self.refresh() }
    fn show_marks(&self) { let n = self.vlc().length(); self.ui().set_marks(if n > 0 { self.marks().iter().map(|t| *t as f32 / n as f32).collect::<Vec<_>>().as_slice().into() } else { ModelRc::default() }) }
    fn add_mark(self: &Rc<Self>) { if self.file.borrow().is_none() { return } let (t, mut l) = (self.vlc().time(), self.marks()); l.push(t); self.put_marks(l); self.say(&format!("{} {}", self.l("Signet", "Bookmark"), clock(t))) }
    fn drop_mark(self: &Rc<Self>, i: usize) { let mut l = self.marks(); if l.is_empty() { return } l.remove(i.min(l.len() - 1)); self.put_marks(l) }
    fn shuffle(self: &Rc<Self>) {
        if let Some(l) = self.shuffled.take() { *self.list.borrow_mut() = l } else {
            let mut l = self.list.borrow().clone();
            *self.shuffled.borrow_mut() = Some(l.clone());
            let mut z = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map_or(1, |d| d.as_nanos() as u64) | 1;
            for i in (1..l.len()).rev() { z ^= z << 13; z ^= z >> 7; z ^= z << 17; l.swap(i, (z % (i as u64 + 1)) as usize) }
            if let Some(i) = self.file.borrow().as_ref().and_then(|f| l.iter().position(|q| q == f)) { l.swap(0, i) }      // le fichier en cours passe devant
            *self.list.borrow_mut() = l;
        }
        self.ends()
    }
    fn add_subs(self: &Rc<Self>) { if self.file.borrow().is_some() { for p in ask(&self.ui(), Ask::Subs) { self.add_sub(&p) } } }
    fn add_sub(self: &Rc<Self>, p: &Path) {
        let v = self.vlc();
        *self.known.borrow_mut() = v.tracks(Kind::Subs).iter().map(|t| t.0).collect();
        let name = p.file_name().unwrap_or_default().to_string_lossy().into_owned();
        if v.add_subs(&p.to_string_lossy()) { self.slaves.borrow_mut().push(p.into()); self.say(&format!("{} {name}", self.l("Sous-titres :", "Subtitles:"))); self.waiting.borrow_mut().push(name) }
    }
    /// Message sur l'image, à la place de celui du volume.
    fn say(&self, t: &str) {
        let ui = self.ui();
        if ui.get_lib_open() { return self.toast(t) }
        ui.set_note(t.into());
        ui.set_noted(true);
        let w = self.ui.clone();
        self.note.start(TimerMode::SingleShot, Duration::from_millis(1600), move || { w.unwrap().set_noted(false) });
    }
    /// Enregistre les réglages, une seconde après le dernier changement.
    fn keep(self: &Rc<Self>) { let a = self.clone(); self.save.start(TimerMode::SingleShot, Duration::from_secs(1), move || a.set.save()) }
    fn cycle(self: &Rc<Self>, k: Kind) {
        let l = self.vlc().tracks(k);
        if l.is_empty() { return self.say(if k == Kind::Subs { self.l("Aucun sous-titre", "No subtitles") } else { self.l("Aucune piste audio", "No audio track") }) }
        let i = l.iter().position(|t| t.2).map_or(0, |i| (i + 1) % l.len());
        self.vlc().pick(k, l[i].0);
        let name = if l[i].0 < 0 { self.l("aucune", "none").to_string() } else { self.added.borrow().iter().find(|a| k == Kind::Subs && a.0 == l[i].0).map_or(l[i].1.replace("Track ", self.l("Piste ", "Track ")), |a| a.1.clone()) };
        self.say(&format!("{} {name}", if k == Kind::Subs { self.l("Sous-titres :", "Subtitles:") } else { self.l("Audio :", "Audio:") }));
        self.refresh()
    }
    fn nudge(self: &Rc<Self>, id: &str, d: f64) {
        let v = ((self.set.num(id) + d) * 1000.0).round() / 1000.0;
        self.adjust(id, v);
        self.say(&format!("{} {v:+.2} s", if id == "adelay" { self.l("Décalage du son", "Audio delay") } else { self.l("Décalage des sous-titres", "Subtitle delay") }));
        self.refresh()
    }
    fn speed(self: &Rc<Self>, d: i32) {
        let now = self.set.num("speed");
        let i = (0..8).min_by(|a, b| (panel::SPEEDS[*a] - now).abs().total_cmp(&(panel::SPEEDS[*b] - now).abs())).unwrap_or(3);
        let v = if d == 0 { 1.0 } else { panel::SPEEDS[(i as i32 + d).clamp(0, 7) as usize] };
        self.adjust("speed", v);
        self.say(&format!("{} {v}x", self.l("Vitesse", "Speed")));
        self.refresh()
    }
    fn turn(self: &Rc<Self>, id: &str, all: &[&str]) {
        let now = self.set.text(id);
        let v = all[(all.iter().position(|x| *x == now).unwrap_or(0) + 1) % all.len()];
        self.set.set(id, v);
        self.apply(id);
        self.say(&format!("{} {}", if id == "crop" { self.l("Rogner :", "Crop:") } else { self.l("Format :", "Aspect ratio:") }, panel::ratio_name(v, self.l("par défaut", "default"))));
        self.refresh()
    }
    fn frame(self: &Rc<Self>, on: bool) {
        let v = self.vlc();
        if v.state() == State::Playing { v.pause(true) }
        if on { v.next_frame() } else { v.seek((v.time() - 40).max(0)) }
        self.say(if on { self.l("Image suivante", "Next frame") } else { self.l("Image précédente", "Previous frame") })
    }
    fn halt(self: &Rc<Self>) { self.record(false); self.over.set(true); self.vlc().stop(); let ui = self.ui(); ui.set_position(0.0); ui.set_now(clock(0).into()); self.wake() }
    /// Petite fenêtre toujours devant, dans le coin de l'écran ; le même bouton la remet comme avant.
    fn mini(self: &Rc<Self>) {
        let ui = self.ui();
        let w = ui.window();
        let on = !ui.get_mini();
        if on && ui.get_full() { self.fullscreen() }
        if on && ui.get_lib_open() { self.library(false) }
        ui.set_panel_open(false);
        if on {
            let big = w.is_maximized();
            if big { w.set_maximized(false) }
            self.small.set(Some((w.position(), w.size(), big)));
            ui.set_mini(true);
            self.on_top();
            ui.set_bars(false);
            let (k, area) = (w.scale_factor(), stage::desk());
            self.fit(Some((area.2 - (20.0 * k) as i32, area.3 - (20.0 * k) as i32)));
            stage::drag(true);
        } else if let Some((p, s, big)) = self.small.take() {
            ui.set_mini(false);
            stage::ratio(0.0); stage::flat(0, [[0; 4]; 3]); stage::drag(false);
            ui.set_bars(true);
            self.on_top();
            w.set_size(s);
            w.set_position(p);
            if big { w.set_maximized(true) }
        }
        self.grips()
    }
    /// Donne à la petite fenêtre la forme de l'image : pas de bandes noires. Le coin du bas à droite ne bouge pas, ou va en `to`.
    fn fit(&self, to: Option<(i32, i32)>) {
        let ui = self.ui();
        let w = ui.window();
        if ui.get_audio() {      // une musique : une barre basse, sans image à respecter
            if to.is_none() && self.mini_ratio.get() < 0.0 { return }
            let (k, area, p, s) = (w.scale_factor(), stage::desk(), w.position(), w.size());
            if to.is_none() && self.mini_ratio.get() > 0.0 { self.mini_area.set(s.width as f32 * s.height as f32) }
            self.mini_ratio.set(-1.0);
            let (right, low) = to.unwrap_or((p.x + s.width as i32, p.y + s.height as i32));
            let px = |n: f32| (n * k * ui.global::<T>().get_u()).round() as i32;
            stage::ratio(4.0);
            stage::flat(px(112.0), [[px(122.0), px(262.0), px(36.0), px(70.0)], [-px(80.0), -px(2.0), px(2.0), px(36.0)], [px(126.0), -px(12.0), px(72.0), px(104.0)]]);
            w.set_size(slint::PhysicalSize::new(px(460.0) as u32, px(112.0) as u32));
            w.set_position(slint::PhysicalPosition::new((right - px(460.0)).max(area.0), (low - px(112.0)).max(area.1)));
            return
        }
        let was_flat = self.mini_ratio.get() < 0.0;
        let r = if ui.get_pic_ratio() <= 0.0 { 16.0 / 9.0 } else { ui.get_pic_ratio().clamp(0.3, 4.0) };
        if to.is_none() && (r - self.mini_ratio.get()).abs() < 0.005 { return }
        self.mini_ratio.set(r);
        let (k, area, p, mut s) = (w.scale_factor(), stage::desk(), w.position(), w.size());
        if to.is_some() { s = slint::PhysicalSize::new((480.0 * k) as u32, (270.0 * k) as u32) }      // à l'ouverture : la taille de départ
        let room = if was_flat && to.is_none() && self.mini_area.get() > 0.0 { self.mini_area.get() } else if was_flat && to.is_none() { 480.0 * 270.0 * k * k } else { s.width as f32 * s.height as f32 };
        stage::flat(0, [[0; 4]; 3]);
        let (right, low) = to.unwrap_or((p.x + s.width as i32, p.y + s.height as i32));
        // même surface qu'avant, sans devenir trop étroite pour les boutons ni plus haute que l'écran
        let wide = (room * r).sqrt().max(300.0 * k).min((area.3 - area.1) as f32 * 0.75 * r);
        let s = slint::PhysicalSize::new(wide.round() as u32, (wide / r).round() as u32);
        stage::ratio(r);
        w.set_size(s);
        w.set_position(slint::PhysicalPosition::new((right - s.width as i32).max(area.0), (low - s.height as i32).max(area.1)));
        self.grips()
    }
    /// Tailles des barres, pour la fenêtre vidéo et pour déplacer la nôtre.
    fn grips(&self) {
        let ui = self.ui();
        let k = ui.global::<T>().get_u() * ui.window().scale_factor();
        let px = |n: f32| (n * k).round() as i32;
        if ui.get_mini() { let tight = (ui.window().size().width as f32) < 420.0 * k; stage::sizes(px(41.0), px(if tight { 92.0 } else { 54.0 }), 0, px(44.0)) } else { stage::sizes(px(41.0), px(54.0), px(290.0), px(188.0)) }
    }
    fn go(self: &Rc<Self>, d: isize) {
        let l = self.list.borrow().clone();
        let i = self.file.borrow().as_ref().and_then(|f| l.iter().position(|q| q == f));
        let n = l.len() as isize;
        if n == 0 { return }
        let to = i.map_or(0, |i| i as isize + d);
        let to = if self.set.on("repeat") { to.rem_euclid(n) } else { to };
        if (0..n).contains(&to) { self.load(&l[to as usize], 0) }
    }
    fn play(self: &Rc<Self>) {
        if self.file.borrow().is_none() { return self.pick() }
        match self.vlc().state() { State::Playing => self.vlc().pause(true), State::Paused => self.vlc().pause(false), State::Ended | State::Idle => { self.over.set(false); self.vlc().stop(); self.vlc().play() } _ => {} }
        self.tick();
    }
    fn seek(&self, ms: i64) {
        let n = self.vlc().length();
        if n <= 0 { return }
        if self.over.replace(false) { self.vlc().stop(); self.vlc().play() }
        let ms = ms.clamp(0, (n - 300).max(0));
        self.vlc().seek(ms);
        let ui = self.ui();
        ui.set_position(ms as f32 / n as f32);
        ui.set_now(clock(ms).into());
        self.wake();
    }
    fn hop(&self, s: i64) { let a = s.abs(); self.say(&format!("{} {}", if s < 0 { "−" } else { "+" }, if a < 60 { format!("{a} s") } else if a % 60 == 0 { format!("{} min", a / 60) } else { format!("{} min {} s", a / 60, a % 60) })) }
    /// Saute de quelques secondes et dit de combien, en ajoutant les sauts qui se suivent.
    fn skip(&self, s: i64) {
        if self.file.borrow().is_none() || self.vlc().length() <= 0 { return }
        let (was, when) = self.hops.get();
        let all = if when.is_some_and(|w| w.elapsed() < Duration::from_millis(1200)) && (was < 0) == (s < 0) { was + s } else { s };
        self.hops.set((all, Some(Instant::now())));
        self.seek(self.vlc().time() + s * 1000);
        self.hop(all)
    }
    /// Molette et pavé tactile sur l'image. Un geste garde sa direction : un doigt qui dévie ne touche pas à l'autre réglage.
    fn wheel(self: &Rc<Self>, x: f32, y: f32) {
        let side = x.abs() > y.abs();
        let recent = self.slid.get().2.is_some_and(|w| w.elapsed() < Duration::from_millis(250));
        if recent && side != self.side.get() { return }
        let n = if side { x } else { y };
        if n == 0.0 { return }
        let n = if self.set.on("wheelReverse") { -n } else { n };
        let what = self.set.text(if side { "hwheelAction" } else { "wheelAction" });
        self.side.set(side);
        match (what.as_str(), side) {
            ("none", _) => {}
            ("seek", _) | ("", true) => self.glide(n),
            _ => { let (p, b, _) = self.slid.get(); self.slid.set((p, b, side.then(Instant::now))); self.step(if n > 0.0 { 1 } else { -1 }) }
        }
    }
    /// Avance ou recule au fil du geste : un cran de molette vaut dix secondes, un petit mouvement du doigt une seconde.
    fn glide(self: &Rc<Self>, px: f32) {
        let n = self.vlc().length();
        if self.file.borrow().is_none() || n <= 0 { return }
        let (mut all, mut from, last) = self.slid.get();
        if !last.is_some_and(|w| w.elapsed() < Duration::from_millis(700)) { all = 0.0; from = self.vlc().time() }
        let to = (from + ((all + px) / 6.0).round() as i64 * 1000).clamp(0, (n - 300).max(0));
        all = (all + px).clamp(-(from as f32) / 1000.0 * 6.0, (n - from) as f32 / 1000.0 * 6.0);
        self.slid.set((all, from, Some(Instant::now())));
        let ui = self.ui();
        ui.set_position(to as f32 / n as f32);
        ui.set_now(clock(to).into());
        self.hop(((to - from) as f64 / 1000.0).round() as i64);
        // VLC ne suit pas cent sauts par seconde : un seul à la fois, vers le dernier endroit voulu
        self.aim.set(Some(to));
        if !self.slide.running() { let a = self.clone(); self.slide.start(TimerMode::SingleShot, Duration::from_millis(150), move || if let Some(t) = a.aim.get() { a.seek(t) }) }
    }
    /// Où est l'image dans la scène : sa forme, et sa largeur si un zoom l'impose.
    fn shape(&self) {
        let ui = self.ui();
        let Some((w, h)) = self.vlc().size() else { return ui.set_pic_ratio(0.0) };
        let set = |id: &str| { let t = self.set.text(id); let (a, b) = t.split_once(':')?; Some(a.parse::<f32>().ok()? / b.parse::<f32>().ok()?) };
        let zoom = self.set.text("zoom").parse::<f32>().unwrap_or(0.0);
        ui.set_pic_ratio(set("crop").or_else(|| set("aspect")).unwrap_or(w / h));
        ui.set_pic_wide(w * zoom / ui.window().scale_factor());
        if ui.get_mini() { self.fit(None) }
    }
    /// La souris a bougé, à `edge` unités du bord haut ou bas. En plein écran, les barres ne viennent que près des bords.
    fn moved(&self, edge: f32) {
        self.moved.set(Instant::now());
        let ui = self.ui();
        ui.set_mouse_seen(true);
        if !ui.get_full() || edge < 80.0 { return self.wake() }
        if ui.get_bars() && !self.pinned.get() && !ui.get_panel_open() && !ui.get_menu_open() && self.awake.get().elapsed() > Duration::from_millis(400) { ui.set_bars(false) }
    }
    fn click(self: &Rc<Self>, what: &str) { match what { "play" => if self.file.borrow().is_some() { self.play() }, "full" => self.fullscreen(), "mute" => self.mute(), _ => {} } }
    fn pick_folder(self: &Rc<Self>) {
        let Some(d) = ask(&self.ui(), Ask::Folder).pop() else { return };
        let mut l: Vec<PathBuf> = std::fs::read_dir(d).into_iter().flatten().flatten().map(|e| e.path()).filter(|q| is(q, &VIDEO) || is(q, &AUDIO)).collect();
        l.sort_by_cached_key(|q| natural(&q.file_name().unwrap_or_default().to_string_lossy()));
        match l.first() { Some(p) => self.open(p), None => self.say(self.l("Rien à lire dans ce dossier", "Nothing to play in this folder")) }
    }
    fn paste(self: &Rc<Self>) {
        let t = clipboard();
        let t = t.trim().trim_matches('"');
        let p = Path::new(t);
        if p.is_absolute() && p.is_file() { self.open(p) } else if let Some(u) = Some(t).filter(|t| t.contains("://")).and_then(net::typed) { self.open(Path::new(&u)) } else { self.say(self.l("Copie d'abord une adresse ou un fichier", "Copy a link or a file first")) }
    }
    fn set_level(self: &Rc<Self>, v: f32) {
        self.level.set((v.clamp(0.0, self.top()) * 100.0).round() / 100.0);
        let ui = self.ui();
        ui.set_level(self.level.get());
        ui.set_note("".into());
        ui.set_noted(!ui.get_lib_open());
        let w = self.ui.clone();
        self.note.start(TimerMode::SingleShot, Duration::from_millis(1400), move || { w.unwrap().set_noted(false) });
        self.apply_level();
        let v = self.level.get();
        if v > 0.0 { self.set.set("volume", v as f64); self.keep() }
    }
    fn apply_level(&self) { let v = (self.level.get() * 100.0).round() as i32; self.vlc().volume(v); self.sent.set(v) }
    /// Un cran de volume. La molette monte d'un trait jusqu'au maximum, en passant pile par 100 %.
    fn step(self: &Rc<Self>, d: i32) {
        let was = self.level.get();
        let v = was + d as f32 * self.set.num("volumeStep") as f32 / 100.0;
        self.set_level(if (was < 0.999 && v > 1.0) || (was > 1.001 && v < 1.0) { 1.0 } else { v })
    }
    fn mute(self: &Rc<Self>) { let v = self.level.get(); if v > 0.0 { self.before.set(v); self.set_level(0.0) } else { self.set_level(self.before.get()) } }
    fn fullscreen(self: &Rc<Self>) {
        let ui = self.ui();
        if ui.get_mini() { self.mini() }
        let on = !ui.get_full();
        ui.set_full(on);
        self.pinned.set(false);
        stage::full(on);
        let w = ui.window();
        if on {
            let big = w.is_maximized();
            if big { w.set_maximized(false) }
            self.window.set(Some((w.position(), w.size(), big)));
            // un pixel de plus que l'écran : à la taille exacte, le pilote graphique fige l'interface transparente
            if let Some((p, s)) = w.with_winit_window(|w| w.current_monitor().map(|m| (m.position(), m.size()))).flatten() {
                w.set_position(slint::PhysicalPosition::new(p.x, p.y));
                w.set_size(slint::PhysicalSize::new(s.width, s.height + 1));
            }
        } else if let Some((p, s, big)) = self.window.take() {
            w.set_size(s);
            w.set_position(p);
            if big { w.set_maximized(true) }
        }
        self.wake();
    }
    fn wake(&self) { self.awake.set(Instant::now()); let ui = self.ui(); if ui.get_mini() && !stage::over() { return } if !ui.get_bars() { ui.set_bars(true) } }
    fn pick(self: &Rc<Self>) { if let Some(p) = ask(&self.ui(), Ask::One).first() { self.open(p) } }
    fn tick(self: &Rc<Self>) {
        let ui = self.ui();
        if ui.get_mouse_seen() && self.moved.get().elapsed() > Duration::from_millis(1500) { ui.set_mouse_seen(false) }
        if ui.get_full() && ui.get_bars() && !self.pinned.get() && !ui.get_panel_open() && ui.get_video_shown() && self.awake.get().elapsed() > Duration::from_secs_f64(self.set.num("hideAfter")) && !ui.get_menu_open() && !ui.get_prefs_open() && !self.boxed() { ui.set_bars(false) }
        if self.sleep.get().is_some_and(|t| t <= Instant::now()) { self.sleep.set(None); self.sleep_pick.set(0); self.vlc().pause(true); self.say(self.l("Minuterie : en pause", "Sleep timer: paused")); self.refresh() }
        self.beat.set(self.beat.get().wrapping_add(1));
        if ui.get_panel_open() && self.beat.get() % 10 == 0 { self.refresh() }
        if ui.get_mini() {      // les commandes ne sont là que quand la souris est sur la petite fenêtre
            if stage::twice() { return self.mini() }
            let on = stage::over();
            if on != ui.get_bars() { ui.set_bars(on) }
            self.grips();
            stage::drag(ui.get_resume().is_empty());
            if ui.get_audio() || ui.get_failed() { self.fit(None) }
        }
        self.shelf_tick();
        self.more_tick();
        if self.file.borrow().is_none() { return }
        if !ui.get_resume().is_empty() && self.offered.get().elapsed() > Duration::from_secs(12) { ui.set_resume("".into()) }
        let (st, n) = (self.vlc().state(), self.vlc().length());
        let playing = st == State::Playing;
        if playing && self.sent.get() != (self.level.get() * 100.0).round() as i32 { self.apply_level() }
        ui.set_playing(playing);
        if playing && self.vlc().time() > 0 && self.fresh.replace(false) {
            for id in ["stereo", "speed", "adelay", "sdelay", "aspect", "crop", "zoom", "hue"] { self.apply(id) }
            if !self.set.text("eq").is_empty() { self.apply("eq0") }
            let d = self.set.text("device");
            if !d.is_empty() { self.vlc().device(&d) }
            if let Some((a, s, paused)) = self.again.take() { self.vlc().pick(Kind::Audio, a); self.vlc().pick(Kind::Subs, s); if paused { self.vlc().pause(true) } }
            if self.hold.replace(false) { self.vlc().pause(true) }
            self.show_marks();
        }
        if playing && self.saved.get().elapsed() > Duration::from_secs(5) { self.record(false) }
        if !self.waiting.borrow().is_empty() {      // la piste d'un fichier ajouté vient d'apparaître
            let mut known = self.known.borrow_mut();
            for (id, ..) in self.vlc().tracks(Kind::Subs) { if !known.contains(&id) { known.push(id); let mut w = self.waiting.borrow_mut(); if !w.is_empty() && id >= 0 { self.added.borrow_mut().push((id, w.remove(0))) } } }
        }
        if st == State::Error { ui.set_failed(true) }
        let shown = !ui.get_audio() && matches!(st, State::Playing | State::Paused) && self.vlc().shown();
        if shown != ui.get_video_shown() { stage::show(shown); ui.set_video_shown(shown); if shown { self.shape() } }
        if shown && (ui.get_noted() || self.beat.get() % 10 == 0) { self.shape() }
        unsafe { SetThreadExecutionState(if playing && shown && self.set.on("keepAwake") { ES_CONTINUOUS | ES_DISPLAY_REQUIRED | ES_SYSTEM_REQUIRED } else { ES_CONTINUOUS }) };
        if n > 0 && matches!(st, State::Playing | State::Paused) {
            // le geste est fini : on se pose exactement où il s'est arrêté, puis VLC reprend la main sur la position
            let still = self.slid.get().2.map_or(Duration::MAX, |w| w.elapsed());
            if still > Duration::from_millis(250) { if let Some(t) = self.aim.take() { self.seek(t) } }
            if still > Duration::from_millis(700) { let t = self.vlc().time().min(n);
            ui.set_position(t as f32 / n as f32);
            ui.set_now(clock(t).into()); }
            ui.set_total(clock(n).into());
        }
        if ui.get_mini() && ui.get_audio() && playing && self.beat.get() % 10 == 0 {      // étiquettes lues par VLC, ou ce qui passe à la radio
            let (t, a) = self.vlc().song();
            let raw = self.file.borrow().as_ref().is_some_and(|f| f.file_name().is_some_and(|n| n.to_string_lossy() == t));
            if !t.is_empty() && !raw && !net::url(&t) { ui.set_song(t.into()) }
            if !a.is_empty() { ui.set_artist(a.into()) }
        }
        if ui.get_audio() && playing && !self.art.get() {
            if let Some(i) = self.vlc().artwork().and_then(|p| Image::load_from_path(Path::new(&p)).ok()) { ui.set_cover(i); self.art.set(true) }
        }
        if n == 0 && playing && !self.fresh.get() { ui.set_now(clock(self.vlc().time()).into()); ui.set_total(self.l("Direct", "Live").into()) }
        if st == State::Ended && self.fresh.get() && self.vlc().follow() { return }
        if st == State::Ended && !self.over.replace(true) {
            self.record(true);
            let after = self.set.text("after");
            if after == "close" { return self.quit() }
            if ui.get_has_next() && after != "stop" { self.go(1) } else { ui.set_position(1.0); ui.set_now(clock(n).into()); self.wake() }
        }
    }
    fn key(self: &Rc<Self>, t: &str, ctrl: bool, shift: bool, alt: bool) -> bool {
        use slint::platform::Key;
        let is = |k: Key| t == slint::SharedString::from(k).as_str();
        let ui = self.ui();
        if ui.get_menu_open() { if is(Key::Escape) { self.close_menu() } return true }
        if ui.get_hello_open() { if is(Key::Return) { self.hello_next() } return true }
        if self.boxed() { if is(Key::Escape) { self.unbox() } return true }
        if ui.get_prefs_open() { if !self.catching.borrow().is_empty() { self.catch(t, ctrl, shift, alt) } else if is(Key::Escape) { self.close_prefs() } return true }
        // Échap : fixe
        if is(Key::Escape) { if ui.get_lib_open() { if self.file.borrow().is_some() { self.library(false) } } else if ui.get_panel_open() { ui.set_panel_open(false) } else if ui.get_full() { self.fullscreen() } return true }
        self.press(t, ctrl, shift, alt)
    }
    fn quit(&self) {
        self.more.work.cancel();
        self.record(false);
        self.shelf.lib.save();
        let ui = self.ui();
        let w = ui.window();
        if !ui.get_mini() && !ui.get_full() && !w.is_minimized() {
            let big = w.is_maximized();
            self.set.set("winMax", big);
            if !big { let (p, s) = (w.position(), w.size()); for (k, v) in [("winX", p.x as f64), ("winY", p.y as f64), ("winW", s.width as f64), ("winH", s.height as f64)] { self.set.set(k, v) } }
        }
        self.set.save(); stage::show(false);
        let _ = ui.hide();
    }
    /// Remet la fenêtre où elle était, si cet endroit est toujours sur un écran.
    fn settle(&self) {
        if !self.set.on("rememberWindow") { return }
        let (ui, g) = (self.ui(), |k| self.set.get(k));
        let w = ui.window();
        if let (Some(x), Some(y), Some(wi), Some(he)) = (g("winX"), g("winY"), g("winW"), g("winH")) {
            let (x, y) = (x as i32, y as i32);
            let there = w.with_winit_window(|w| w.available_monitors().any(|m| { let (p, s) = (m.position(), m.size()); x + 100 > p.x && x + 200 < p.x + s.width as i32 && y > p.y - 20 && y + 60 < p.y + s.height as i32 })).unwrap_or(false);
            if there && wi >= 300.0 && he >= 200.0 { w.set_size(slint::PhysicalSize::new(wi as u32, he as u32)); w.set_position(slint::PhysicalPosition::new(x, y)) }
        }
        if self.set.on("winMax") { w.set_maximized(true) }
    }
}

fn hwnd(ui: &Main) -> Option<isize> {
    use winit::raw_window_handle::{HasWindowHandle, RawWindowHandle};
    ui.window().with_winit_window(|w| match w.window_handle().ok()?.as_raw() { RawWindowHandle::Win32(h) => Some(h.hwnd.get()), _ => None }).flatten()
}
/// Texte copié, ou chemin du premier fichier copié.
fn clipboard() -> String {
    use windows::Win32::{Foundation::HGLOBAL, System::{DataExchange::*, Memory::*}, UI::Shell::{DragQueryFileW, HDROP}};
    unsafe {
        if OpenClipboard(None).is_err() { return String::new() }
        let out = if let Ok(h) = GetClipboardData(15) { let mut b = [0u16; 2048]; let n = DragQueryFileW(HDROP(h.0), 0, Some(&mut b)); String::from_utf16_lossy(&b[..n as usize]) }
            else if let Ok(h) = GetClipboardData(13) { let g = HGLOBAL(h.0); let p = GlobalLock(g) as *const u16; if p.is_null() { String::new() } else { let l = std::slice::from_raw_parts(p, GlobalSize(g) / 2); let s = String::from_utf16_lossy(&l[..l.iter().position(|c| *c == 0).unwrap_or(l.len()).min(4096)]); let _ = GlobalUnlock(g); s } }
            else { String::new() };
        let _ = CloseClipboard();
        out
    }
}
#[derive(PartialEq, Clone, Copy)]
pub enum Ask { One, Many, Subs, Folder }
pub fn ask(ui: &Main, what: Ask) -> Vec<PathBuf> {
    use windows::core::{w, HSTRING, PCWSTR};
    use windows::Win32::System::Com::*;
    use windows::Win32::UI::Shell::{Common::COMDLG_FILTERSPEC, *};
    let run = || unsafe {
        let d: IFileOpenDialog = CoCreateInstance(&FileOpenDialog, None, CLSCTX_INPROC_SERVER)?;
        let fr = ui.global::<T>().get_fr();
        let ext = |l: &mut dyn Iterator<Item = &&str>| HSTRING::from(l.map(|e| format!("*.{e}")).collect::<Vec<_>>().join(";"));
        let (s, name) = if what == Ask::Subs { (ext(&mut SUBS.iter()), if fr { w!("Sous-titres") } else { w!("Subtitles") }) } else { (ext(&mut VIDEO.iter().chain(&AUDIO)), if fr { w!("Vidéos et musique") } else { w!("Videos and music") }) };
        d.SetFileTypes(&[COMDLG_FILTERSPEC { pszName: name, pszSpec: PCWSTR(s.as_ptr()) }, COMDLG_FILTERSPEC { pszName: if fr { w!("Tous les fichiers") } else { w!("All files") }, pszSpec: w!("*.*") }])?;
        if what == Ask::Folder { d.SetOptions(d.GetOptions()? | FOS_PICKFOLDERS)? }
        if what == Ask::Many { d.SetOptions(d.GetOptions()? | FOS_ALLOWMULTISELECT)? }
        d.Show(hwnd(ui).map(|h| windows::Win32::Foundation::HWND(h as _)))?;
        let l = d.GetResults()?;
        let mut out = vec![];
        for i in 0..l.GetCount()? { let n = l.GetItemAt(i)?.GetDisplayName(SIGDN_FILESYSPATH)?; out.push(PathBuf::from(n.to_string().unwrap_or_default())); CoTaskMemFree(Some(n.0 as _)) }
        windows::core::Result::Ok(out)
    };
    run().unwrap_or_default()       // annulé : rien
}

fn main() {
    let t0 = Instant::now();
    let lap = move |n: &str| if std::env::var_os("RLC_TIME").is_some() { println!("{n} : {} ms", t0.elapsed().as_millis()) };
    let args: Vec<String> = std::env::args().skip(1).collect();
    let has = |a: &str| args.iter().any(|b| b == a);
    let quiet = has("--no-audio");
    let ui = Main::new().expect("interface");
    lap("interface");
    let set = store::Store::load();
    let level = set.text("startVol").parse::<f32>().map_or(set.get("volume").unwrap_or(1.0) as f32, |v| v / 100.0).clamp(0.0, 1.0);
    let tell = { let w = ui.as_weak(); move || { let _ = w.upgrade_in_event_loop(|ui| ui.invoke_painted()); } };
    let app = Rc::new(App { ui: ui.as_weak(), engine: Default::default(), loading: Cell::new(None), quiet, window: Cell::new(None), file: Default::default(), list: Default::default(), job: Default::default(), level: Cell::new(level), before: Cell::new(level), sent: Cell::new(-1),
        awake: Cell::new(Instant::now()), art: Cell::new(false), over: Cell::new(false), slid: Default::default(), side: Default::default(), slide: Timer::default(), aim: Default::default(), hops: Default::default(), moved: Cell::new(Instant::now()), pinned: Default::default(), mini_ratio: Default::default(), mini_area: Default::default(), note: Timer::default(), save: Timer::default(), restyle: Timer::default(),
        fr: Cell::new(true), set, rows: Default::default(), unfolded: Default::default(), eq_names: Default::default(), lengths: Default::default(), busy: Default::default(), shuffled: Default::default(),
        added: Default::default(), waiting: Default::default(), known: Default::default(), slaves: Default::default(), sleep: Cell::new(None), sleep_pick: Cell::new(0), fresh: Cell::new(false), again: Cell::new(None), beat: Cell::new(0), small: Cell::new(None),
        peek: Default::default(), catching: Default::default(), news: Default::default(),
        more: Default::default(), shelf: shelf::Shelf::new(tell), about: Default::default(), page: Default::default(), test: has("--top"), saved: Cell::new(Instant::now()), resume: Cell::new(0), offered: Cell::new(Instant::now()), hold: Cell::new(false) });
    ui.set_level(level);
    app.dress();
    ui.set_show_name(app.set.on("titleFile"));
    if let Some(w) = app.set.get("leftWidth") { ui.set_side_span(w as f32) }
    app.bind_panel(&ui);
    app.bind_shelf(&ui);
    app.bind_prefs(&ui);
    app.bind_more(&ui);
    ui.set_seek_wave(art::wave(2100.0, 7.0, 35.0, |_| 0.0).into());
    ui.set_small_wave(art::wave(81.0, 14.0, 11.57, |x| 2.0 + 9.2 * x / 81.0).into());
    ui.set_note_wave(art::wave(300.0, 24.0, 37.5, |_| 7.0).into());
    ui.set_note_wave_big(art::wave(300.0, 24.0, 37.5, |_| 11.0).into());

    macro_rules! on { ($($set:ident($($a:ident),*) $f:expr;)*) => { $({ let app = app.clone(); ui.$set(move |$($a),*| { #[allow(clippy::redundant_closure_call)] ($f)(&app) }); })* } }
    on! {
        on_play() |a: &Rc<App>| a.play();
        on_prev() |a: &Rc<App>| a.go(-1);
        on_next() |a: &Rc<App>| a.go(1);
        on_open() |a: &Rc<App>| a.library_here();
        on_resumed(y) |a: &Rc<App>| a.resumed(y);
        on_mute() |a: &Rc<App>| a.mute();
        on_fullscreen() |a: &Rc<App>| a.fullscreen();
        on_woke(edge) |a: &Rc<App>| a.moved(edge);
        on_wheel(x, y) |a: &Rc<App>| a.wheel(x, y);
        on_seek(v) |a: &Rc<App>| a.seek((v as f64 * a.vlc().length() as f64) as i64);
        on_hover(v) |a: &Rc<App>| a.peek_at(v);
        on_set_level(v) |a: &Rc<App>| a.set_level(if (v - 1.0f32).abs() < 0.08 { 1.0 } else { v });
        on_step(d) |a: &Rc<App>| { let d = if a.set.on("wheelReverse") { -d } else { d }; match a.set.text("wheelAction").as_str() { "seek" => a.seek(a.vlc().time() + d as i64 * 5000), "none" => {} _ => a.step(d) } };
        on_key(t, c, s, l) |a: &Rc<App>| a.key(&t, c, s, l);
        on_small() |a: &Rc<App>| a.mini();
        on_jump(s) |a: &Rc<App>| a.skip(s as i64);
        on_minimize() |a: &Rc<App>| a.ui().window().set_minimized(true);
        on_maximize() |a: &Rc<App>| { let w = a.ui(); let w = w.window(); w.set_maximized(!w.is_maximized()) };
        on_quit() |a: &Rc<App>| a.quit();
        // comme dans VLC : un clic ne met pas en pause (sauf réglage contraire) ; il ferme le panneau ouvert
        on_stage_click() |a: &Rc<App>| { let ui = a.ui(); if ui.get_panel_open() { return ui.set_panel_open(false) } a.click(&a.set.text("clickAction")) };
        on_stage_double() |a: &Rc<App>| { let t = a.set.text("doubleAction"); a.click(if t.is_empty() { "full" } else { &t }) };
    }
    {
        let app = app.clone();
        ui.window().on_winit_window_event(move |_, e| { if let winit::event::WindowEvent::DroppedFile(p) = e { if is(p, &SUBS) && app.file.borrow().is_some() { app.add_sub(p) } else { app.dropped(p) } } EventResult::Propagate });
    }
    ui.show().expect("fenêtre");
    lap("fenetre");
    let start = Timer::default();
    {
        let (app, file, top) = (app.clone(), args.iter().find(|a| !a.starts_with("--")).cloned(), has("--top"));
        let ready = Cell::new(false);
        start.start(TimerMode::Repeated, Duration::from_millis(100), move || {
            let ui = app.ui();
            if !ready.get() {
                let Some(h) = hwnd(&ui) else { return };
                ready.set(true);
                lap("dessinee");
                let (quiet, subs) = (app.quiet, App::engine_options(&app.set));
                app.loading.set(Some(std::thread::spawn(move || { let v = Vlc::new(quiet, &subs); if std::env::var_os("RLC_TIME").is_some() { println!("vlc pret : {} ms", t0.elapsed().as_millis()) } v })));
                if !top { app.settle() }
                app.on_top();
                let k = ui.window().scale_factor();
                let wide = ui.window().with_winit_window(|w| w.current_monitor().map(|m| m.size().width as f32 / k)).flatten().unwrap_or(1920.0);
                let u = (wide / 1920.0).clamp(0.75, 1.5);
                ui.global::<T>().set_u(u);
                stage::create();
                stage::attach(h);
                app.grips();
                match &file { Some(f) if Path::new(f).is_dir() => app.dropped(Path::new(f)), Some(f) => app.open(Path::new(f)), None => { app.library(true); if app.shelf.lib.new && !app.set.on("onboarded") { app.hello() } } }
            }
            app.tick();
        });
    }
    // l'onde de la barre avance doucement, seulement quand on la voit
    let flow = Timer::default();
    {
        let (app, high) = (app.clone(), Cell::new(0.0f32));
        flow.start(TimerMode::Repeated, Duration::from_millis(66), move || {
            let ui = app.ui();
if ui.get_audio() || ui.get_lib_open() || ((ui.get_full() || ui.get_mini()) && !ui.get_bars()) || ui.window().is_minimized() { return }
            // en pause, l'onde s'aplatit
            let (was, to) = (high.get(), if ui.get_playing() { 7.0f32 } else { 0.0 });
            if was != to {
                let a = if (to - was).abs() < 0.4 { to } else { was + (to - was) * 0.4 };
                high.set(a);
                ui.set_seek_wave(art::wave(2100.0, 7.0, 35.0, |_| a).into());
            }
            if ui.get_playing() { ui.set_phase((ui.get_phase() + 0.03) % 1.0) }
        });
    }
    let _ = slint::run_event_loop();
    let t = Instant::now();
    while app.more.work.busy.load(SeqCst) && t.elapsed().as_secs() < 5 { std::thread::sleep(Duration::from_millis(30)) }      // le temps d'effacer le fichier commencé
    std::process::exit(0); // Windows libère VLC : inutile d'attendre son fil d'affichage
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn order_and_clock() {
        let mut l = ["Ép 10.mp4", "Ép 2.mp4", "Ép 1.mp4"]; l.sort_by_key(|s| natural(s));
        assert_eq!(l, ["Ép 1.mp4", "Ép 2.mp4", "Ép 10.mp4"]);
        assert_eq!(clock(3_725_000), "01:02:05");
    }
}
