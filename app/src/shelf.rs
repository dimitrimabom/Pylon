//! Écran « bibliothèque » : ce qu'il montre, ses menus et ce qu'ils font.
use crate::{ask, library::{self, base, parent, split, Item, Library, List, View}, natural, pics::{Pic, Pics}, pylon, stage, vlc::State, App, Ask, Crumb, Entry, Side, Tile, AUDIO, VIDEO};
use slint::{Color, ComponentHandle, Image, Model, Timer, TimerMode, VecModel};
use std::cell::{Cell, RefCell};
use std::path::{Path, PathBuf};
use std::rc::Rc;
use std::sync::atomic::Ordering::SeqCst;
use std::sync::Arc;
use std::time::Duration;

macro_rules! icons { ($($n:literal)*) => { fn source(n: &str) -> &'static str { match n { $($n => include_str!(concat!("../ui/icons/", $n, ".svg")),)* _ => "" } } } }
icons!("add" "arrow_right_duo" "audio" "audio_duo" "bookmarks_duo" "chapters_duo" "check_selected_duo" "edit" "folder" "folder_active" "folder_duo" "favorite" "favorite_active" "favorite_duo" "fullscreen" "grid" "home" "home_active" "hotkeys" "info_duo" "interface" "list" "music" "new_folder_duo" "pip"
    "playback" "playback_duo" "playback_selected_duo" "playlist" "playlist_active" "playlist_duo" "preferences" "privacy" "queue_duo" "quit_duo" "recent" "recent_duo" "refresh_duo" "remove" "settings_duo" "shuffle_right_duo" "sidebar_active" "songs" "songs_active" "stop_duo" "streaming" "streaming_active" "streaming_duo" "swap_duo" "subtitles" "subtitles_duo" "video" "video_duo" "videos" "videos_active");
/// Icône à la couleur du thème.
pub fn icon(n: &str, accent: &str) -> Image { Image::load_from_svg_data(source(n).replace("#38BDF8", accent).as_bytes()).unwrap_or_default() }

pub struct Shelf {
    pub lib: Arc<Library>, place: RefCell<String>, back: RefCell<Vec<(String, f32)>>, next: RefCell<Vec<(String, f32)>>, filter: RefCell<String>,
    items: RefCell<Vec<(Item, [f32; 4])>>, tiles: Rc<VecModel<Tile>>, shown: Cell<(usize, usize)>, stamp: Cell<u64>, pics: Pics,
    pub menu: Rc<VecModel<Entry>>, picked: RefCell<Vec<PathBuf>>, naming: Cell<u32>, pin_new: Cell<bool>, pub due: Cell<bool>, toast: Timer,
}
impl Shelf {
    pub fn new(tell: impl Fn() + Send + Clone + 'static) -> Shelf {
        Shelf { lib: Library::load(), place: RefCell::new("home".into()), back: Default::default(), next: Default::default(), filter: Default::default(), items: Default::default(), tiles: Default::default(), shown: Default::default(), stamp: Default::default(), pics: Pics::new(tell),
            menu: Default::default(), picked: Default::default(), naming: Cell::new(0), pin_new: Cell::new(false), due: Cell::new(true), toast: Timer::default() }
    }
}
fn entry(id: &str, text: &str, icon: Image) -> Entry { Entry { id: id.into(), text: text.into(), icon, ..Default::default() } }

impl App {
    /// La bibliothèque se voit : en grand, ou à côté de la vidéo.
    fn seen(&self) -> bool { let ui = self.ui(); ui.get_lib_open() || ui.get_near() }
    fn grid(&self) -> bool { !self.ui().get_near() && self.set.text("libView") != "list" }
    fn view<R>(&self, f: impl FnOnce(View) -> R) -> R { let d = self.shelf.lib.read(); let s = self.set.text("libSort"); f(View { d: &d, fr: self.fr.get(), sort: if s.is_empty() { "title" } else { &s } }) }
    fn ico(&self, n: &str) -> Image { icon(n, &self.accent()) }
    fn one(&self, id: &str, fr: &'static str, en: &'static str, ic: &str) -> Entry { Entry { tint: !ic.ends_with("_duo") && ic != "sidebar_active", ..entry(id, self.l(fr, en), if ic.is_empty() { Image::default() } else { self.ico(ic) }) } }

    // --- navigation ---
    pub fn library(self: &Rc<Self>, on: bool) {
        let ui = self.ui();
        if ui.get_mini() { return }
        if on && ui.get_full() { self.fullscreen() }
        ui.set_panel_open(false);
        ui.set_lib_open(on);
        ui.set_noted(false);
        if on { self.shelf.stamp.set(0); self.show_shelf() } else { ui.invoke_refocus() }
        self.card();
        self.wake();
    }
    /// Depuis le lecteur : le dossier du fichier en cours s'il est connu.
    pub fn library_here(self: &Rc<Self>) {
        let f = self.file.borrow().clone();
        if let Some(f) = f { let p = f.to_string_lossy().into_owned(); let to = self.source_of(&p); if let Some(to) = to { self.goto(&to) } }
        self.library(true)
    }
    /// Bibliothèque à côté de la vidéo : l'ouvre ou la ferme.
    pub fn beside(self: &Rc<Self>) {
        let ui = self.ui();
        if ui.get_near() { ui.set_beside(false); return ui.invoke_refocus() }
        if ui.get_mini() { return }
        if !ui.get_has_media() { return self.library(true) }
        if ui.get_full() { self.fullscreen() }
        ui.set_lib_open(false);
        ui.set_beside(true);
        self.card();
        let to = self.file.borrow().as_ref().and_then(|f| self.source_of(&f.to_string_lossy()));
        if let Some(to) = to { self.goto(&to) }
        if !ui.get_near() { ui.set_beside(false); self.say(self.l("Agrandis la fenêtre pour la bibliothèque", "Make the window wider for the library")) }
    }
    /// Elle vient d'apparaître, de partir ou de changer de largeur : la vidéo lui fait place.
    fn near(self: &Rc<Self>) {
        let ui = self.ui();
        stage::side((ui.get_near_w() * ui.window().scale_factor()).round() as i32);
        if ui.get_near() { self.show_shelf() }
    }
    fn source_of(&self, p: &str) -> Option<String> { let audio = crate::is(Path::new(p), &AUDIO); let d = parent(p); self.shelf.lib.read().folders.iter().any(|f| library::inside(&d, f)).then(|| format!("{}:{d}", if audio { "sdir" } else { "dir" })) }
    pub fn goto(self: &Rc<Self>, to: &str) {
        let s = &self.shelf;
        let was = s.place.replace(to.into());
        if was != to { s.back.borrow_mut().push((was, self.ui().get_lib_y())); s.next.borrow_mut().clear() }
        if matches!(split(to).0, "dir" | "sdir" | "pl" | "artist") && self.set.on("history") { s.lib.edit(|d| { let v = d.visits.entry(to.into()).or_default(); v.0 += 1; v.1 = library::now() }) }
        self.arrive(0.0)
    }
    pub fn turn_page(self: &Rc<Self>, back: bool) {
        let s = &self.shelf;
        let (a, b) = if back { (&s.back, &s.next) } else { (&s.next, &s.back) };
        let Some((to, y)) = a.borrow_mut().pop() else { return };
        let was = s.place.replace(to);
        b.borrow_mut().push((was, self.ui().get_lib_y()));
        self.arrive(y)
    }
    fn arrive(self: &Rc<Self>, y: f32) { self.shelf.filter.borrow_mut().clear(); let ui = self.ui(); ui.invoke_lib_wipe(); self.show_shelf(); ui.invoke_lib_to(y); self.fill(true) }

    /// Reconstruit la page : contenu, chemin, colonne de gauche.
    pub fn show_shelf(self: &Rc<Self>) {
        let (s, ui) = (&self.shelf, self.ui());
        if !self.seen() { return }
        s.stamp.set(s.lib.stamp.load(SeqCst));
        // un lieu supprimé renvoie à sa racine
        let place = { let p = s.place.borrow().clone(); if matches!(split(&p).0, "dir" | "sdir" | "pl") && self.view(|v| v.place(&p).is_none()) { let r = library::root(&p).to_string(); *s.place.borrow_mut() = r.clone(); r } else { p } };
        let filter = s.filter.borrow().clone();
        let ((items, n), trail, any) = self.view(|v| (v.build(&place, &filter, self.grid()), v.trail(&place), !v.d.folders.is_empty() || v.d.media.values().any(|m| !m.out)));
        ui.set_count(format!("{n} {}", if n == 1 { self.l("élément", "item") } else { self.l("éléments", "items") }).into());
        ui.set_empty(if !items.is_empty() { "" } else if !filter.is_empty() { "search" } else { match split(&place).0 { "playlists" => "playlists", "network" => "network", "pl" => "list", "recent" => "recent", _ if !any => "library", "home" => "recent", _ => "folder" } }.into());
        ui.set_crumbs(trail.iter().map(|(t, p)| Crumb { id: p.as_str().into(), text: t.as_str().into() }).collect::<Vec<_>>().as_slice().into());
        ui.set_can_back(!s.back.borrow().is_empty());
        ui.set_can_next(!s.next.borrow().is_empty());
        ui.set_can_sort(place != "home" && place != "music");
        ui.set_grid(self.grid());
        ui.set_state(if s.lib.scanning.load(SeqCst) { let left = s.lib.read().media.values().filter(|m| !m.read && !m.out).count(); format!("{} {left}", self.l("Analyse… reste", "Scanning… left:")) } else { String::new() }.into());
        *s.items.borrow_mut() = items.into_iter().map(|i| (i, [0.0; 4])).collect();
        self.show_side(&place);
        self.flow();
    }
    fn show_side(&self, place: &str) {
        let root = library::root(place);
        let pins = self.view(|v| v.d.pins.iter().filter_map(|p| v.place(p).map(|i| (p.clone(), i.name))).collect::<Vec<_>>());
        let pinned = pins.iter().any(|p| p.0 == place);
        let mut l: Vec<Side> = [("home", "Accueil", "Home", "home"), ("videos", "Vidéos", "Videos", "videos"), ("music", "Musique", "Music", "songs"), ("network", "Réseau", "Network", "streaming"), ("playlists", "Playlists", "Playlists", "playlist"), ("recent", "Récents", "Recent", "recent")].iter()
            .map(|(id, fr, en, ic)| { let on = root == *id && !pinned; Side { id: (*id).into(), text: self.l(fr, en).into(), icon: self.ico(&if on && *id != "recent" { format!("{ic}_active") } else { ic.to_string() }), on, tint: true } }).collect();
        l.extend(pins.iter().map(|(p, n)| Side { id: p.as_str().into(), text: n.as_str().into(), icon: self.ico(match split(p).0 { "pl" => "playlist", "file" => "playback", _ => "folder" }), on: p == place, tint: true }));
        l.push(Side { id: "add".into(), text: self.l("Ajouter un élément", "Add item").into(), icon: self.ico("add"), on: false, tint: true });
        self.ui().set_side(l.as_slice().into());
    }
    /// Range les vignettes en lignes selon la largeur.
    pub fn flow(self: &Rc<Self>) {
        let ui = self.ui();
        let (wide, grid, s) = (ui.get_lib_w().max(if ui.get_near() { 200.0 } else { 330.0 }), self.grid(), &self.shelf);
        let one_line = *s.place.borrow() == "home" && s.filter.borrow().is_empty() && grid;
        let (mut x, mut y, mut line, mut class, mut full) = (0.0f32, if grid { 21.0 } else { 14.0 }, 0.0f32, 9, false);
        let mut l = s.items.borrow_mut();
        for (i, at) in l.iter_mut() {
            let c = match i.kind { "head" => 2, "folder" | "playlist" | "group" => 0, _ => 1 };
            let (w, h, step) = if c == 2 { (wide, 44.0, 0.0) } else if !grid { (if ui.get_near() { wide } else { 416.0f32.min(wide) }, 42.0, if ui.get_near() { 0.0 } else { 4.0 }) } else if i.kind == "video" { (316.0, 260.0, 0.0) } else { (200.0, 281.0, 0.0) };
            if c != class && class != 9 || x > 0.0 && x + w > wide + 0.5 {
                if one_line && c == class { full = true }
                if !full || c != class { y += line; x = 0.0; line = 0.0; full = false }
            }
            class = c;
            if full { *at = [-1.0; 4]; continue }
            *at = [x, y, w, h];
            x += w + 20.0;
            line = line.max(h + step);
        }
        drop(l);
        ui.set_tall(y + line);
        self.fill(true)
    }
    /// Ne garde à l'écran que les vignettes visibles.
    pub fn fill(&self, force: bool) {
        let (s, ui) = (&self.shelf, self.ui());
        if !self.seen() { return }
        let (top, bottom) = (ui.get_lib_y() - 200.0, ui.get_lib_y() + ui.get_lib_h() + 200.0);
        let l = s.items.borrow();
        let seen = |r: &[f32; 4]| r[2] > 0.0 && r[1] + r[3] >= top && r[1] <= bottom;
        let range = (l.iter().position(|i| seen(&i.1)).unwrap_or(0), l.iter().rposition(|i| seen(&i.1)).map_or(0, |i| i + 1));
        if range == s.shown.get() && !force { return }
        let same = range == s.shown.replace(range);
        let k = ui.global::<crate::T>().get_u() * ui.window().scale_factor();
        let px = |n: f32| ((n * k).round() as u32).max(1);
        let grid = self.grid();
        let now = self.file.borrow().as_ref().map(|f| f.to_string_lossy().into_owned()).unwrap_or_default();
        let new: Vec<Tile> = l[range.0..range.1].iter().enumerate().filter(|(_, (_, r))| r[2] > 0.0).map(|(n, (i, r))| {
            let pack = i.kind == "folder";
            let (w, h) = if !grid { (32.0, 32.0) } else if i.kind == "video" { (316.0, 177.75) } else { (200.0, 200.0) };
            let pic = |thumb: &str, name: &str, audio, kind, w, h, r| s.pics.get(Pic { thumb: thumb.into(), name: name.into(), audio, kind, w: px(w), h: px(h), r: px(r) });
            let inner = |k: usize| if !grid { Image::default() } else { let n = i.inner.len(); if n <= k { return Image::default() } let (p, a, t) = &i.inner[n - 1 - k]; let h = if k == 0 { 66.0 } else { 60.0 }; pic(t, &base(p), *a, 0, if *a { h } else if k == 0 { 90.0 } else { 84.0 }, h, 7.0) };
            Tile { id: (range.0 + n) as i32, kind: if i.kind != "head" && !grid { "line" } else { i.kind }.into(), name: i.name.as_str().into(), sub: i.sub.as_str().into(), x: r[0], y: r[1], w: r[2], h: r[3],
                pic: if i.kind == "head" || pack && grid { Image::default() } else if pack { self.ico("folder_duo") } else { pic(&i.thumb, &i.name, i.kind != "video", if i.bad { 1 } else if i.kind == "playlist" { 2 } else { 0 }, w, h, if grid { 12.0 } else { 3.0 }) },
                c: inner(0), b: inner(1), a: inner(2), n: i.inner.len() as i32, music: i.inner.first().is_some_and(|x| x.1), ground: Color::from_argb_encoded(0xff000000 | if i.inner.is_empty() { 0x161a20 } else { crate::art::ground(&i.name) }), progress: i.progress, seen: i.seen, now: !now.is_empty() && i.place == now, pack }
        }).collect();
        if same && s.tiles.row_count() == new.len() { for (i, t) in new.into_iter().enumerate() { if s.tiles.row_data(i).as_ref() != Some(&t) { s.tiles.set_row_data(i, t) } } } else { s.tiles.set_vec(new) }
    }
    /// La vidéo continue dans la petite carte, sauf si un menu ou une boîte passe devant.
    pub fn card(&self) {
        let ui = self.ui();
        let over = ui.get_menu_open() || ui.get_name_open() || ui.get_prefs_open() || self.boxed();
        stage::card(if !ui.get_lib_open() { None } else if over || !ui.get_video_shown() { Some([0; 4]) } else { let k = ui.window().scale_factor(); Some([ui.get_card_x(), ui.get_card_y(), ui.get_card_w(), ui.get_card_h()].map(|v| (v * k).round() as i32)) });
    }
    /// Appelé dix fois par seconde.
    pub fn shelf_tick(self: &Rc<Self>) {
        let (s, ui) = (&self.shelf, self.ui());
        if s.due.get() && self.engine_ready() {
            s.due.set(false);
            if s.lib.new && pylon::there() {
                // au premier lancement, la reprise est silencieuse
                self.import();
                ui.set_toast("".into());
            } else { s.lib.scan(self.vlc()) }
        }
        s.lib.busy.store(ui.get_playing() && !ui.get_audio() && !ui.get_lib_open(), SeqCst);
        let beat = self.beat.get();
        if self.seen() && beat % 7 == 0 && s.stamp.get() != s.lib.stamp.load(SeqCst) { self.show_shelf() }
        if beat % 100 == 0 { s.lib.save() }
        self.news_tick(beat);
        if stage::hit() { self.library(false) }
        self.card()
    }
    pub fn toast(&self, t: &str) { let ui = self.ui(); ui.set_toast(t.into()); let w = self.ui.clone(); self.shelf.toast.start(TimerMode::SingleShot, Duration::from_millis(3500), move || w.unwrap().set_toast("".into())) }
    pub fn import(self: &Rc<Self>) {
        let n = pylon::import(&self.shelf.lib, &self.set);
        self.shelf.lib.edit(|_| ());
        self.shelf.lib.save();
        self.set.save();
        self.dress();
        let mut l = vec![];
        for (n, one, many) in [(n.0, self.l("dossier", "folder"), self.l("dossiers", "folders")), (n.1, self.l("fichier", "file"), self.l("fichiers", "files")), (n.2, "playlist", "playlists"), (n.3, self.l("signet", "bookmark"), self.l("signets", "bookmarks"))] { if n > 0 { l.push(format!("{n} {}", if n == 1 { one } else { many })) } }
        self.toast(&if l.is_empty() { self.l("Réglages repris de Pylon", "Settings taken over from Pylon").to_string() } else { format!("{} {}", self.l("Repris de Pylon :", "Taken over from Pylon:"), l.join(", ")) });
        self.shelf.lib.scan(self.vlc());
        self.show_shelf();
    }
    pub fn add_folder(self: &Rc<Self>) -> Option<PathBuf> {
        let l = ask(&self.ui(), Ask::Folder);
        if l.is_empty() { return None }
        self.shelf.lib.add(&l);
        self.shelf.lib.scan(self.vlc());
        self.show_shelf();
        l.into_iter().next()
    }
    /// Dit si la colonne de gauche a reçu quelque chose de nouveau.
    fn pinned(self: &Rc<Self>, n: usize) { self.shelf.lib.save(); self.toast(if n > 0 { self.l("Ajouté à la colonne de gauche", "Added to the sidebar") } else { self.l("Déjà dans la colonne de gauche", "Already in the sidebar") }); self.show_shelf() }
    /// Le bouton de l'écran vide.
    pub fn add_here(self: &Rc<Self>) { let p = self.shelf.place.borrow().clone(); match split(&p).0 { "playlists" => self.name_box(0), "network" => self.net_box(), "pl" => self.fill_list(split(&p).1.parse().unwrap_or(0)), _ => { self.add_folder(); } } }
    fn fill_list(self: &Rc<Self>, id: u32) { let l = ask(&self.ui(), Ask::Many); self.to_list(id, l.iter().map(|p| p.to_string_lossy().into_owned()).collect()) }
    fn to_list(self: &Rc<Self>, id: u32, l: Vec<String>) {
        if l.is_empty() { return }
        let n = l.len();
        let name = self.shelf.lib.edit(|d| d.lists.iter_mut().find(|x| x.id == id).map(|x| { x.items.extend(l); x.name.clone() }));
        if let Some(name) = name { self.toast(&format!("{n} {} « {} »", if n == 1 { self.l("ajouté à", "added to") } else { self.l("ajoutés à", "added to") }, library::shown(&name, self.fr.get()))) }
        self.show_shelf()
    }

    // --- vignettes ---
    pub fn open_tile(self: &Rc<Self>, id: &str) {
        let Some(i) = self.tile(id) else { return };
        match i.kind {
            "video" | "audio" => {
                let home = split(&self.shelf.place.borrow()).0 == "home" && self.shelf.filter.borrow().is_empty();
                let l: Vec<PathBuf> = if home { vec![] } else { self.shelf.items.borrow().iter().filter(|x| matches!(x.0.kind, "video" | "audio")).map(|x| x.0.place.clone().into()).collect() };
                self.open_with(Path::new(&i.place), l)
            }
            _ => self.goto(&i.place),
        }
    }
    fn tile(&self, id: &str) -> Option<Item> { self.shelf.items.borrow().get(id.parse::<usize>().ok()?).map(|i| i.0.clone()) }
    /// Lit `p` avec `l` pour liste (celle de son dossier si elle est vide), et montre le lecteur.
    pub fn open_with(self: &Rc<Self>, p: &Path, l: Vec<PathBuf>) {
        if !crate::alive(p) { return self.toast(self.l("Ce fichier n'est plus là", "This file is gone")) }
        self.library(false);
        if self.file.borrow().as_deref() == Some(p) && !self.over.get() { if self.vlc().state() == State::Paused { self.play() } return }
        if l.is_empty() { return self.open(p) }
        *self.shuffled.borrow_mut() = None;
        *self.list.borrow_mut() = l;
        self.load(p, 0)
    }
    fn open_all(self: &Rc<Self>, place: &str, mix: bool) {
        let l: Vec<PathBuf> = self.view(|v| v.paths_of(place)).into_iter().map(PathBuf::from).collect();
        let Some(p) = l.iter().find(|p| crate::alive(p)).cloned() else { return self.toast(self.l("Rien à lire ici", "Nothing to play here")) };
        self.open_with(&p, l);
        if mix { self.shuffle(); self.ends(); }
    }
    fn enqueue(self: &Rc<Self>, l: Vec<String>) {
        let n = l.len();
        if n == 0 { return }
        self.list.borrow_mut().extend(l.into_iter().map(PathBuf::from));
        self.ends();
        self.toast(&format!("{n} {}", if n == 1 { self.l("ajouté à la file", "added to the queue") } else { self.l("ajoutés à la file", "added to the queue") }))
    }
    pub fn dropped(self: &Rc<Self>, p: &Path) {
        if p.is_dir() { self.shelf.lib.add(&[p.into()]); self.shelf.lib.scan(self.vlc()); if !self.ui().get_lib_open() { self.library(true) } self.goto(&format!("dir:{}", p.display())); return }
        if self.ui().get_lib_open() { if crate::is(p, &VIDEO) || crate::is(p, &AUDIO) { self.open_with(p, vec![]) } return }
        self.open(p)
    }

    // --- menus ---
    fn list(&self, l: Vec<Entry>) { self.shelf.menu.set_vec(l) }
    pub fn menu(self: &Rc<Self>, kind: &str, id: &str, _name: &str, x: f32, y: f32) {
        let ui = self.ui();
        let place = self.shelf.place.borrow().clone();
        let l = match kind {
            "main" => {
                let mut l = vec![Entry { key: self.key_text("open").into(), ..self.one("open", "Ouvrir un fichier", "Open file", "add") }, self.one("addFolder", "Ajouter un dossier", "Add folder", "new_folder_duo")];
                if !ui.get_lib_open() { l.push(Entry { key: self.key_text("library").into(), ..self.one("library", "Bibliothèque", "Library", "folder_duo") }) }
                l.insert(1, Entry { more: true, ..self.one("recents", "Fichiers récents", "Open recent", "recent_duo") });
                if let Some(f) = self.file.borrow().as_ref() { l.push(self.fav(&f.to_string_lossy())) }
                if ui.get_has_media() { if !ui.get_lib_open() { l.push(Entry { key: self.key_text("left").into(), ..self.one("left", "Bibliothèque à côté", "Library beside the video", "sidebar_active") }) } if ui.get_lib_open() { l.push(self.one("player", "Revenir au lecteur", "Back to the player", "playback_duo")) } l.push(self.one("stop", "Fermer le fichier", "Close the file", "stop_duo")) }
                l.push(Entry { key: self.key_text("stream").into(), ..self.one("addStream", "Ouvrir un flux réseau", "Open network stream", "streaming_duo") });
                l.push(Entry { key: self.key_text("convert").into(), ..self.one("convertHere", "Convertir", "Convert", "swap_duo") });
                l.push(Entry { sep: true, ..Default::default() });
                l.push(Entry { key: self.key_text("settings").into(), ..self.one("prefs", "Réglages", "Settings", "settings_duo") });
                l.push(self.one("keys", "Raccourcis clavier", "Keyboard shortcuts", "info_duo"));
                l.push(Entry { key: self.key_text("quit").into(), ..self.one("quit", "Quitter", "Quit", "quit_duo") });
                l
            }
            "sort" => { let now = self.set.text("libSort"); let all = library::sorts(&place); let now = if all.iter().any(|s| s.0 == now) { now } else { "title".into() }; all.iter().map(|(id, fr, en)| Entry { checked: now == *id, ..self.one(&format!("sort:{id}"), if *id == "title" && split(&place).0 == "pl" { "Ordre de la playlist" } else if *id == "title" && place == "recent" { "Derniers lus d'abord" } else { fr }, if *id == "title" && split(&place).0 == "pl" { "Playlist order" } else if *id == "title" && place == "recent" { "Last played first" } else { en }, "") }).collect() }
            "view" => vec![Entry { checked: self.grid(), ..self.one("grid", "Grille", "Grid view", "grid") }, Entry { checked: !self.grid(), ..self.one("list", "Liste", "List view", "list") }],
            // comme dans Pylon : ce qu'on ajoute ici va dans la bibliothèque et dans cette colonne
            "add" => vec![self.one("pinFile", "Ajouter un fichier", "Add file", "add"), self.one("pinFolder", "Ajouter un dossier", "Add folder", "new_folder_duo"), Entry { more: true, ..self.one("pinLists", "Ajouter une playlist", "Add playlist", "playlist_duo") }],
            "tile" => { let Some(i) = self.tile(id) else { return }; if i.kind == "head" { return } let p = if matches!(i.kind, "video" | "audio") { format!("file:{}", i.place) } else { i.place }; self.about.replace(p.clone()); self.place_menu(&p, &place) }
            "side" => { if matches!(id, "home" | "videos" | "music" | "network" | "playlists" | "recent" | "add") { return } self.about.replace(id.into()); self.place_menu(id, "") }
            _ => { self.about.replace(place.clone()); self.place_menu(&place, "") }
        };
        self.pop(l, x, y, if kind == "main" { 330.0 } else { 285.0 }, 48.0)
    }
    pub fn pop(&self, l: Vec<Entry>, x: f32, y: f32, wide: f32, step: f32) {
        if l.is_empty() { return }
        let ui = self.ui();
        self.list(l);
        ui.set_menu_x(x); ui.set_menu_y(y); ui.set_menu_w(wide); ui.set_menu_step(step);
        ui.set_menu_open(true);
        self.card()
    }
    pub fn close_menu(&self) { self.ui().set_menu_open(false); self.card() }
    fn place_menu(&self, p: &str, from: &str) -> Vec<Entry> {
        let (k, v) = split(p);
        let d = self.shelf.lib.read();
        let pin = || if d.pins.iter().any(|x| x == p) { self.one("pin", "Désépingler", "Unpin from sidebar", "sidebar_active") } else { self.one("pin", "Épingler à gauche", "Pin to sidebar", "sidebar_active") };
        let (play, queue) = (self.one("play", "Lire", "Play", "playback_duo"), self.one("queue", "Ajouter à la file", "Add to queue", "queue_duo"));
        let lists = Entry { more: true, ..self.one("lists", "Ajouter à une playlist", "Add to playlist", "playlist_duo") };
        let reveal = self.one("reveal", "Montrer dans l'Explorateur", "Show in File Explorer", "folder_duo");
        match k {
            "file" => {
                let m = d.media.get(v);
                let mut l = vec![play];
                if let Some(m) = m.filter(|m| !m.audio) { l.push(if m.watched() { self.one("unseen", "Marquer comme non vu", "Mark as unwatched", "check_selected_duo") } else { self.one("seen", "Marquer comme vu", "Mark as watched", "check_selected_duo") }) }
                l.extend([queue, if d.favorite(v) { self.one("fav", "Retirer des favoris", "Remove from favorites", "favorite_active") } else { self.one("fav", "Ajouter aux favoris", "Add to favorites", "favorite_duo") }, lists]);
                if !crate::net::url(v) { l.extend([self.one("convert", "Convertir", "Convert", "swap_duo"), reveal]) }
                if d.folders.iter().any(|f| library::inside(v, f)) && split(from).1 != parent(v) { l.push(self.one("source", "Aller à son dossier", "Go to source", "arrow_right_duo")) }
                l.push(pin());
                if split(from).0 == "pl" { l.push(self.one("unlist", "Retirer de la playlist", "Remove from playlist", "remove")) }
                if m.is_some_and(|m| m.last > 0) && (from == "recent" || from.starts_with("home")) { l.push(self.one("unplay", "Retirer de l'historique", "Remove from history", "remove")) }
                if d.files.contains(v) { l.push(self.one("unfile", "Retirer de la bibliothèque", "Remove from library", "remove")) }
                l
            }
            "dir" | "sdir" => { let mut l = vec![play, self.one("shuffle", "Lecture aléatoire", "Shuffle", "shuffle_right_duo"), queue, lists, reveal, pin(), self.one("rescan", "Actualiser", "Refresh", "refresh_duo")]; if d.folders.contains(v) { l.push(self.one("unfolder", "Retirer de la bibliothèque", "Remove from library", "remove")) } l }
            "pl" => vec![play, self.one("shuffle", "Lecture aléatoire", "Shuffle", "shuffle_right_duo"), queue, self.one("fillList", "Ajouter des fichiers", "Add files", "add"), self.one("rename", "Renommer", "Rename", "edit"), pin(), self.one("dropList", "Supprimer la playlist", "Delete playlist", "remove")],
            "album" | "artist" | "genre" => vec![play, self.one("shuffle", "Lecture aléatoire", "Shuffle", "shuffle_right_duo"), queue, lists],
            "network" => vec![self.one("addStream", "Ajouter un flux réseau", "Add network stream", "streaming_duo")],
            "playlists" => vec![self.one("newList", "Nouvelle playlist", "New playlist", "playlist_duo")],
            _ => vec![self.one("addFile", "Ajouter des fichiers", "Add files", "add"), self.one("addFolder", "Ajouter un dossier", "Add folder", "new_folder_duo"), self.one("rescan", "Actualiser", "Refresh", "refresh_duo")],
        }
    }
    fn fav(&self, p: &str) -> Entry { if self.shelf.lib.read().favorite(p) { self.one("favNow", "Retirer des favoris", "Remove from favorites", "favorite_active") } else { self.one("favNow", "Ajouter aux favoris", "Add to favorites", "favorite_duo") } }
    /// Ajoute aux favoris ou retire : ce fichier, ou celui qui passe.
    pub fn favorite(self: &Rc<Self>, p: Option<&str>) {
        let Some(p) = p.map(str::to_string).or_else(|| self.file.borrow().as_ref().map(|f| f.to_string_lossy().into_owned())) else { return };
        let on = self.shelf.lib.edit(|d| d.toggle_favorite(&p));
        self.shelf.lib.save();
        self.say(if on { self.l("Ajouté aux favoris", "Added to favorites") } else { self.l("Retiré des favoris", "Removed from favorites") });
        self.show_shelf()
    }
    /// Demande avant de retirer quelque chose.
    fn sure(&self, id: &str, fr: &str, en: &str) { self.list(vec![Entry { tint: true, ..entry(id, if self.fr.get() { fr } else { en }, self.ico("remove")) }, self.one("no", "Annuler", "Cancel", "")]) }
    pub fn pick_menu(self: &Rc<Self>, id: &str) {
        let p = self.about.borrow().clone();
        let (k, v) = split(&p);
        let lib = &self.shelf.lib;
        let paths = || self.view(|x| x.paths_of(&p));
        // choix qui ouvrent une suite
        match id {
            "lists" => {
                let mut l: Vec<Entry> = lib.read().lists.iter().map(|x| entry(&format!("to:{}", x.id), &library::shown(&x.name, self.fr.get()), Image::default())).collect();
                if !l.is_empty() { l.push(Entry { sep: true, ..Default::default() }) }
                l.push(self.one("toNew", "Nouvelle playlist", "New playlist", "add"));
                return self.list(l)
            }
            "pinLists" => {
                let d = lib.read();
                let mut l: Vec<Entry> = d.lists.iter().filter(|x| !d.pins.contains(&format!("pl:{}", x.id))).map(|x| entry(&format!("pinList:{}", x.id), &library::shown(&x.name, self.fr.get()), Image::default())).collect();
                if !l.is_empty() { l.push(Entry { sep: true, ..Default::default() }) }
                l.push(self.one("pinNewList", "Nouvelle playlist", "New playlist", "add"));
                drop(d);
                return self.list(l)
            }
            "recents" => {
                let d = lib.read();
                let mut r: Vec<_> = d.media.iter().filter(|(p, m)| m.last > 0 && (crate::net::url(p) || Path::new(p).exists())).collect();
                r.sort_by_key(|x| -x.1.last);
                let mut l: Vec<Entry> = r.iter().take(10).map(|(p, m)| entry(&format!("play:{p}"), &m.label(), Image::default())).collect();
                if l.is_empty() { l.push(self.one("no", "Rien pour l'instant", "Nothing yet", "")) }
                drop(d);
                return self.list(l)
            }
            "dropList" => return self.sure("dropList!", "Supprimer cette playlist", "Delete this playlist"),
            "unfolder" => return self.sure("unfolder!", "Retirer ce dossier", "Remove this folder"),
            _ => {}
        }
        self.close_menu();
        if self.convert_picked(id) { return }
        if let Some(s) = id.strip_prefix("set:") { return self.pref_pick(s) }
        if let Some(s) = id.strip_prefix("sort:") { self.set.set("libSort", s); self.keep(); return self.show_shelf() }
        if let Some(n) = id.strip_prefix("to:") { return self.to_list(n.parse().unwrap_or(0), paths()) }
        if let Some(n) = id.strip_prefix("pinList:") { return self.pinned(lib.edit(|d| d.pin(vec![format!("pl:{n}")]))) }
        if let Some(p) = id.strip_prefix("play:") { return self.open_with(Path::new(p), vec![]) }
        match id {
            "left" => self.beside(),
            "favNow" => self.favorite(None),
            "fav" => self.favorite(Some(v)),
            "open" => self.pick(),
            "library" => self.library_here(),
            "addStream" => self.net_box(),
            "convert" => self.convert_box(Some(v.into())),
            "convertHere" => { let f = self.file.borrow().clone(); self.convert_box(f) }
            "player" => self.library(false),
            "stop" => self.close_file(),
            "prefs" => self.prefs("general"),
            "keys" => self.prefs("controls"),
            "quit" => self.quit(),
            "grid" | "list" => { self.set.set("libView", id); self.keep(); self.show_shelf(); self.ui().invoke_lib_to(0.0) }
            "addFile" => { let l = ask(&self.ui(), Ask::Many); if !l.is_empty() { lib.add(&l); lib.scan(self.vlc()); self.show_shelf() } }
            "addFolder" => { if let Some(f) = self.add_folder() { if !self.ui().get_lib_open() { self.library(true) } self.goto(&format!("dir:{}", f.display())) } }
            "pinFile" => { let l = ask(&self.ui(), Ask::Many); if !l.is_empty() { let n = lib.pin_files(&l); lib.scan(self.vlc()); self.pinned(n) } }
            "pinFolder" => if let Some(f) = ask(&self.ui(), Ask::Folder).first() { let n = lib.pin_folder(f); lib.scan(self.vlc()); self.pinned(n) },
            "pinNewList" => { *self.shelf.picked.borrow_mut() = vec![]; self.name_box(0); self.shelf.pin_new.set(true) }
            "newList" => { *self.shelf.picked.borrow_mut() = vec![]; self.name_box(0) }
            "toNew" => { *self.shelf.picked.borrow_mut() = paths().into_iter().map(PathBuf::from).collect(); self.name_box(0) }
            "rename" => self.name_box(v.parse().unwrap_or(0)),
            "fillList" => self.fill_list(v.parse().unwrap_or(0)),
            "play" if k == "file" => { let mine = self.shelf.items.borrow().iter().position(|i| i.0.place == v); match mine { Some(i) => self.open_tile(&i.to_string()), None => self.open_with(Path::new(v), vec![]) } }
            "play" => self.open_all(&p, false),
            "shuffle" => self.open_all(&p, true),
            "queue" => self.enqueue(paths()),
            "reveal" => { use std::os::windows::process::CommandExt; let _ = std::process::Command::new("explorer.exe").raw_arg(if k == "file" { format!("/select,\"{v}\"") } else { format!("\"{v}\"") }).spawn(); }
            "source" => if let Some(to) = self.source_of(v) { self.goto(&to) },
            "rescan" => lib.scan(self.vlc()),
            "no" => {}
            _ => {
                lib.edit(|d| match id {
                    "pin" => if let Some(i) = d.pins.iter().position(|x| *x == p) { d.pins.remove(i); } else { d.pins.push(p.clone()) },
                    "seen" | "unseen" => if let Some(m) = d.media.get_mut(v) { m.seen = id == "seen"; m.pos = 0 },
                    "unplay" => if let Some(m) = d.media.get_mut(v) { m.last = 0; m.pos = 0 },
                    "unlist" => { let id = split(&self.shelf.place.borrow()).1.to_string(); if let Some(l) = d.lists.iter_mut().find(|l| l.id.to_string() == id) { l.items.retain(|x| x != v) } }
                    "unfile" => { d.files.remove(v); if !d.folders.iter().any(|f| library::inside(v, f)) { d.media.remove(v); } }
                    "dropList!" => { d.lists.retain(|l| l.id.to_string() != v); d.pins.retain(|x| *x != p) }
                    _ => {}
                });
                if id == "unfolder!" { lib.remove_folder(v) }
                lib.save();
                self.show_shelf()
            }
        }
    }
    /// Boîte du nom : 0 pour une nouvelle playlist, sinon celle à renommer.
    pub fn name_box(self: &Rc<Self>, id: u32) {
        let ui = self.ui();
        self.shelf.naming.set(id);
        self.shelf.pin_new.set(false);
        ui.set_name_title(if id == 0 { self.l("Nouvelle playlist", "New playlist") } else { self.l("Renommer la playlist", "Rename playlist") }.into());
        ui.set_name_text(self.shelf.lib.read().lists.iter().find(|l| l.id == id).map_or(String::new(), |l| l.name.clone()).into());
        ui.set_name_files(id == 0);
        ui.set_name_count(self.shelf.picked.borrow().len() as i32);
        ui.set_name_open(true);
        self.card()
    }
    pub fn name_choose(&self) { let l = ask(&self.ui(), Ask::Many); self.shelf.picked.borrow_mut().extend(l); self.ui().set_name_count(self.shelf.picked.borrow().len() as i32) }
    pub fn name_close(&self) { let ui = self.ui(); ui.set_name_open(false); self.shelf.picked.borrow_mut().clear(); ui.invoke_refocus(); self.card() }
    pub fn name_save(self: &Rc<Self>, t: &str) {
        let (id, t) = (self.shelf.naming.get(), t.trim());
        if t.is_empty() { return }
        let l: Vec<String> = self.shelf.picked.borrow_mut().drain(..).map(|p| p.to_string_lossy().into_owned()).collect();
        self.shelf.lib.edit(|d| if let Some(x) = d.lists.iter_mut().find(|x| x.id == id) { x.name = t.into() } else {
            let id = d.lists.iter().map(|l| l.id).max().unwrap_or(0) + 1;
            d.lists.push(List { id, name: t.into(), items: l });
            if self.shelf.pin_new.get() { d.pin(vec![format!("pl:{id}")]); }
            d.lists.sort_by_cached_key(|l| natural(&l.name));
        });
        self.shelf.lib.save();
        self.name_close();
        if id == 0 { self.toast(&format!("Playlist « {t} » {}", self.l("créée", "created"))) }
        self.show_shelf()
    }
    pub fn bind_shelf(self: &Rc<Self>, ui: &crate::Main) {
        ui.set_tiles(self.shelf.tiles.clone().into());
        ui.set_menu(self.shelf.menu.clone().into());
        macro_rules! on { ($($set:ident($($a:ident),*) $f:expr;)*) => { $({ let app = self.clone(); ui.$set(move |$($a),*| { #[allow(clippy::redundant_closure_call)] ($f)(&app) }); })* } }
        on! {
            on_lib_go(p) |a: &Rc<App>| if let ("file", f) = split(&p) { a.open_with(Path::new(f), vec![]) } else { a.goto(&p) };
            on_lib_back() |a: &Rc<App>| a.turn_page(true);
            on_lib_next() |a: &Rc<App>| a.turn_page(false);
            on_lib_tile(i) |a: &Rc<App>| a.open_tile(&i);
            on_lib_menu(k, i, n, x, y) |a: &Rc<App>| a.menu(&k, &i, &n, x, y);
            on_lib_filter(t) |a: &Rc<App>| { *a.shelf.filter.borrow_mut() = t.trim().into(); a.show_shelf(); a.ui().invoke_lib_to(0.0) };
            on_lib_add() |a: &Rc<App>| a.add_here();
            on_lib_near() |a: &Rc<App>| a.near();
            on_lib_full() |a: &Rc<App>| a.library(true);
            on_lib_beside() |a: &Rc<App>| a.beside();
            on_lib_span() |a: &Rc<App>| { a.set.set("leftWidth", a.ui().get_side_span().round() as f64); a.keep() };
            on_lib_player() |a: &Rc<App>| a.library(false);
            on_lib_queue() |a: &Rc<App>| { a.library(false); a.show_tab("queue") };
            on_painted() |a: &Rc<App>| if a.shelf.pics.collect() { a.fill(true) };
            on_menu_pick(i) |a: &Rc<App>| a.pick_menu(&i);
            on_menu_away() |a: &Rc<App>| a.close_menu();
            on_name_save(t) |a: &Rc<App>| a.name_save(&t);
            on_name_away() |a: &Rc<App>| a.name_close();
            on_name_choose() |a: &Rc<App>| a.name_choose();
        }
        // la largeur se range tout de suite ; un simple défilement ne fait que remplir
        let (a, wide) = (self.clone(), Cell::new(0.0f32));
        ui.on_lib_flow(move || { let w = a.ui().get_lib_w(); if wide.replace(w) != w { a.flow() } else { a.fill(false) } });
    }
}
