//! Raccourcis clavier : la touche de chaque action, modifiable dans les réglages (`key:<action>`), et ce que l'action fait.
use crate::{clock, panel, vlc::Kind, App};
use slint::platform::Key;
use std::rc::Rc;

#[derive(PartialEq, Clone, Copy)]
pub enum On { Any, Player, Library }
use On::*;
pub struct Action { pub id: &'static str, pub fr: &'static str, pub en: &'static str, key: &'static str, also: &'static [&'static str], on: On }
const fn a(id: &'static str, fr: &'static str, en: &'static str, key: &'static str, on: On) -> Action { Action { id, fr, en, key, also: &[], on } }
const fn b(id: &'static str, fr: &'static str, en: &'static str, key: &'static str, also: &'static [&'static str], on: On) -> Action { Action { id, fr, en, key, also, on } }
/// Les noms sont ceux de Pylon : ses raccourcis se reprennent tels quels. « # » ouvre un groupe.
pub const ACTIONS: [Action; 50] = [
    a("#", "Raccourcis : lecture", "Shortcuts: playback", "", Any),
    a("play", "Lecture ou pause", "Play or pause", "Space", Any), a("stop", "Arrêter", "Stop", "S", Player), b("next", "Fichier suivant", "Next file", "N", &[">"], Player), b("prev", "Fichier précédent", "Previous file", "P", &["<"], Player),
    a("seek:-5", "Reculer de 5 s", "Back 5 s", "Left", Player), a("seek:5", "Avancer de 5 s", "Forward 5 s", "Right", Player),
    a("seek:-3", "Reculer, saut court", "Back, short jump", "Shift+Left", Player), a("seek:3", "Avancer, saut court", "Forward, short jump", "Shift+Right", Player),
    a("seek:-10", "Reculer, saut moyen", "Back, medium jump", "Alt+Left", Player), a("seek:10", "Avancer, saut moyen", "Forward, medium jump", "Alt+Right", Player),
    a("seek:-60", "Reculer, saut long", "Back, long jump", "Ctrl+Left", Player), a("seek:60", "Avancer, saut long", "Forward, long jump", "Ctrl+Right", Player),
    a("seek:-300", "Reculer, saut très long", "Back, very long jump", "Ctrl+Alt+Left", Player), a("seek:300", "Avancer, saut très long", "Forward, very long jump", "Ctrl+Alt+Right", Player),
    b("frame", "Image suivante", "Next frame", "E", &["."], Player), a("frameBack", "Image précédente", "Previous frame", ",", Player),
    a("slower", "Moins vite", "Slower", "-", Player), a("normal", "Vitesse normale", "Normal speed", "=", Player), a("faster", "Plus vite", "Faster", "+", Player),
    a("bookmark", "Ajouter un signet", "Add a bookmark", "Ctrl+B", Player), a("favorite", "Ajouter aux favoris ou retirer", "Add to or remove from favorites", "", Player), a("time", "Afficher le temps", "Show the time", "T", Player),
    a("#", "Raccourcis : son, sous-titres, image", "Shortcuts: sound, subtitles, picture", "", Any),
    a("volUp", "Monter le son", "Volume up", "Up", Player), a("volDown", "Baisser le son", "Volume down", "Down", Player), a("mute", "Couper le son", "Mute", "M", Any), a("audio", "Piste audio suivante", "Next audio track", "B", Player),
    a("audioEarlier", "Son plus tôt", "Audio earlier", "J", Player), a("audioLater", "Son plus tard", "Audio later", "K", Player), a("subs", "Sous-titres suivants", "Next subtitles", "V", Player), a("subsEarlier", "Sous-titres plus tôt", "Subtitles earlier", "G", Player), a("subsLater", "Sous-titres plus tard", "Subtitles later", "H", Player),
    a("aspect", "Format de l'image", "Aspect ratio", "A", Player), a("crop", "Rognage", "Crop", "C", Player),
    a("#", "Raccourcis : fenêtre et fichiers", "Shortcuts: window and files", "", Any),
    b("fullscreen", "Plein écran", "Full screen", "F", &["F11"], Player), a("controls", "Garder les barres en plein écran", "Keep the bars in full screen", "I", Player), a("mini", "Petite fenêtre", "Small window", "W", Player), a("queue", "File d'attente", "Queue", "Q", Player),
    a("left", "Bibliothèque à côté de la vidéo", "Library beside the video", "L", Player), a("library", "Bibliothèque", "Library", "Ctrl+L", Any),
    a("open", "Ouvrir un fichier", "Open a file", "Ctrl+O", Any), a("folder", "Ouvrir un dossier", "Open a folder", "Ctrl+F", Player), a("stream", "Ouvrir un flux réseau", "Open a network stream", "Ctrl+N", Any), a("paste", "Ouvrir l'adresse ou le fichier copié", "Open the copied link or file", "Ctrl+V", Player),
    a("convert", "Convertir", "Convert", "Ctrl+R", Any), a("find", "Chercher dans la bibliothèque", "Search the library", "Ctrl+F", Library), a("settings", "Réglages", "Settings", "Ctrl+P", Any), a("quit", "Quitter", "Quit", "Ctrl+Q", Any),
];
/// Navigation de la bibliothèque : fixe.
const TURN: [(&str, bool); 3] = [("Backspace", true), ("Alt+Left", true), ("Alt+Right", false)];
const NAMES: [(Key, &str, &str); 27] = [(Key::LeftArrow, "Left", "←"), (Key::RightArrow, "Right", "→"), (Key::UpArrow, "Up", "↑"), (Key::DownArrow, "Down", "↓"), (Key::Space, "Space", "Espace"), (Key::Backspace, "Backspace", "Retour arrière"), (Key::Return, "Return", "Entrée"),
    (Key::Delete, "Del", "Suppr"), (Key::Insert, "Ins", "Inser"), (Key::Home, "Home", "Début"), (Key::End, "End", "Fin"), (Key::PageUp, "PgUp", "Page préc."), (Key::PageDown, "PgDown", "Page suiv."), (Key::Tab, "Tab", "Tab"), (Key::Pause, "Pause", "Pause"),
    (Key::F1, "F1", "F1"), (Key::F2, "F2", "F2"), (Key::F3, "F3", "F3"), (Key::F4, "F4", "F4"), (Key::F5, "F5", "F5"), (Key::F6, "F6", "F6"), (Key::F7, "F7", "F7"), (Key::F8, "F8", "F8"), (Key::F9, "F9", "F9"), (Key::F10, "F10", "F10"), (Key::F11, "F11", "F11"), (Key::F12, "F12", "F12")];

/// « Ctrl+Shift+M » ; rien pour une touche qui n'agit pas seule (Maj, Ctrl…).
pub fn combo(t: &str, mut ctrl: bool, mut shift: bool, mut alt: bool) -> Option<String> {
    let key = match NAMES.iter().find(|n| t == slint::SharedString::from(n.0).as_str()) {
        Some(n) => n.1.to_string(),
        None => {
            let mut l = t.chars();
            let c = l.next().filter(|c| !c.is_control() && !('\u{e000}'..='\u{f8ff}').contains(c))?;
            if l.next().is_some() { return None }
            // « + », « > »… demandent déjà Maj ou AltGr sur certains claviers
            if !c.is_alphabetic() { shift = false; if ctrl && alt { (ctrl, alt) = (false, false) } }
            c.to_uppercase().collect()
        }
    };
    Some(format!("{}{}{}{key}", if ctrl { "Ctrl+" } else { "" }, if alt { "Alt+" } else { "" }, if shift { "Shift+" } else { "" }))
}
/// Écrit pour être lu : « Ctrl + Maj + ← ».
pub fn shown(k: &str, fr: bool) -> String {
    let (mut k, mut out) = (k, String::new());
    for (p, f) in [("Ctrl+", "Ctrl"), ("Alt+", "Alt"), ("Shift+", "Maj")] { if let Some(r) = k.strip_prefix(p) { out += if fr { f } else { p.trim_end_matches('+') }; out += " + "; k = r } }
    out + NAMES.iter().find(|n| n.1 == k).map_or(k, |n| if fr || n.2.chars().count() == 1 { n.2 } else { n.1 })
}
/// L'action d'une touche : d'abord les touches choisies, puis les secondes touches.
fn find(k: &str, on: On, of: impl Fn(&Action) -> String) -> Option<&'static str> {
    let l = || ACTIONS.iter().filter(move |x| x.id != "#" && (x.on == Any || x.on == on));
    l().find(|x| of(x) == k).or_else(|| l().find(|x| x.also.contains(&k))).map(|x| x.id)
}

impl App {
    fn key_of(&self, x: &Action) -> String { let v = self.set.text(&format!("key:{}", x.id)); if v.is_empty() { x.key.into() } else if v == "none" { String::new() } else { v } }
    /// Touche d'une action, écrite pour les menus et les réglages.
    pub fn key_text(&self, id: &str) -> String { ACTIONS.iter().find(|x| x.id == id).map_or(String::new(), |x| shown(&self.key_of(x), self.fr.get())) }
    /// Réglages : la prochaine touche appuyée sera celle de l'action choisie.
    pub fn catch(self: &Rc<Self>, t: &str, ctrl: bool, shift: bool, alt: bool) {
        if t == slint::SharedString::from(Key::Escape).as_str() { self.catching.borrow_mut().clear(); return self.show_prefs() }
        let Some(k) = combo(t, ctrl, shift, alt) else { return };
        let id = self.catching.replace(String::new());
        let Some(me) = ACTIONS.iter().find(|x| x.id == id) else { return };
        // une touche ne sert qu'à une action au même endroit
        for x in ACTIONS.iter().filter(|x| x.id != "#" && x.id != id && (x.on == me.on || x.on == Any || me.on == Any)) {
            if self.key_of(x) == k { self.set.set(&format!("key:{}", x.id), "none"); self.toast(&format!("{} « {} »", self.l("Touche retirée à", "Key taken from"), self.l(x.fr, x.en))) }
        }
        self.set.set(&format!("key:{id}"), k);
        self.keep();
        self.show_prefs()
    }
    pub fn keys_reset(self: &Rc<Self>) { let l: Vec<String> = ACTIONS.iter().map(|x| format!("key:{}", x.id)).collect(); self.set.clear(&l.iter().map(String::as_str).collect::<Vec<_>>()); self.keep() }
    pub fn press(self: &Rc<Self>, t: &str, ctrl: bool, shift: bool, alt: bool) -> bool {
        let Some(k) = combo(t, ctrl, shift, alt) else { return false };
        let ui = self.ui();
        let (lib, near) = (ui.get_lib_open(), ui.get_near());
        let of = |x: &Action| self.key_of(x);
        let look = |k: &str| find(k, if lib { Library } else { Player }, of);
        if let Some(id) = look(&k).or_else(|| if shift { look(&k.replace("Shift+", "")) } else { None }) { self.run(id); return true }
        if lib || near { if let Some((_, back)) = TURN.iter().find(|x| x.0 == k) { self.turn_page(*back); return true } }
        false
    }
    fn run(self: &Rc<Self>, id: &str) {
        let ui = self.ui();
        let some = self.file.borrow().is_some();
        if let Some(s) = id.strip_prefix("seek:") {
            let n: i64 = s.parse().unwrap_or(0);
            let long = match n.abs() { 3 => self.set.num("skip1") as i64, 10 => self.set.num("skip2") as i64, 60 => self.set.num("skip3") as i64, 300 => self.set.num("skip4") as i64, _ => 5 };
            return self.skip(n.signum() * long)
        }
        match id {
            "play" => if some || !ui.get_lib_open() { self.play() }, "stop" => self.halt(), "next" => self.go(1), "prev" => self.go(-1), "frame" => self.frame(true), "frameBack" => self.frame(false),
            "slower" => self.speed(-1), "normal" => self.speed(0), "faster" => self.speed(1), "bookmark" => self.add_mark(), "favorite" => self.favorite(None),
            "time" => { let v = self.vlc(); self.say(&format!("{} / {}", clock(v.time()), clock(v.length()))) }
            "volUp" => self.step(1), "volDown" => self.step(-1), "mute" => self.mute(), "audio" => self.cycle(Kind::Audio), "subs" => self.cycle(Kind::Subs),
            "audioEarlier" => self.nudge("adelay", -0.05), "audioLater" => self.nudge("adelay", 0.05), "subsEarlier" => self.nudge("sdelay", -0.05), "subsLater" => self.nudge("sdelay", 0.05),
            "aspect" => self.turn("aspect", &panel::RATIOS), "crop" => self.turn("crop", &panel::CROPS), "fullscreen" => self.fullscreen(),
            "controls" => { if ui.get_full() { self.pinned.set(!self.pinned.get()) } self.wake() }
            "mini" => self.mini(), "queue" => self.show_panel("lists", "queue"), "left" => self.beside(),
            "library" => if ui.get_lib_open() { if some { self.library(false) } } else { self.library_here() },
            "open" => self.pick(), "folder" => self.pick_folder(), "stream" => self.net_box(), "paste" => self.paste(), "find" => ui.invoke_lib_find(),
            "convert" => { let f = self.file.borrow().clone(); self.convert_box(f) }
            "settings" => self.prefs("general"), "quit" => self.quit(),
            _ => {}
        }
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn combos() {
        assert_eq!(combo("m", true, true, false).unwrap(), "Ctrl+Shift+M");
        assert_eq!(combo("+", false, true, false).unwrap(), "+");
        assert_eq!(combo(&slint::SharedString::from(Key::Shift), false, true, false), None);
        assert_eq!(shown("Ctrl+Alt+Left", true), "Ctrl + Alt + ←");
        assert_eq!(shown("+", true), "+");
        let of = |x: &Action| x.key.to_string();
        assert_eq!((find("Ctrl+F", Player, of), find("Ctrl+F", Library, of), find("F11", Player, of), find("F", Library, of)), (Some("folder"), Some("find"), Some("fullscreen"), None));
        // aucune touche d'origine en double
        for (i, x) in ACTIONS.iter().enumerate() { for y in &ACTIONS[i + 1..] { assert!(x.key.is_empty() || x.key != y.key || (x.on != y.on && x.on != Any && y.on != Any), "{} {}", x.id, y.id) } }
    }
}
