//! Les boîtes : flux réseau, conversion, premier lancement.
use crate::{ask, convert::{self, End, FORMATS}, hwnd, library::List, natural, net, App, Ask, Entry, AUDIO};
use std::cell::{Cell, RefCell};
use std::path::{Path, PathBuf};
use std::rc::Rc;
use std::sync::atomic::{AtomicU64, Ordering::SeqCst};
use std::sync::{Arc, Mutex};

type Found = Vec<(String, String)>;
#[derive(Default)]
pub struct More {
    pub work: Arc<convert::Work>, src: RefCell<Option<PathBuf>>, out: RefCell<PathBuf>, picked: Cell<bool>, kind: Cell<usize>, tall: Cell<i32>,
    turn: Arc<AtomicU64>, found: Arc<Mutex<Option<(u64, Found)>>>, name: RefCell<String>,
}
fn short(p: &Path) -> String { p.file_name().unwrap_or_default().to_string_lossy().into_owned() }
fn videos() -> String {
    use windows::Win32::{System::Com::CoTaskMemFree, UI::Shell::{FOLDERID_Videos, SHGetKnownFolderPath, KNOWN_FOLDER_FLAG}};
    unsafe { SHGetKnownFolderPath(&FOLDERID_Videos, KNOWN_FOLDER_FLAG(0), None).map(|p| { let s = p.to_string().unwrap_or_default(); CoTaskMemFree(Some(p.0 as _)); s }).unwrap_or_default() }
}
/// Demande où enregistrer ; Windows prévient s'il faut remplacer un fichier.
fn save_as(app: &App, at: &Path, ext: &str) -> Option<PathBuf> {
    use windows::{core::{HSTRING, PCWSTR}, Win32::{Foundation::HWND, System::Com::*, UI::Shell::{Common::COMDLG_FILTERSPEC, *}}};
    let run = || unsafe {
        let d: IFileSaveDialog = CoCreateInstance(&FileSaveDialog, None, CLSCTX_INPROC_SERVER)?;
        let (name, spec, e) = (HSTRING::from(ext.to_uppercase()), HSTRING::from(format!("*.{ext}")), HSTRING::from(ext));
        d.SetFileTypes(&[COMDLG_FILTERSPEC { pszName: PCWSTR(name.as_ptr()), pszSpec: PCWSTR(spec.as_ptr()) }])?;
        d.SetDefaultExtension(&e)?;
        d.SetFileName(&HSTRING::from(short(at)))?;
        if let Some(dir) = at.parent() { if let Ok(i) = SHCreateItemFromParsingName::<_, _, IShellItem>(&HSTRING::from(dir.as_os_str()), None) { d.SetFolder(&i)? } }
        d.Show(hwnd(&app.ui()).map(|h| HWND(h as _)))?;
        let n = d.GetResult()?.GetDisplayName(SIGDN_FILESYSPATH)?;
        let s = n.to_string().unwrap_or_default();
        CoTaskMemFree(Some(n.0 as _));
        windows::core::Result::Ok(PathBuf::from(s))
    };
    run().ok()
}

impl App {
    /// Une boîte est ouverte devant tout le reste.
    pub fn boxed(&self) -> bool { let ui = self.ui(); ui.get_net_open() || ui.get_cv_open() || ui.get_hello_open() }
    pub fn unbox(&self) { let ui = self.ui(); ui.set_net_open(false); ui.set_cv_open(false); self.more.turn.fetch_add(1, SeqCst); ui.set_net_wait(false); ui.invoke_refocus(); self.card() }
    fn make_room(self: &Rc<Self>) { let ui = self.ui(); if ui.get_mini() { self.mini() } ui.set_panel_open(false); ui.set_prefs_open(false); self.wake() }

    // --- réseau ---
    pub fn net_box(self: &Rc<Self>) { self.make_room(); let ui = self.ui(); ui.set_net_bad("".into()); ui.set_net_open(true); self.card() }
    fn net_save(self: &Rc<Self>, text: &str, name: &str) {
        let ui = self.ui();
        let lines: Vec<&str> = text.lines().map(str::trim).filter(|l| !l.is_empty()).collect();
        let l: Vec<String> = lines.iter().filter_map(|l| net::typed(l)).collect();
        if let Some(b) = lines.iter().find(|l| net::typed(l).is_none()) { let b: String = b.chars().take(60).collect(); return ui.set_net_bad(format!("{} {b}", self.l("Ceci n'est pas une adresse :", "This is not an address:")).into()) }
        if l.is_empty() { return }
        ui.set_net_wait(true);
        *self.more.name.borrow_mut() = name.trim().into();
        let (turn, found) = (self.more.turn.fetch_add(1, SeqCst) + 1, self.more.found.clone());
        std::thread::spawn(move || { let r = l.iter().flat_map(|u| net::expand(u)).collect(); *found.lock().unwrap() = Some((turn, r)); });
    }
    fn net_ready(self: &Rc<Self>, l: Found) {
        self.unbox();
        let typed = self.more.name.take();
        let paths: Vec<String> = l.iter().map(|x| x.0.clone()).collect();
        let name = if !typed.is_empty() { typed } else if l.len() > 1 { self.l("Flux réseau", "Network streams").to_string() } else { let (p, t) = &l[0]; if t.is_empty() { net::name(p) } else { t.clone() } };
        self.shelf.lib.edit(|d| {
            for (p, t) in l { if !t.is_empty() { d.titles.insert(p, t); } }
            if !d.lists.iter().any(|x| x.name == name && x.items == paths) {
                let id = d.lists.iter().map(|l| l.id).max().unwrap_or(0) + 1;
                d.lists.push(List { id, name, items: paths.clone() });
                d.lists.sort_by_cached_key(|l| natural(&l.name));
            }
        });
        self.shelf.lib.save();
        self.goto("network");
        let l: Vec<PathBuf> = paths.into_iter().map(PathBuf::from).collect();
        self.open_with(&l[0].clone(), l);
    }

    // --- conversion ---
    pub fn convert_box(self: &Rc<Self>, p: Option<PathBuf>) {
        self.make_room();
        if !self.more.work.busy.load(SeqCst) {
            self.more.tall.set(0);
            let p = p.filter(|p| p.is_file());
            let audio = p.as_ref().is_some_and(|p| crate::is(p, &AUDIO));
            if audio == FORMATS[self.more.kind.get()].image { self.more.kind.set(if audio { 2 } else { 0 }) }
            *self.more.src.borrow_mut() = p;
            self.more.picked.set(false);
        }
        self.ui().set_cv_open(true);
        self.show_convert();
        self.card()
    }
    fn show_convert(&self) {
        let (ui, m) = (self.ui(), &self.more);
        let f = &FORMATS[m.kind.get()];
        if !m.work.busy.load(SeqCst) && !m.picked.get() { *m.out.borrow_mut() = m.src.borrow().as_ref().map_or(PathBuf::new(), |p| convert::suggest(p, f.id)) }
        ui.set_cv_busy(m.work.busy.load(SeqCst));
        ui.set_cv_progress(m.work.progress());
        ui.set_cv_source(m.src.borrow().as_ref().map_or(String::new(), |p| short(p)).into());
        ui.set_cv_format(self.format_name(f).into());
        ui.set_cv_sizable(f.id == "mp4");
        ui.set_cv_size(if m.tall.get() == 0 || f.id != "mp4" { self.l("Celle de l'original", "Same as the original").to_string() } else { format!("{}p", m.tall.get()) }.into());
        ui.set_cv_target(short(&m.out.borrow()).into());
        ui.set_cv_about(match f.id { "mkv" => self.l("Garde l'image, le son et les sous-titres tels quels. C'est très rapide.", "Keeps the picture, sound and subtitles as they are. Very fast."), "mp4" => self.l("Les sous-titres de la vidéo ne sont pas gardés. Choisis MKV pour les garder.", "Subtitles inside the video are not kept. Choose MKV to keep them."), _ => self.l("Le fichier d'origine n'est pas modifié.", "The original file is not changed.") }.into());
    }
    fn format_name(&self, f: &convert::Format) -> String { let n = self.l(f.fr, f.en); if f.image || self.more.src.borrow().as_ref().is_some_and(|p| crate::is(p, &AUDIO)) { n.into() } else { format!("{} {n}", self.l("Son seul :", "Sound only:")) } }
    fn convert_pick(self: &Rc<Self>, what: &str, x: f32, y: f32) {
        let m = &self.more;
        let audio = m.src.borrow().as_ref().is_some_and(|p| crate::is(p, &AUDIO));
        let line = |id: String, text: String, on: bool| Entry { id: id.into(), text: text.into(), checked: on, ..Default::default() };
        match what {
            "source" => if let Some(p) = ask(&self.ui(), Ask::One).pop() { self.convert_box(Some(p)) },
            "target" => { let at = m.out.borrow().clone(); if let Some(p) = save_as(self, &at, FORMATS[m.kind.get()].id) { *m.out.borrow_mut() = p; m.picked.set(true); self.show_convert() } }
            "format" => self.pop(FORMATS.iter().enumerate().filter(|(_, f)| !audio || !f.image).map(|(i, f)| line(format!("cf:{i}"), self.format_name(f), i == m.kind.get())).collect(), x, y, 440.0, 40.0),
            _ => self.pop([0, 1080, 720, 480].iter().map(|h| line(format!("cs:{h}"), if *h == 0 { self.l("Celle de l'original", "Same as the original").into() } else { format!("{h}p") }, m.tall.get() == *h)).collect(), x, y, 440.0, 40.0),
        }
    }
    /// Choix fait dans un menu de la boîte.
    pub fn convert_picked(&self, id: &str) -> bool {
        let m = &self.more;
        if let Some(i) = id.strip_prefix("cf:") { m.kind.set(i.parse().unwrap_or(0)); m.picked.set(false) } else if let Some(h) = id.strip_prefix("cs:") { m.tall.set(h.parse().unwrap_or(0)) } else { return false }
        self.show_convert();
        true
    }
    fn convert_go(self: &Rc<Self>) {
        let m = &self.more;
        if m.work.busy.load(SeqCst) { return m.work.cancel() }
        let Some(src) = m.src.borrow().clone() else { return };
        let out = m.out.borrow().clone();
        if !m.work.start(self.vlc(), src, FORMATS[m.kind.get()].id, m.tall.get(), out) { self.toast(self.l("Choisis un autre nom : c'est le fichier d'origine", "Choose another name: this is the original file")) }
        self.show_convert()
    }
    /// Appelé dix fois par seconde.
    pub fn more_tick(self: &Rc<Self>) {
        let m = &self.more;
        let got = m.found.lock().unwrap().take();
        if let Some((turn, l)) = got { if turn == m.turn.load(SeqCst) && !l.is_empty() { self.net_ready(l) } }
        if self.ui().get_cv_open() && m.work.busy.load(SeqCst) { self.show_convert() }
        let end = if m.work.busy.load(SeqCst) { None } else { m.work.end.lock().unwrap().take() };
        if let Some((e, p)) = end {
            let was = self.ui().get_cv_open();
            if e == End::Done { m.picked.set(false); if was { self.unbox() } self.shelf.lib.scan(self.vlc()) } else if was { self.show_convert() }
            self.toast(&match e {
                End::Done => format!("{} {}", self.l("Converti :", "Converted:"), short(&p)), End::Stopped => self.l("Conversion arrêtée", "Conversion stopped").into(),
                End::Denied => self.l("Impossible d'écrire dans ce dossier", "Can't write in this folder").into(), End::Silent => self.l("Ce fichier n'a pas de son", "This file has no sound").into(),
                End::Failed => self.l("La conversion a échoué", "The conversion failed").into(),
            })
        }
    }

    // --- premier lancement ---
    pub fn hello(self: &Rc<Self>) {
        self.make_room();
        let ui = self.ui();
        ui.set_hello_folder(if self.shelf.lib.read().folders.is_empty() { videos() } else { String::new() }.into());
        ui.set_hello_bad("".into());
        ui.set_hello_step(0);
        ui.set_hello_open(true);
        ui.invoke_refocus();
        self.card()
    }
    pub fn hello_next(self: &Rc<Self>) {
        let ui = self.ui();
        let f = ui.get_hello_folder().trim().trim_matches('"').to_string();
        let step = ui.get_hello_step();
        if step == 0 && !f.is_empty() && !Path::new(&f).is_dir() { return ui.set_hello_bad(self.l("Ce dossier n'existe pas", "This folder does not exist").into()) }
        ui.set_hello_bad("".into());
        ui.invoke_refocus();
        if step < 2 { return ui.set_hello_step(step + 1) }
        ui.set_hello_open(false);
        self.set.set("onboarded", true);
        self.keep();
        if !f.is_empty() { self.shelf.lib.add(&[f.into()]); self.shelf.lib.scan(self.vlc()); }
        self.show_shelf();
        self.card()
    }
    pub fn bind_more(self: &Rc<Self>, ui: &crate::Main) {
        macro_rules! on { ($($set:ident($($a:ident),*) $f:expr;)*) => { $({ let app = self.clone(); ui.$set(move |$($a),*| { #[allow(clippy::redundant_closure_call)] ($f)(&app) }); })* } }
        on! {
            on_box_away() |a: &Rc<App>| a.unbox();
            on_net_save(t, n) |a: &Rc<App>| a.net_save(&t, &n);
            on_cv_save() |a: &Rc<App>| a.convert_go();
            on_cv_pick(w, x, y) |a: &Rc<App>| a.convert_pick(&w, x, y);
            on_hello_next() |a: &Rc<App>| a.hello_next();
            on_hello_back() |a: &Rc<App>| { let ui = a.ui(); ui.set_hello_step((ui.get_hello_step() - 1).max(0)) };
            on_hello_browse() |a: &Rc<App>| if let Some(p) = ask(&a.ui(), Ask::Folder).pop() { let ui = a.ui(); ui.set_hello_folder(p.to_string_lossy().as_ref().into()); ui.set_hello_bad("".into()) };
        }
    }
}
