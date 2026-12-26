//! Reprise des données de Pylon. Sa base n'est ouverte qu'en lecture : rien n'y est modifié.
use crate::library::{base, parent, thumb_of, thumbs, Library, List};
use crate::store::{self, Store};
use std::collections::HashMap;
use std::ffi::{c_char, c_int, c_void, CStr, CString};
use std::path::{Path, PathBuf};

// SQLite fourni par Windows
type P = *mut c_void;
#[link(name = "winsqlite3", kind = "raw-dylib")]
extern "system" {
    fn sqlite3_open_v2(f: *const c_char, db: *mut P, flags: c_int, vfs: *const c_char) -> c_int;
    fn sqlite3_prepare_v2(db: P, sql: *const c_char, n: c_int, st: *mut P, tail: *mut *const c_char) -> c_int;
    fn sqlite3_step(st: P) -> c_int;
    fn sqlite3_column_count(st: P) -> c_int;
    fn sqlite3_column_name(st: P, i: c_int) -> *const c_char;
    fn sqlite3_column_text(st: P, i: c_int) -> *const c_char;
    fn sqlite3_finalize(st: P) -> c_int;
    fn sqlite3_close(db: P) -> c_int;
}
type Row = HashMap<String, String>;
struct Db(P);
impl Drop for Db { fn drop(&mut self) { unsafe { sqlite3_close(self.0); } } }
impl Db {
    fn open(p: &Path) -> Option<Db> {
        let f = CString::new(p.to_string_lossy().as_bytes()).ok()?;
        let mut db = std::ptr::null_mut();
        let ok = p.is_file() && unsafe { sqlite3_open_v2(f.as_ptr(), &mut db, 1, std::ptr::null()) } == 0;
        ok.then_some(Db(db))
    }
    /// Toutes les lignes d'une table ; rien si elle n'existe pas (les vieilles bases en ont moins).
    fn rows(&self, table: &str) -> Vec<Row> {
        let (sql, mut st, mut out) = (CString::new(format!("SELECT * FROM {table} ORDER BY rowid")).unwrap(), std::ptr::null_mut(), vec![]);
        unsafe {
            if sqlite3_prepare_v2(self.0, sql.as_ptr(), -1, &mut st, std::ptr::null_mut()) != 0 { return out }
            let text = |p: *const c_char| if p.is_null() { String::new() } else { CStr::from_ptr(p).to_string_lossy().into_owned() };
            while sqlite3_step(st) == 100 { out.push((0..sqlite3_column_count(st)).map(|i| (text(sqlite3_column_name(st, i)), text(sqlite3_column_text(st, i)))).collect()) }
            sqlite3_finalize(st);
        }
        out
    }
}
pub fn dir() -> PathBuf { std::env::var_os("PYLON_DATA").map(PathBuf::from).unwrap_or_else(|| PathBuf::from(std::env::var_os("APPDATA").unwrap_or_default()).join("Pylon")) }
pub fn there() -> bool { dir().join("library.db").is_file() || dir().join("settings.json").is_file() }

/// Reprend dossiers, progression, playlists, épingles, signets et réglages. Renvoie (dossiers, fichiers, playlists, signets).
pub fn import(lib: &Library, set: &Store) -> (usize, usize, usize, usize) {
    let mut n = (0, 0, 0, 0);
    if let Some(db) = Db::open(&dir().join("library.db")) {
        let s = |r: &Row, k: &str| r.get(k).cloned().unwrap_or_default();
        let f = |r: &Row, k: &str| r.get(k).and_then(|v| v.parse::<f64>().ok()).unwrap_or(0.0);
        let _ = std::fs::create_dir_all(thumbs());
        lib.edit(|d| {
            for r in db.rows("folders") { n.0 += d.folders.insert(s(&r, "path")) as usize }
            for r in db.rows("files") { d.files.insert(s(&r, "path")); }
            for r in db.rows("media") {
                let p = s(&r, "path");
                if p.is_empty() || p.contains("://") { continue }
                n.1 += 1;
                let m = d.media.entry(p.clone()).or_default();
                (m.name, m.dir, m.audio) = (base(&p), parent(&p), s(&r, "kind") == "audio");
                m.out = !d.files.contains(&p) && !d.folders.iter().any(|x| crate::library::inside(&p, x));
                if m.last == 0 { (m.pos, m.last, m.seen) = ((f(&r, "position") * 1000.0) as i64, f(&r, "last_played") as i64, f(&r, "seen") > 0.0) }
                if m.dur == 0 { m.dur = (f(&r, "duration") * 1000.0) as i64 }
                if m.added == 0 { m.added = f(&r, "added").max(f(&r, "mtime")) as i64 }
                if m.thumb.is_empty() && !m.audio && std::fs::copy(s(&r, "thumb"), thumb_of(&p)).is_ok() {
                    m.thumb = thumb_of(&p).to_string_lossy().into_owned();
                    m.read = m.dur > 0;
                    (m.size, m.mtime) = (f(&r, "size") as u64, f(&r, "mtime") as i64);
                }
            }
            let items = db.rows("playlist_items");
            let mut ids = HashMap::new();
            for r in db.rows("playlists") {
                let (old, name) = (s(&r, "id"), s(&r, "name"));
                if let Some(l) = d.lists.iter().find(|l| l.name == name) { ids.insert(old, l.id); continue }
                let id = d.lists.iter().map(|l| l.id).max().unwrap_or(0) + 1;
                let mut l: Vec<_> = items.iter().filter(|i| s(i, "pl_id") == old).map(|i| (f(i, "pos") as i64, s(i, "path"))).filter(|i| !i.1.contains("://")).collect();
                l.sort();
                d.lists.push(List { id, name, items: l.into_iter().map(|x| x.1).collect() });
                ids.insert(old, id);
                n.2 += 1;
            }
            for r in db.rows("pins") {
                let mut p = s(&r, "path");
                if let Some(old) = p.strip_prefix("pl:") { match ids.get(old) { Some(id) => p = format!("pl:{id}"), None => continue } } else if !["dir:", "sdir:", "file:"].iter().any(|k| p.starts_with(k)) { p = format!("dir:{p}") }
                if !d.pins.contains(&p) { d.pins.push(p) }
            }
        });
        for r in db.rows("bookmarks") {
            let (v, t) = (s(&r, "video"), (f(&r, "secs") * 1000.0) as i64);
            let mut l = set.marks(&v);
            if !l.contains(&t) { l.push(t); set.set_marks(&v, l); n.3 += 1 }
        }
    }
    let Some(j) = std::fs::read(dir().join("settings.json")).ok().and_then(|b| serde_json::from_slice::<serde_json::Value>(&b).ok()) else { return n };
    let num = |k: &str| j.get(k).and_then(|v| v.as_f64());
    let text = |k: &str| j.get(k).and_then(|v| v.as_str()).map(str::to_string);
    for k in ["accent", "language", "resumeMode", "libSort"] { if let Some(v) = text(k) { set.set(k, v) } }
    for k in ["history", "remember", "rememberWindow", "onTop", "startFull", "keepAwake", "wheelReverse", "titleFile", "subBold", "autoplay"] { if let Some(v) = j.get(k).and_then(|v| v.as_bool()) { set.set(k, v) } }
    for (k, usual) in [("wheelAction", "volume"), ("hwheelAction", "seek")] { if let Some(v) = text(k) { set.set(k, if v == usual { String::new() } else { v }) } }
    for (k, to) in [("speed", "defSpeed"), ("hideAfter", "hideAfter"), ("volumeStep", "volumeStep"), ("subOutline", "subOutline"), ("subOffset", "subOffset"), ("subBg", "subBg"), ("stereo", "stereo"), ("lastVolume", "volume")] { if let Some(v) = num(k) { let (a, b, ..) = store::range(to); set.set(to, if to == "stereo" || to == "volume" { v } else { v.clamp(a, b) }) } }
    if let Some(m) = j.get("hotkeys").and_then(|v| v.as_object()) { for (id, k) in m { if let Some(k) = k.as_str().filter(|_| crate::keys::ACTIONS.iter().any(|a| a.id == id && id != "#")) { set.set(&format!("key:{id}"), if k.is_empty() { "none" } else { k }) } } }
    if let Some(v) = num("subSize").filter(|v| *v > 0.0) { set.set("subSize", (1600.0 / v / 5.0).round().clamp(12.0, 40.0) * 5.0) }
    if let Some(v) = text("subColor").and_then(|c| u32::from_str_radix(c.trim_start_matches('#'), 16).ok()) { set.set("subColor", if v == 0xffffff { String::new() } else { v.to_string() }) }
    if let (Some(name), Some(b)) = (text("eqPreset").filter(|n| n != "None"), j.get("eqBands").and_then(|v| v.as_array()).filter(|b| b.len() == 11)) {
        set.set("eq", name);
        for (i, v) in b.iter().enumerate() { set.set(&format!("eq{i}"), v.as_f64().unwrap_or(0.0)) }
    }
    n
}
