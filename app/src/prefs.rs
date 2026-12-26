//! Réglages : chaque page est une liste de lignes. N'y figurent que des réglages que RLC applique vraiment.
use crate::{panel, pylon, shelf::icon, store, App, Entry, Ico, Row, Side, T};
use slint::{Color, ComponentHandle, Model, ModelRc};
use std::rc::Rc;

pub const ACCENTS: [u32; 10] = [0x38BDF8, 0xD37918, 0xE15032, 0xC49E23, 0x19A234, 0x18AAD3, 0x185DD3, 0x8E42FF, 0xF052B3, 0xAFAFAF];
const PAGES: [(&str, &str, &str, &str); 9] = [("general", "Général", "General", "preferences"), ("interface", "Interface", "Interface", "interface"), ("privacy", "Confidentialité", "Privacy", "privacy"), ("controls", "Commandes", "Controls", "hotkeys"),
    ("playback", "Lecture", "Playback", "playback"), ("video", "Vidéo", "Video", "video"), ("audio", "Audio", "Audio", "audio"), ("subs", "Sous-titres", "Subtitles", "subtitles"), ("library", "Bibliothèque", "Library", "folder")];
const LANGS: [(&str, &str, &str, &str); 9] = [("", "Celle du fichier", "The file's own", ""), ("fr", "Français", "French", "fre,fra,fr"), ("en", "Anglais", "English", "eng,en"), ("es", "Espagnol", "Spanish", "spa,es"), ("de", "Allemand", "German", "ger,deu,de"), ("it", "Italien", "Italian", "ita,it"), ("pt", "Portugais", "Portuguese", "por,pt"), ("ja", "Japonais", "Japanese", "jpn,ja"), ("ar", "Arabe", "Arabic", "ara,ar")];
/// Ce que VLC ne lit qu'à son démarrage.
const ENGINE: [&str; 5] = ["hwdec", "deint", "audLang", "subLang", "subsOn"];
fn row(kind: &str, id: &str, text: &str) -> Row { Row { kind: kind.into(), id: id.into(), text: text.into(), ..Default::default() } }

impl App {
    pub fn accent(&self) -> String { let a = self.set.text("accent"); if a.len() == 7 && u32::from_str_radix(&a[1..], 16).is_ok() { a } else { "#38BDF8".into() } }
    /// Langue et couleur du thème, sur toute l'interface.
    pub fn dress(self: &Rc<Self>) {
        let ui = self.ui();
        let fr = match self.set.text("language").as_str() { "fr" => true, "en" => false, _ => unsafe { windows::Win32::Globalization::GetUserDefaultUILanguage() & 0x3ff == 0x0c } };
        self.fr.set(fr);
        let (t, a) = (ui.global::<T>(), self.accent());
        t.set_fr(fr);
        let c = u32::from_str_radix(&a[1..], 16).unwrap_or(0x38BDF8);
        let shade = |k: f32| Color::from_rgb_u8(((c >> 16 & 255) as f32 * k) as u8, ((c >> 8 & 255) as f32 * k) as u8, ((c & 255) as f32 * k) as u8);
        t.set_accent(shade(1.0));
        t.set_accent_dim(shade(0.37));
        t.set_accent_mid(shade(0.8125));
        let light = 0.299 * (c >> 16 & 255) as f32 + 0.587 * (c >> 8 & 255) as f32 + 0.114 * (c & 255) as f32;
        t.set_on_accent(if light > 105.0 { Color::from_rgb_u8(0x15, 0x15, 0x15) } else { Color::from_rgb_u8(255, 255, 255) });
        t.set_accents(ACCENTS.map(|c| Color::from_argb_encoded(0xff000000 | c)).as_slice().into());
        let i = ui.global::<Ico>();
        i.set_video(icon("video_duo", &a)); i.set_audio(icon("audio_duo", &a)); i.set_subs(icon("subtitles_duo", &a)); i.set_playback(icon("playback_selected_duo", &a)); i.set_queue(icon("queue_duo", &a)); i.set_bookmarks(icon("bookmarks_duo", &a)); i.set_chapters(icon("chapters_duo", &a));
        self.refresh();
        self.show_shelf();
        self.show_prefs();
    }
    pub fn prefs(self: &Rc<Self>, page: &str) {
        let ui = self.ui();
        if ui.get_mini() { self.mini() }
        ui.set_panel_open(false);
        *self.page.borrow_mut() = (page.into(), String::new());
        ui.set_prefs_open(true);
        self.show_prefs();
        ui.invoke_pref_top();
        self.card();
        self.wake()
    }
    pub fn close_prefs(self: &Rc<Self>) { let ui = self.ui(); ui.set_prefs_open(false); ui.invoke_refocus(); self.keep(); self.card() }
    fn choices(&self, id: &str) -> Vec<(String, String)> {
        let l = |v: &[(&str, &'static str, &'static str)]| v.iter().map(|(a, f, e)| (a.to_string(), self.l(f, e).to_string())).collect::<Vec<_>>();
        let clicks = [("", "Rien", "Nothing"), ("play", "Lecture ou pause", "Play or pause"), ("full", "Plein écran", "Full screen"), ("mute", "Couper le son", "Mute")];
        match id {
            "language" => l(&[("", "Celle de l'ordinateur", "Same as the computer"), ("fr", "Français", "Français"), ("en", "English", "English")]),
            "clickAction" => l(&clicks),
            "doubleAction" => l(&[("", "Plein écran", "Full screen"), ("play", "Lecture ou pause", "Play or pause"), ("mute", "Couper le son", "Mute"), ("none", "Rien", "Nothing")]),
            "hwheelAction" => l(&[("", "Avancer ou reculer", "Seek"), ("volume", "Volume", "Volume"), ("none", "Rien", "Nothing")]),
            "wheelAction" => l(&[("", "Volume", "Volume"), ("seek", "Avancer ou reculer", "Seek"), ("none", "Rien", "Nothing")]),
            "resumeMode" => l(&[("ask", "Me le proposer", "Ask me"), ("always", "Toujours", "Always"), ("never", "Jamais", "Never")]),
            "after" => l(&[("", "Lire le suivant", "Play the next one"), ("stop", "S'arrêter", "Stop"), ("close", "Quitter RLC", "Quit RLC")]),
            "hwdec" => l(&[("", "Automatique", "Automatic"), ("d3d11va", "Direct3D 11", "Direct3D 11"), ("dxva2", "DirectX (DXVA 2)", "DirectX (DXVA 2)"), ("none", "Désactivé", "Off")]),
            "deint" => l(&[("", "Automatique", "Automatic"), ("1", "Toujours", "Always"), ("0", "Jamais", "Never")]),
            "startVol" => l(&[("", "Le dernier utilisé", "The last one used"), ("25", "25 %", "25 %"), ("50", "50 %", "50 %"), ("75", "75 %", "75 %"), ("100", "100 %", "100 %")]),
            "volMax" => l(&[("", "200 %", "200 %"), ("150", "150 %", "150 %"), ("100", "100 % (sans amplifier)", "100 % (no boost)")]),
            "stereo" => l(&[("1", "Stéréo", "Stereo"), ("7", "Mono", "Mono"), ("3", "Gauche", "Left"), ("4", "Droite", "Right"), ("2", "Stéréo inversée", "Reverse stereo")]),
            "eq" => std::iter::once((String::new(), self.l("Aucun", "None").to_string())).chain(self.eq_names.borrow().iter().map(|n| (n.clone(), n.clone()))).collect(),
            "subColor" => l(&[("", "Blanc", "White"), ("16776960", "Jaune", "Yellow"), ("65280", "Vert", "Green"), ("65535", "Cyan", "Cyan"), ("12105912", "Gris", "Gray")]),
            "audLang" | "subLang" => LANGS.iter().map(|x| (x.0.to_string(), self.l(x.1, x.2).to_string())).collect(),
            _ => vec![],
        }
    }
    fn now(&self, id: &str) -> String { match id { "stereo" => self.set.get(id).unwrap_or(1.0).to_string(), "resumeMode" => { let v = self.set.text(id); if v.is_empty() { "ask".into() } else { v } } _ => self.set.text(id) } }
    fn page_rows(&self, page: &str) -> Vec<Row> {
        let s = &self.set;
        let head = |f: &'static str, e: &'static str| row("head", "", self.l(f, e));
        let pick = |id: &str, f: &'static str, e: &'static str| { let now = self.now(id); let name = self.choices(id).into_iter().find(|c| c.0 == now).map_or(if now == "Custom" { self.l("Personnalisé", "Custom").to_string() } else { now.clone() }, |c| c.1); Row { value: name.into(), ..row("choice", id, self.l(f, e)) } };
        let flip = |id: &str, f: &'static str, e: &'static str| Row { on: s.on(id), ..row("toggle", id, self.l(f, e)) };
        let slide = |id: &str, f: &'static str, e: &'static str, unit: &str| { let v = s.num(id); Row { value: format!("{v}{unit}").into(), at: store::place(id, v), ..row("slider", id, self.l(f, e)) } };
        let button = |id: &str, f: &'static str, e: &'static str| row("button", id, self.l(f, e));
        let note = |f: &'static str, e: &'static str| row("note", "", self.l(f, e));
        match page {
            "general" => {
                let mut l = vec![head("Apparence", "Appearance"), pick("language", "Langue", "Language"), row("accents", "", self.l("Couleur du thème", "Accent color")),
                    head("Démarrage", "Startup"), flip("rememberWindow", "Retrouver la fenêtre comme je l'ai laissée", "Remember the window size and position"), flip("startFull", "Ouvrir les vidéos en plein écran", "Open videos in full screen"), flip("onTop", "Garder RLC devant les autres fenêtres", "Keep RLC on top of other windows")];
                if pylon::there() { l.extend([head("Pylon", "Pylon"), note("Dossiers, positions, playlists, signets et réglages. Rien n'est changé dans Pylon.", "Folders, positions, playlists, bookmarks and settings. Nothing is changed in Pylon."), row("gap", "", ""), button("import", "Reprendre mes données de Pylon", "Take over my Pylon data")]) }
                l.extend([row("gap", "", ""), button("hello", "Revoir l'écran de bienvenue", "Show the welcome screen again")]);
                l.extend([head("Mises à jour", "Updates"), flip("updates", "Regarder sur GitHub au démarrage", "Check GitHub at startup"), button("look", "Rechercher une mise à jour", "Check for updates")]);
                if let Some((v, _)) = &*self.news.found.borrow() { l.extend([row("note", "", &format!("RLC {v} {}", self.l("est disponible", "is available"))), button("page", "Ouvrir la page de téléchargement", "Open the download page")]) }
                l.extend([head("À propos", "About"), row("note", "", &format!("RLC {}, {}", env!("CARGO_PKG_VERSION"), self.l("lecture assurée par VLC (libVLC 3)", "playback by VLC (libVLC 3)"))), note("Le moteur vient de VideoLAN. Licences : dossier « licenses » de RLC.", "The engine comes from VideoLAN. Licenses: RLC's “licenses” folder.")]);
                l
            }
            "interface" => vec![head("Lecteur", "Player"), slide("hideAfter", "Masquer les barres en plein écran après", "Hide the bars in full screen after", " s"), flip("titleFile", "Afficher le nom du fichier en haut", "Show the file name at the top")],
            "privacy" => vec![head("Historique", "History"), flip("history", "Garder la liste des fichiers lus", "Keep a list of played files"), flip("remember", "Retenir où j'en suis dans chaque fichier", "Remember my position in each file"), row("gap", "", ""), button("forget", "Effacer l'historique et les positions", "Clear history and positions")],
            "controls" => {
                let mut l = vec![head("Souris", "Mouse"), pick("clickAction", "Clic sur l'image", "Click on the picture"), pick("doubleAction", "Double-clic sur l'image", "Double click on the picture"), pick("wheelAction", "Molette", "Wheel"), pick("hwheelAction", "Défilement gauche-droite", "Horizontal scroll"), flip("wheelReverse", "Inverser la molette", "Reverse the wheel"),
                    head("Sauts et volume", "Jumps and volume"), slide("skip1", "Saut court", "Short jump", " s"), slide("skip2", "Saut moyen", "Medium jump", " s"), slide("skip3", "Saut long", "Long jump", " s"), slide("skip4", "Saut très long", "Very long jump", " s"), slide("volumeStep", "Pas du volume", "Volume step", " %"), head("Clavier", "Keyboard")];
                l.push(note("Clique sur une touche, puis appuie sur celle que tu veux. Échap annule.", "Click a key, then press the one you want. Esc cancels."));
                let now = self.catching.borrow().clone();
                l.extend(crate::keys::ACTIONS.iter().map(|k| if k.id == "#" { head(k.fr, k.en) } else { Row { on: now == k.id, value: if now == k.id { self.l("Appuie sur une touche…", "Press a key…").into() } else { self.key_text(k.id).into() }, ..row("key", k.id, self.l(k.fr, k.en)) } }));
                l.extend([row("gap", "", ""), button("keysreset", "Remettre les touches d'origine", "Restore the original keys")]);
                l
            }
            "playback" => vec![head("Ouverture", "Opening"), pick("resumeMode", "Reprendre où je me suis arrêté", "Continue where I left off"), flip("autoplay", "Lancer la lecture dès l'ouverture", "Start playing as soon as a file opens"), slide("defSpeed", "Vitesse au départ", "Default speed", "x"),
                head("Enchaînement", "Order"), pick("after", "À la fin d'un fichier", "When a file ends"), flip("repeat", "Répéter la liste", "Repeat the list"), flip("keepAwake", "Empêcher la mise en veille pendant une vidéo", "Keep the screen on during a video")],
            "video" => vec![head("Décodage", "Decoding"), pick("hwdec", "Accélération par la carte graphique", "Hardware acceleration"), pick("deint", "Désentrelacer", "Deinterlace"),
                head("Couleurs", "Colors"), slide("hue", "Teinte", "Hue", "°"), slide("bri", "Luminosité", "Brightness", ""), slide("con", "Contraste", "Contrast", ""), slide("sat", "Saturation", "Saturation", ""), slide("gam", "Gamma", "Gamma", ""), row("gap", "", ""), button("picreset", "Remettre l'image d'origine", "Reset the picture")],
            "audio" => vec![head("Volume", "Volume"), pick("startVol", "Volume au démarrage", "Volume at startup"), pick("volMax", "Volume maximum", "Maximum volume"), head("Son", "Sound"), pick("audLang", "Langue préférée", "Preferred language"), pick("stereo", "Mode stéréo", "Stereo mode"), pick("eq", "Égaliseur", "Equalizer")],
            "subs" => vec![head("Chargement", "Loading"), flip("subsOn", "Charger les sous-titres posés à côté de la vidéo", "Load subtitles found next to the video"), pick("subLang", "Langue préférée", "Preferred language"),
                head("Apparence", "Appearance"), pick("subColor", "Couleur du texte", "Text color"), slide("subSize", "Taille", "Size", " %"), slide("subOutline", "Contour", "Outline", " px"), slide("subOffset", "Décalage vertical", "Vertical offset", " px"), slide("subBg", "Opacité du fond", "Background opacity", " %"), flip("subBold", "Gras", "Bold")],
            _ => {
                let mut l = vec![head("Dossiers suivis", "Media folders")];
                let d = self.shelf.lib.read();
                if d.folders.is_empty() { l.push(note("Aucun dossier pour l'instant", "No folder yet")) }
                l.extend(d.folders.iter().map(|f| row("folder", f, f)));
                l.extend([row("gap", "", ""), button("addFolder", "Ajouter un dossier", "Add a folder"), row("gap", "", ""), button("rescan", "Actualiser la bibliothèque", "Refresh the library"), row("gap", "", ""), note("Retirer un dossier ne supprime aucun fichier de l'ordinateur.", "Removing a folder never deletes files from your computer.")]);
                l
            }
        }
    }
    pub fn show_prefs(&self) {
        let ui = self.ui();
        if !ui.get_prefs_open() { return }
        let (page, find) = self.page.borrow().clone();
        let mut side = vec![];
        for (i, (id, f, e, ic)) in PAGES.iter().enumerate() {
            if i == 0 || i == 4 { side.push(Side { text: self.l(if i == 0 { "Application" } else { "Médias" }, if i == 0 { "App" } else { "Media" }).into(), ..Default::default() }) }
            side.push(Side { id: (*id).into(), text: self.l(f, e).into(), icon: icon(ic, &self.accent()), on: find.is_empty() && *id == page, tint: true });
        }
        ui.set_pages(side.as_slice().into());
        let rows = if find.is_empty() { self.page_rows(&page) } else {
            let mut l = vec![];
            for p in PAGES { let m: Vec<Row> = self.page_rows(p.0).into_iter().filter(|r| !matches!(r.kind.as_str(), "head" | "gap" | "note") && r.text.to_lowercase().contains(&find)).collect(); if !m.is_empty() { l.push(row("head", "", self.l(p.1, p.2))); l.extend(m) } }
            if l.is_empty() { l.push(row("head", "", self.l("Aucun résultat", "No results"))) }
            l
        };
        ui.set_prefs_title(if find.is_empty() { PAGES.iter().find(|p| p.0 == page).map_or("", |p| self.l(p.1, p.2)) } else { self.l("Recherche", "Search") }.into());
        // sur place si la page est la même : un curseur tenu n'est pas remplacé
        let old = ui.get_prefs();
        if old.row_count() == rows.len() && rows.iter().zip(old.iter()).all(|(a, b)| a.kind == b.kind && a.id == b.id) { for (i, r) in rows.into_iter().enumerate() { if old.row_data(i).as_ref() != Some(&r) { old.set_row_data(i, r) } } } else { ui.set_prefs(ModelRc::new(slint::VecModel::from(rows))) }
    }
    pub fn pref_menu(self: &Rc<Self>, id: &str, x: f32, y: f32) {
        let now = self.now(id);
        let l = self.choices(id).into_iter().map(|(v, t)| Entry { id: format!("set:{id}={v}").into(), text: t.into(), checked: v == now, ..Default::default() }).collect();
        self.pop(l, x, y, 318.0, 38.0)
    }
    pub fn pref_pick(self: &Rc<Self>, s: &str) {
        let (id, v) = s.split_once('=').unwrap_or((s, ""));
        if id == "eq" || id == "stereo" { self.pick_option(id, v) } else { self.set.set(id, v); self.effect(id) }
        self.show_prefs()
    }
    pub fn pref(self: &Rc<Self>, kind: &str, id: &str, at: f32) {
        match (kind, id) {
            ("toggle", _) => { self.set.set(id, !self.set.on(id)); self.effect(id) }
            ("slider", _) => { self.set.set(id, store::snap(id, at as f64)); self.effect(id) }
            ("reset", _) => { self.set.set(id, store::range(id).3); self.effect(id) }
            ("accent", _) => { self.set.set("accent", format!("#{:06X}", ACCENTS[(at as usize).min(9)])); self.dress(); self.keep() }
            ("folder", _) => { self.shelf.lib.remove_folder(id); self.shelf.lib.save(); self.show_shelf() }
            (_, "addFolder") => { self.add_folder(); }
            (_, "rescan") => { self.shelf.lib.scan(self.vlc()); self.toast(self.l("Actualisation lancée", "Refreshing")) }
            (_, "import") => self.import(),
            ("key", _) => { let same = *self.catching.borrow() == id; *self.catching.borrow_mut() = if same { String::new() } else { id.into() }; self.ui().invoke_refocus() }
            ("unkey", _) => { self.catching.borrow_mut().clear(); self.set.set(&format!("key:{id}"), "none"); self.keep() }
            (_, "keysreset") => self.keys_reset(),
            (_, "look") => self.look(true),
            (_, "page") => if let Some((_, u)) = &*self.news.found.borrow() { crate::net::browse(u) },
            (_, "hello") => return self.hello(),
            (_, "forget") => { self.shelf.lib.forget(); self.shelf.lib.save(); self.show_shelf(); self.toast(self.l("Historique effacé", "History cleared")) }
            (_, "picreset") => { self.set.clear(&["hue", "bri", "con", "sat", "gam"]); self.apply("hue") }
            _ => {}
        }
        self.show_prefs()
    }
    /// Applique un réglage tout de suite.
    fn effect(self: &Rc<Self>, id: &str) {
        match id {
            "language" => self.dress(),
            "onTop" => self.on_top(),
            "titleFile" => self.ui().set_show_name(self.set.on(id)),
            "volMax" => { let v = self.level.get(); if v > self.top() { self.set_level(v) } }
            "repeat" => self.ends(),
            _ if ENGINE.contains(&id) => { let a = self.clone(); self.restyle.start(slint::TimerMode::SingleShot, std::time::Duration::from_millis(600), move || a.restart()) }
            _ if id.starts_with("sub") || ["hue", "bri", "con", "sat", "gam"].contains(&id) => self.apply(id),
            _ => {}
        }
        self.keep()
    }
    pub fn on_top(&self) { use slint::winit_030::{winit::window::WindowLevel, WinitWindowAccessor}; let on = self.set.on("onTop") || self.ui().get_mini() || self.test; self.ui().window().with_winit_window(|w| w.set_window_level(if on { WindowLevel::AlwaysOnTop } else { WindowLevel::Normal })); }
    pub fn top(&self) -> f32 { self.set.text("volMax").parse::<f32>().map_or(2.0, |v| v / 100.0) }
    /// Options données à VLC à son démarrage.
    pub fn engine_options(s: &store::Store) -> Vec<String> {
        let mut o = panel::sub_options(s);
        let v = s.text("hwdec"); if !v.is_empty() { o.push(format!("--avcodec-hw={v}")) }
        let v = s.text("deint"); if !v.is_empty() { o.push(format!("--deinterlace={v}")) }
        for (id, k) in [("audLang", "audio"), ("subLang", "sub")] { let v = s.text(id); if let Some(l) = LANGS.iter().find(|l| l.0 == v && !v.is_empty()) { o.push(format!("--{k}-language={}", l.3)) } }
        if !s.on("subsOn") { o.push("--no-sub-autodetect-file".into()) }
        o
    }
    pub fn bind_prefs(self: &Rc<Self>, ui: &crate::Main) {
        let a = self.clone(); ui.on_pref_page(move |p| { a.catching.borrow_mut().clear(); *a.page.borrow_mut() = (p.into(), String::new()); a.show_prefs(); a.ui().invoke_pref_top() });
        let a = self.clone(); ui.on_pref_act(move |k, i, _, at| a.pref(&k, &i, at));
        let a = self.clone(); ui.on_pref_drop(move |i, x, y| a.pref_menu(&i, x, y));
        let a = self.clone(); ui.on_pref_away(move || { a.catching.borrow_mut().clear(); a.close_prefs() });
        let a = self.clone(); ui.on_pref_find(move |t| { a.page.borrow_mut().1 = t.trim().to_lowercase(); a.show_prefs(); a.ui().invoke_pref_top() });
    }
}
