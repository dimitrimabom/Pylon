//! Contenu du panneau de droite : chaque onglet est une liste de lignes, et `act` traite ce que l'utilisateur y fait.
use crate::{clock, library::brief, store, vlc::Kind, App, Main, Row};
use slint::{ComponentHandle, Model};
use std::rc::Rc;

pub const SPEEDS: [f64; 8] = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 4.0];
const BANDS: [&str; 11] = ["Preamp", "60 Hz", "170 Hz", "310 Hz", "600 Hz", "1 kHz", "3 kHz", "6 kHz", "12 kHz", "14 kHz", "16 kHz"];
pub const RATIOS: [&str; 5] = ["", "16:9", "4:3", "1:1", "21:9"];
pub const CROPS: [&str; 5] = ["", "16:9", "4:3", "1:1", "235:100"];

fn row(kind: &str, id: &str, text: &str) -> Row { Row { kind: kind.into(), id: id.into(), text: text.into(), ..Default::default() } }
pub fn ratio_name(r: &str, none: &str) -> String { match r { "" => none.into(), "235:100" => "2.35:1".into(), r => r.into() } }

/// Options de sous-titres que VLC ne prend qu'à son démarrage.
pub fn sub_options(s: &store::Store) -> Vec<String> {
        let mut o = vec![
            format!("--freetype-color={}", s.text("subColor").parse().unwrap_or(0xFFFFFF)), format!("--freetype-rel-fontsize={}", (1600.0 / s.num("subSize")).round()),
            format!("--freetype-outline-thickness={}", s.num("subOutline")), format!("--freetype-background-opacity={}", (s.num("subBg") * 2.55).round()), "--freetype-background-color=0".into(), format!("--sub-margin={}", s.num("subOffset")),
        ];
        if s.on("subBold") { o.push("--freetype-bold".into()) }
        o
    }
impl App {
    pub fn l(&self, fr: &'static str, en: &'static str) -> &'static str { if self.fr.get() { fr } else { en } }
    fn slider(&self, id: &str, text: &str, value: String) -> Row {
        Row { value: value.into(), at: store::place(id, self.set.num(id)), from: match id { "adelay" | "sdelay" => store::place(id, 0.0), _ => 0.0 },
            labels: match id { "adelay" | "sdelay" => 1, "speed" => 2, _ => 0 }, ..row("slider", id, text) }
    }
    /// Liste repliée ; ouverte, ses choix suivent.
    fn choice(&self, out: &mut Vec<Row>, id: &str, text: &str, now: &str, all: &[(String, String)]) {
        let open = *self.unfolded.borrow() == id;
        let name = all.iter().find(|a| a.0 == now).map_or("", |a| a.1.as_str());
        out.push(Row { value: name.into(), on: open, ..row("choice", id, text) });
        if open { out.extend(all.iter().map(|a| Row { value: a.0.as_str().into(), on: a.0 == now, ..row("option", id, &a.1) })) }
    }
    fn rows(&self, tab: &str) -> Vec<Row> {
        let (set, vlc, mut o) = (&self.set, self.vlc(), vec![]);
        let s = |v: &[(&str, &str)]| v.iter().map(|(a, b)| (a.to_string(), b.to_string())).collect::<Vec<_>>();
        let pc = |id: &str| format!("{:.0} %", set.num(id) * 100.0);
        let sec = |id: &str| format!("{:.3} s", set.num(id));
        match tab {
            "video" | "audio" | "subs" => {
                let k = match tab { "video" => Kind::Video, "audio" => Kind::Audio, _ => Kind::Subs };
                let added = self.added.borrow();
                let line = |(id, name, on): &(i32, String, bool)| {
                    let own = added.iter().find(|a| k == Kind::Subs && a.0 == *id);
                    Row { value: id.to_string().into(), on: *on, ..row("line", "track", &match own { Some(a) => a.1.clone(), None if *id < 0 => self.l("Aucune", "None").into(), None => name.replace("Track ", self.l("Piste ", "Track ")) }) }
                };
                let all = vlc.tracks(k);
                o.push(row("title", "", self.l("Pistes intégrées", "Embedded tracks")));
                o.extend(all.iter().filter(|t| k != Kind::Subs || !added.iter().any(|a| a.0 == t.0)).map(line));
                if tab == "audio" {
                    let now = set.text("device");
                    o.push(row("rule", "", ""));
                    o.push(row("title", "refresh", self.l("Périphérique de sortie", "Output device")));
                    o.extend(vlc.devices().iter().map(|(id, name)| Row { value: id.as_str().into(), on: *id == now, ..row("line", "device", if id.is_empty() { self.l("Par défaut", "Default") } else { name }) }));
                }
                if tab == "subs" {
                    o.push(row("title", "addsubs", self.l("Pistes externes", "External tracks")));
                    o.extend(all.iter().filter(|t| added.iter().any(|a| a.0 == t.0)).map(line));
                }
            }
            "playback" => {
                let left = self.sleep.get().map_or(0, |t| t.saturating_duration_since(std::time::Instant::now()).as_secs().div_ceil(60));
                let mut all = s(&[("0", self.l("Désactivée", "Off"))]);
                for m in ["15", "30", "60"] { all.push((m.into(), if self.sleep_pick.get().to_string() == m { format!("{left} {}", self.l("min restantes", "min left")) } else { format!("{m} minutes") })) }
                self.choice(&mut o, "sleep", self.l("Minuterie de veille", "Sleep timer"), &self.sleep_pick.get().to_string(), &all);
                o.push(self.slider("speed", self.l("Vitesse", "Speed"), format!("{}x", set.num("speed"))));
            }
            "vset" => {
                let list = |r: &[&str], none: &str| r.iter().map(|x| (x.to_string(), ratio_name(x, none))).collect::<Vec<_>>();
                let d = self.l("Par défaut", "Default");
                o.push(row("head", "", self.l("Image", "Picture")));
                self.choice(&mut o, "zoom", "Zoom", &set.text("zoom"), &s(&[("", self.l("Ajusté à la fenêtre", "Fit the window")), ("0.25", "1:4"), ("0.5", "1:2"), ("1", "1:1 Original"), ("2", "2:1")]));
                self.choice(&mut o, "aspect", self.l("Format d'image", "Aspect ratio"), &set.text("aspect"), &list(&RATIOS, d));
                self.choice(&mut o, "crop", self.l("Rogner", "Crop"), &set.text("crop"), &list(&CROPS, d));
                o.push(row("rule", "", ""));
                o.push(row("head", "", self.l("Couleurs", "Colors")));
                o.push(self.slider("hue", self.l("Teinte", "Hue"), format!("{}°", set.num("hue"))));
                for (id, t) in [("bri", self.l("Luminosité", "Brightness")), ("con", self.l("Contraste", "Contrast")), ("sat", "Saturation")] { o.push(self.slider(id, t, pc(id))) }
                o.push(self.slider("gam", "Gamma", format!("{:.2}", set.num("gam"))));
                o.push(row("button", "picreset", self.l("Remettre l'image d'origine", "Reset the picture")));
            }
            "aset" => {
                o.push(row("head", "", self.l("Son", "Sound")));
                let st = set.get("stereo").unwrap_or(1.0).to_string();
                self.choice(&mut o, "stereo", self.l("Mode stéréo", "Stereo mode"), &st, &s(&[("1", self.l("Stéréo", "Stereo")), ("7", "Mono"), ("3", self.l("Gauche", "Left")), ("4", self.l("Droite", "Right")), ("2", self.l("Stéréo inversée", "Reverse stereo"))]));
                o.push(row("rule", "", ""));
                o.push(row("head", "", self.l("Synchronisation", "Synchronization")));
                o.push(self.slider("adelay", self.l("Décalage du son", "Audio delay"), sec("adelay")));
                o.push(row("rule", "", ""));
                o.push(row("head", "", self.l("Égaliseur", "Equalizer")));
                let mut all = s(&[("", self.l("Aucun", "None"))]);
                if set.text("eq") == "Custom" { all.push(("Custom".into(), self.l("Personnalisé", "Custom").into())) }
                all.extend(self.eq_names.borrow().iter().map(|n| (n.clone(), n.clone())));
                self.choice(&mut o, "eq", self.l("Préréglage", "Preset"), &set.text("eq"), &all);
                for (i, n) in BANDS.iter().enumerate() { let id = format!("eq{i}"); o.push(self.slider(&id, if i == 0 { self.l("Préampli", n) } else { n }, format!("{:+.1} dB", set.num(&id)))) }
            }
            "sset" => {
                o.push(row("head", "", self.l("Synchronisation", "Synchronization")));
                o.push(self.slider("sdelay", self.l("Décalage des sous-titres", "Subtitle delay"), sec("sdelay")));
                o.push(row("rule", "", ""));
                o.push(row("head", "", self.l("Apparence", "Appearance")));
                self.choice(&mut o, "subColor", self.l("Couleur du texte", "Text color"), &set.text("subColor"), &s(&[("", self.l("Blanc", "White")), ("16776960", self.l("Jaune", "Yellow")), ("65280", self.l("Vert", "Green")), ("65535", "Cyan"), ("12105912", self.l("Gris", "Gray"))]));
                o.push(self.slider("subSize", self.l("Taille de police", "Font size"), format!("{} %", set.num("subSize"))));
                o.push(self.slider("subOutline", self.l("Épaisseur du contour", "Outline thickness"), format!("{} px", set.num("subOutline"))));
                o.push(self.slider("subOffset", self.l("Décalage vertical", "Vertical offset"), format!("{} px", set.num("subOffset"))));
                o.push(self.slider("subBg", self.l("Opacité du fond", "Background opacity"), format!("{} %", set.num("subBg"))));
                o.push(Row { on: set.on("subBold"), ..row("toggle", "subBold", self.l("Gras", "Bold")) });
            }
            "queue" => {
                let (l, long) = (self.list.borrow(), self.lengths.lock().unwrap());
                let now = self.file.borrow();
                let total: i64 = l.iter().filter_map(|p| long.get(p)).sum::<i64>() / 60_000;
                let n = l.len();
                let t = format!("{n} {}{}", if n == 1 { self.l("élément", "item") } else { self.l("éléments", "items") }, match total { 0 => String::new(), m if m >= 60 => format!(" - {}h {}m", m / 60, m % 60), m => format!(" - {m}m") });
                o.push(Row { on: set.on("repeat"), at: self.shuffled.borrow().is_some() as i32 as f32, ..row("queuehead", "", &t) });
                o.extend(l.iter().enumerate().map(|(i, p)| Row { value: long.get(p).filter(|d| **d > 0).map_or(String::new(), |d| brief(*d)).into(), on: now.as_ref() == Some(p), at: i as f32, ..row("item", &i.to_string(), &self.label(p)) }));
            }
            "bookmarks" => {
                let m = self.marks();
                let name = self.file.borrow().as_ref().and_then(|p| p.file_stem().map(|s| s.to_string_lossy().into_owned())).unwrap_or_default();
                o.push(row("markhead", "", &format!("{} {}", m.len(), if m.len() == 1 { self.l("signet", "bookmark") } else { self.l("signets", "bookmarks") })));
                if m.is_empty() { o.push(row("note", "", self.l("Appuie sur Ctrl+B pour en ajouter un", "Press Ctrl+B to add one"))) }
                o.extend(m.iter().enumerate().map(|(i, t)| Row { value: clock(*t).into(), ..row("mark", &i.to_string(), &format!("{name} {}", i + 1)) }));
            }
            _ => {
                let c = vlc.chapters();
                if c.is_empty() { o.push(row("note", "", self.l("Cette vidéo n'a pas de chapitres", "This video has no chapters"))) }
                o.extend(c.iter().enumerate().map(|(i, (t, n))| Row { value: clock(*t).into(), at: *t as f32, ..row("chapter", &t.to_string(), &if n.is_empty() { format!("{} {}", self.l("Chapitre", "Chapter"), i + 1) } else { n.clone() }) }));
            }
        }
        o
    }
    /// Met les lignes à jour sur place : un curseur tenu à la souris n'est pas remplacé sous elle.
    pub fn refresh(&self) {
        let ui = self.ui();
        if !ui.get_panel_open() { return }
        let new = self.rows(&ui.get_tab());
        let m = &self.rows;
        if m.row_count() == new.len() && new.iter().zip(m.iter()).all(|(a, b)| a.kind == b.kind && a.id == b.id) {
            for (i, r) in new.into_iter().enumerate() { if m.row_data(i).as_ref() != Some(&r) { m.set_row_data(i, r) } }
        } else { m.set_vec(new) }
    }
    pub fn show_panel(self: &Rc<Self>, group: &str, tab: &str) {
        let ui = self.ui();
        if ui.get_panel_open() && ui.get_group() == group && (group != "tracks" || ui.get_tab() == tab) { ui.set_panel_open(false); return }
        ui.set_group(group.into());
        self.show_tab(tab);
    }
    pub fn show_tab(self: &Rc<Self>, tab: &str) {
        let ui = self.ui();
        ui.set_group(match tab { "video" | "audio" | "subs" => "tracks", "queue" | "bookmarks" | "chapters" => "lists", _ => "settings" }.into());
        ui.set_tab(tab.into());
        ui.set_panel_open(true);
        ui.invoke_to_top();
        self.unfolded.borrow_mut().clear();
        self.refresh();
        if tab == "queue" { self.measure() }
    }
    /// Durées des fichiers de la liste, lues hors du fil de l'interface.
    fn measure(self: &Rc<Self>) {
        let todo: Vec<_> = { let l = self.lengths.lock().unwrap(); self.list.borrow().iter().filter(|p| !l.contains_key(*p) && !crate::net::url(&p.to_string_lossy())).cloned().collect() };
        if todo.is_empty() { return }
        let (vlc, long, busy) = (self.vlc(), self.lengths.clone(), self.busy.clone());
        if busy.swap(true, std::sync::atomic::Ordering::SeqCst) { return }
        std::thread::spawn(move || { for p in todo { let d = vlc.duration(&p.to_string_lossy()); long.lock().unwrap().insert(p, d); } busy.store(false, std::sync::atomic::Ordering::SeqCst) });
    }
    /// Ce que l'utilisateur fait sur une ligne. `at` : place du curseur, ou numéro de ligne visé.
    pub fn act(self: &Rc<Self>, kind: &str, id: &str, value: &str, at: f32) {
        let k = match self.ui().get_tab().as_str() { "video" => Kind::Video, "audio" => Kind::Audio, _ => Kind::Subs };
        match (kind, id) {
            ("slider", _) => self.adjust(id, store::snap(id, at as f64)),
            ("reset", _) => self.adjust(id, store::range(id).3),
            ("choice", _) => { let mut u = self.unfolded.borrow_mut(); *u = if *u == id { String::new() } else { id.into() } }
            ("option", _) => { self.unfolded.borrow_mut().clear(); self.pick_option(id, value) }
            ("toggle", _) => { self.set.set(id, !self.set.on(id)); self.apply(id) }
            ("line", "track") => { self.vlc().pick(k, value.parse().unwrap_or(-1)); }
            ("line", "device") => { self.set.set("device", value); self.vlc().device(value); self.keep() }
            ("title", "addsubs") => self.add_subs(),
            ("button", "picreset") => { self.set.clear(&["hue", "bri", "con", "sat", "gam"]); self.apply("hue") }
            ("button", "prefs") => return self.prefs(match k { Kind::Video => "video", Kind::Audio => "audio", Kind::Subs => "subs" }),
            ("item", _) => { let p = id.parse().ok().and_then(|i: usize| self.list.borrow().get(i).cloned()); if let Some(p) = p { self.load(&p, 0) } }
            ("move", _) => { let mut l = self.list.borrow_mut(); let (a, b) = (id.parse().unwrap_or(0), (at as usize).min(l.len().saturating_sub(1))); if a < l.len() { let p = l.remove(a); l.insert(b, p) } drop(l); self.ends() }
            ("remove", "item") | ("queue", "remove") => {
                let mut l = self.list.borrow_mut();
                let i = if kind == "queue" { l.len().wrapping_sub(1) } else { at as usize };
                if l.get(i).is_some_and(|p| self.file.borrow().as_ref() != Some(p)) { l.remove(i); }
                drop(l); self.ends()
            }
            ("queue", "reverse") => { self.list.borrow_mut().reverse(); self.ends() }
            ("queue", "repeat") => { self.set.set("repeat", !self.set.on("repeat")); self.keep(); self.ends() }
            ("queue", "shuffle") => self.shuffle(),
            ("queue", "add") => { let l = crate::ask(&self.ui(), crate::Ask::Many); if !l.is_empty() { let first = self.file.borrow().is_none().then(|| l[0].clone()); self.list.borrow_mut().extend(l); if let Some(p) = first { self.load(&p, 0) } self.ends(); self.measure() } }
            ("marks", "add") => self.add_mark(),
            ("marks", "remove") => self.drop_mark(usize::MAX),
            ("remove", "mark") => self.drop_mark(at as usize),
            ("mark", _) => { if let Some(t) = id.parse().ok().and_then(|i: usize| self.marks().get(i).copied()) { self.seek(t) } }
            ("chapter", _) => self.seek(id.parse().unwrap_or(0)),
            _ => {}
        }
        self.refresh()
    }
    pub fn pick_option(self: &Rc<Self>, id: &str, v: &str) {
        match id {
            "sleep" => { let m: u64 = v.parse().unwrap_or(0); self.sleep_pick.set(m); self.sleep.set((m > 0).then(|| std::time::Instant::now() + std::time::Duration::from_secs(m * 60))) }
            "stereo" => { self.set.set(id, v.parse().unwrap_or(1.0)); self.apply(id) }
            "eq" => {
                if v != "Custom" {
                    let b = self.eq_names.borrow().iter().position(|n| n == v).map_or(vec![0.0; 11], |i| self.vlc().eq_values(i as u32));
                    for (i, x) in b.iter().enumerate() { self.set.set(&format!("eq{i}"), *x) }
                }
                self.set.set("eq", v); self.apply("eq0")
            }
            _ => { self.set.set(id, v); self.apply(id) }
        }
    }
    pub fn adjust(self: &Rc<Self>, id: &str, v: f64) {
        self.set.set(id, v);
        if id.starts_with("eq") { self.set.set("eq", "Custom") }
        self.apply(id)
    }
    /// Envoie un réglage à VLC.
    pub fn apply(self: &Rc<Self>, id: &str) {
        let (s, v) = (&self.set, self.vlc());
        match id {
            "speed" => v.rate(s.num("speed") as f32),
            "adelay" => v.delay(Kind::Audio, s.num(id)),
            "sdelay" => v.delay(Kind::Subs, s.num(id)),
            "zoom" => v.scale(s.text(id).parse().unwrap_or(0.0)),
            "aspect" => v.aspect(&s.text(id)),
            "crop" => v.crop(&s.text(id)),
            "stereo" => v.channel(s.get(id).unwrap_or(1.0) as i32),
            "hue" | "bri" | "con" | "sat" | "gam" => { let k = ["con", "bri", "hue", "sat", "gam"]; v.picture(k.iter().any(|i| s.num(i) != store::range(i).3).then(|| k.map(|i| s.num(i) as f32))) }
            _ if id.starts_with("eq") => { let b: Vec<f64> = (0..11).map(|i| s.num(&format!("eq{i}"))).collect(); v.equalizer((!s.text("eq").is_empty()).then_some(&b[..])) }
            _ if id.starts_with("sub") => { let a = self.clone(); self.restyle.start(slint::TimerMode::SingleShot, std::time::Duration::from_millis(600), move || a.restart()) }
            _ => {}
        }
        self.keep()
    }
    pub fn bind_panel(self: &Rc<Self>, ui: &Main) {
        ui.set_rows(self.rows.clone().into());
        let a = self.clone(); ui.on_act(move |k, i, v, at| a.act(&k, &i, &v, at));
        let a = self.clone(); ui.on_panel(move |g, t| a.show_panel(&g, &t));
        let a = self.clone(); ui.on_show_tab(move |t| a.show_tab(&t));
        let _ = ui.window();
    }
}
