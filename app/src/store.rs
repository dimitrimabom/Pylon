//! Réglages et signets, gardés dans `%APPDATA%\RLC\state.json`.
use serde_json::{json, Map, Value};
use std::cell::RefCell;
use std::path::PathBuf;

/// Réglages qui ne valent que pour la séance : jamais écrits sur le disque.
const BRIEF: [&str; 6] = ["speed", "adelay", "sdelay", "aspect", "crop", "zoom"];
/// id, minimum, maximum, pas, valeur de départ.
const RANGES: [(&str, f64, f64, f64, f64); 19] = [
    ("defSpeed", 0.25, 2.0, 0.05, 1.0), ("hideAfter", 0.5, 10.0, 0.5, 2.5), ("volumeStep", 1.0, 20.0, 1.0, 5.0),
    ("skip1", 1.0, 30.0, 1.0, 3.0), ("skip2", 5.0, 60.0, 5.0, 10.0), ("skip3", 10.0, 300.0, 10.0, 60.0), ("skip4", 60.0, 900.0, 30.0, 300.0),
    ("speed", 0.25, 2.0, 0.05, 1.0), ("adelay", -10.0, 10.0, 0.1, 0.0), ("sdelay", -10.0, 10.0, 0.1, 0.0),
    ("hue", -180.0, 180.0, 1.0, 0.0), ("bri", 0.0, 2.0, 0.01, 1.0), ("con", 0.0, 2.0, 0.01, 1.0), ("sat", 0.0, 3.0, 0.01, 1.0), ("gam", 0.1, 10.0, 0.05, 1.0),
    ("subOutline", 0.0, 6.0, 1.0, 4.0), ("subSize", 60.0, 200.0, 5.0, 100.0), ("subOffset", 0.0, 200.0, 5.0, 0.0), ("subBg", 0.0, 100.0, 5.0, 0.0),
];
pub fn range(id: &str) -> (f64, f64, f64, f64) {
    if id.starts_with("eq") { return (-20.0, 20.0, 0.5, 0.0) }
    RANGES.iter().find(|r| r.0 == id).map_or((0.0, 1.0, 0.01, 0.0), |r| (r.1, r.2, r.3, r.4))
}
/// Valeur d'un curseur placé à `at` (0 à 1), posée sur son pas.
pub fn snap(id: &str, at: f64) -> f64 { let (a, b, s, _) = range(id); let v = (at.clamp(0.0, 1.0) * (b - a) / s).round() * s + a; (v * 1000.0).round() / 1000.0 }
pub fn place(id: &str, v: f64) -> f32 { let (a, b, ..) = range(id); (((v - a) / (b - a)).clamp(0.0, 1.0)) as f32 }

/// Réglages allumés d'origine.
const ON: [&str; 8] = ["updates", "history", "remember", "rememberWindow", "keepAwake", "titleFile", "autoplay", "subsOn"];
pub fn dir() -> PathBuf { std::env::var_os("RLC_DATA").map(PathBuf::from).unwrap_or_else(|| PathBuf::from(std::env::var_os("APPDATA").unwrap_or_default()).join("RLC")) }
pub struct Store(RefCell<Map<String, Value>>);
impl Store {
    pub fn load() -> Store { Store(RefCell::new(std::fs::read(dir().join("state.json")).ok().and_then(|b| serde_json::from_slice(&b).ok()).unwrap_or_default())) }
    pub fn save(&self) {
        let m: Map<_, _> = self.0.borrow().iter().filter(|(k, _)| !BRIEF.contains(&k.as_str())).map(|(k, v)| (k.clone(), v.clone())).collect();
        let _ = std::fs::create_dir_all(dir());
        let tmp = dir().join("state.tmp");      // écrit à côté puis mis en place : jamais de fichier à moitié écrit
        if std::fs::write(&tmp, serde_json::to_vec_pretty(&m).unwrap_or_default()).is_ok() { let _ = std::fs::rename(tmp, dir().join("state.json")); }
    }
    pub fn num(&self, id: &str) -> f64 { self.0.borrow().get(id).and_then(Value::as_f64).unwrap_or(range(id).3) }
    pub fn text(&self, id: &str) -> String { self.0.borrow().get(id).and_then(Value::as_str).unwrap_or_default().to_string() }
    pub fn on(&self, id: &str) -> bool { self.0.borrow().get(id).and_then(Value::as_bool).unwrap_or(ON.contains(&id)) }
    pub fn get(&self, id: &str) -> Option<f64> { self.0.borrow().get(id).and_then(Value::as_f64) }
    pub fn set(&self, id: &str, v: impl Into<Value>) { self.0.borrow_mut().insert(id.into(), v.into()); }
    pub fn clear(&self, ids: &[&str]) { for i in ids { self.0.borrow_mut().remove(*i); } }
    /// Signets d'un fichier, en millisecondes.
    pub fn marks(&self, file: &str) -> Vec<i64> { self.0.borrow().get("marks").and_then(|m| m.get(file)).and_then(Value::as_array).map(|a| a.iter().filter_map(Value::as_i64).collect()).unwrap_or_default() }
    pub fn set_marks(&self, file: &str, mut l: Vec<i64>) {
        l.sort(); l.dedup();
        let mut m = self.0.borrow_mut();
        let all = m.entry("marks").or_insert(json!({}));
        if let Some(o) = all.as_object_mut() { if l.is_empty() { o.remove(file); } else { o.insert(file.into(), json!(l)); } }
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn sliders_and_marks() {
        assert_eq!(snap("speed", place("speed", 1.25) as f64), 1.25);
        assert_eq!(snap("adelay", 0.5), 0.0);
        let s = Store(Default::default());
        s.set_marks("a", vec![5, 1, 5]);
        assert_eq!(s.marks("a"), [1, 5]);
        assert_eq!(s.num("subSize"), 100.0);
    }
}
