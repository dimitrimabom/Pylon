//! Adresses réseau : les reconnaître, les nommer, et lire les listes .m3u qu'elles désignent.
use windows::core::{w, HSTRING};
use windows::Win32::Networking::WinInet::*;

pub fn url(p: &str) -> bool { p.split_once("://").is_some_and(|(s, r)| s.len() > 1 && !r.is_empty() && s.chars().all(|c| c.is_ascii_alphanumeric() || "+-.".contains(c))) }
/// Une ligne tapée : une adresse complète, ou « www.site.com/film.mp4 » à laquelle il manque le début.
pub fn typed(t: &str) -> Option<String> {
    let t = t.trim();
    if url(t) { let s = t.split("://").next().unwrap_or("").to_lowercase(); return (s != "file").then(|| t.to_string()) }
    let site = t.split('/').next().unwrap_or("");
    (!t.contains([' ', '\\']) && site.contains('.') && !site.starts_with('.') && !site.ends_with('.') && !t.contains("://")).then(|| format!("https://{t}"))
}
pub fn host(p: &str) -> String { p.split("://").nth(1).unwrap_or(p).split(['/', '?']).next().unwrap_or("").rsplit('@').next().unwrap_or("").trim_start_matches("www.").to_string() }
fn plain(s: &str) -> String {
    let b = s.as_bytes();
    let (mut o, mut i) = (vec![], 0);
    while i < b.len() {
        match (b[i], b.get(i + 1..i + 3).and_then(|h| std::str::from_utf8(h).ok()).and_then(|h| u8::from_str_radix(h, 16).ok())) { (b'%', Some(c)) => { o.push(c); i += 3 } (c, _) => { o.push(c); i += 1 } }
    }
    String::from_utf8_lossy(&o).into_owned()
}
fn path(p: &str) -> &str { p.split(['?', '#']).next().unwrap_or(p) }
pub fn name(p: &str) -> String { let r = path(p).split("://").nth(1).unwrap_or(p).trim_end_matches('/'); match r.rsplit_once('/') { Some((_, n)) => plain(n), None => host(p) } }
/// Extension du fichier visé, sans les paramètres de l'adresse.
pub fn ends(p: &str, l: &[&str]) -> bool { let n = path(p).to_lowercase(); l.iter().any(|e| n.ends_with(&format!(".{e}"))) }

/// Contenu d'une adresse http(s), refusé au-delà de `limit` octets.
fn fetch(p: &str, limit: usize) -> Option<Vec<u8>> {
    let low = p.to_lowercase();
    if !low.starts_with("http://") && !low.starts_with("https://") { return None }
    unsafe {
        let net = InternetOpenW(w!("RLC"), INTERNET_OPEN_TYPE_PRECONFIG.0, None, None, 0);
        if net.is_null() { return None }
        let wait = 10_000u32;
        for o in [INTERNET_OPTION_CONNECT_TIMEOUT, INTERNET_OPTION_RECEIVE_TIMEOUT] { let _ = InternetSetOptionW(Some(net), o, Some(&wait as *const u32 as _), 4); }
        let f = InternetOpenUrlW(net, &HSTRING::from(p), None, INTERNET_FLAG_NO_COOKIES | INTERNET_FLAG_NO_UI | INTERNET_FLAG_RELOAD, None);
        let mut out = vec![];
        // une adresse absente répond quand même : par une page d'erreur
        let (mut code, mut n) = (0u32, 4u32);
        let mut ok = !f.is_null() && HttpQueryInfoW(f, HTTP_QUERY_STATUS_CODE | HTTP_QUERY_FLAG_NUMBER, Some(&mut code as *mut u32 as _), &mut n, None).is_ok() && code == 200;
        let mut b = [0u8; 16384];
        while ok {
            let mut n = 0;
            ok = InternetReadFile(f, b.as_mut_ptr() as _, b.len() as u32, &mut n).is_ok() && out.len() + n as usize <= limit;
            if n == 0 { break }
            out.extend_from_slice(&b[..n as usize]);
        }
        if !f.is_null() { let _ = InternetCloseHandle(f); }
        let _ = InternetCloseHandle(net);
        ok.then_some(out)
    }
}
fn join(from: &str, p: &str) -> String {
    let Some((s, r)) = path(from).split_once("://") else { return p.into() };
    if let Some(p) = p.strip_prefix("//") { return format!("{s}://{p}") }
    let site = r.split('/').next().unwrap_or(r);
    if p.starts_with('/') { return format!("{s}://{site}{p}") }
    format!("{s}://{}/{p}", r.rsplit_once('/').map_or(site, |x| x.0))
}
/// (adresse, titre) de chaque ligne. Seules des adresses sortent : une liste du réseau ne désigne pas un fichier du PC.
fn parse(text: &str, from: &str) -> Vec<(String, String)> {
    let (mut out, mut title) = (vec![], String::new());
    for l in text.lines().map(|l| l.trim().trim_start_matches('\u{feff}')) {
        if l.to_uppercase().starts_with("#EXTINF") { title = l.split_once(',').map_or("", |x| x.1).trim().into() }
        else if !l.is_empty() && !l.starts_with('#') { let p = if l.contains("://") { l.to_string() } else { join(from, l) }; if typed(&p).is_some() { out.push((p, std::mem::take(&mut title))) } title.clear() }
    }
    out
}
/// Une liste .m3u donne ses éléments ; tout le reste, direct compris, est rendu tel quel.
pub fn expand(p: &str) -> Vec<(String, String)> {
    let one = || vec![(p.to_string(), String::new())];
    if !ends(p, &["m3u", "m3u8"]) { return one() }
    let Some(b) = fetch(p, 8_000_000) else { return one() };
    let t = String::from_utf8_lossy(&b);
    if t.contains("#EXT-X-") || t.trim_start_matches('\u{feff}').trim_start().starts_with('<') { return one() }        // direct découpé en morceaux, que VLC sait lire, ou page web
    let l = parse(&t, p);
    if l.is_empty() { one() } else { l }
}
// --- mises à jour ---
const RELEASES: &str = "https://api.github.com/repos/dimitrimabom/RLC/releases?per_page=20";
/// Ce que GitHub a répondu : la réponse arrive d'un autre fil, le résultat reste ici (version, page).
#[derive(Default)]
pub struct News { mail: std::sync::Arc<std::sync::Mutex<Option<Result<Option<(String, String)>, ()>>>>, pub found: std::cell::RefCell<Option<(String, String)>>, asked: std::cell::Cell<bool>, busy: std::cell::Cell<bool> }
fn parts(v: &str) -> Vec<u32> { v.trim_start_matches(['v', 'V']).split('-').next().unwrap_or("").split('.').map(|n| n.parse().unwrap_or(0)).collect() }
/// Version plus récente que `now`. Seules comptent les publications qui portent un fichier RLC : les anciennes, de Pylon, sont au même endroit.
fn newer(json: &[u8], now: &str) -> Option<Option<(String, String)>> {
    let l: serde_json::Value = serde_json::from_slice(json).ok()?;
    Some(l.as_array()?.iter().filter(|r| r["draft"] != true && r["assets"].as_array().is_some_and(|a| a.iter().any(|f| f["name"].as_str().is_some_and(|n| n.to_lowercase().starts_with("rlc")))))
        .filter_map(|r| { let u = r["html_url"].as_str().filter(|u| u.starts_with("https://github.com/"))?; Some((parts(r["tag_name"].as_str()?), u.to_string())) })
        .max().filter(|r| r.0 > parts(now)).map(|(v, u)| (v.iter().map(u32::to_string).collect::<Vec<_>>().join("."), u)))
}
/// Ouvre une page dans le navigateur.
pub fn browse(u: &str) { unsafe { windows::Win32::UI::Shell::ShellExecuteW(None, w!("open"), &HSTRING::from(u), None, None, windows::Win32::UI::WindowsAndMessaging::SW_SHOWNORMAL); } }
impl crate::App {
    /// Demande à GitHub ; `loud` : quelqu'un attend la réponse.
    pub fn look(&self, loud: bool) {
        if loud { self.news.asked.set(true); self.toast(self.l("Recherche…", "Checking…")) }
        if self.news.busy.replace(true) { return }
        let mail = self.news.mail.clone();
        std::thread::spawn(move || { let r = fetch(RELEASES, 2_000_000).and_then(|b| newer(&b, env!("CARGO_PKG_VERSION"))).ok_or(()); *mail.lock().unwrap() = Some(r) });
    }
    pub fn news_tick(&self, beat: u32) {
        if beat == 50 && self.set.on("updates") && !self.test { self.look(false) }
        let Some(r) = self.news.mail.lock().unwrap().take() else { return };
        self.news.busy.set(false);
        let loud = self.news.asked.replace(false);
        match r {
            Ok(Some((v, u))) => { self.toast(&format!("RLC {v} {}", self.l("est disponible sur GitHub", "is available on GitHub"))); *self.news.found.borrow_mut() = Some((v, u)); self.show_prefs() }
            Ok(None) if loud => self.toast(self.l("RLC est à jour", "RLC is up to date")),
            Err(()) if loud => self.toast(self.l("GitHub ne répond pas", "GitHub is not answering")),
            _ => {}
        }
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    /// Vraie liste servie par une adresse : `RLC_M3U`.
    #[test]
    fn reads_a_list() {
        let Ok(p) = std::env::var("RLC_M3U") else { return };
        let l = expand(&p);
        println!("{l:?}");
        assert!(l.len() > 1 && !l[0].1.is_empty());
        assert_eq!(expand(&p.replace(".m3u", "-absent.m3u")).len(), 1);
    }
    #[test]
    fn addresses() {
        assert!(url("rtsp://a/b") && !url(r"C:\a\b.mp4") && !url("C://a"));
        assert_eq!(typed(" www.a.com/f.mp4 ").as_deref(), Some("https://www.a.com/f.mp4"));
        assert!(typed("bonjour").is_none() && typed("file:///C:/a.mp4").is_none());
        assert_eq!((name("https://www.a.com/x/Mon%20film.mp4?k=1").as_str(), name("http://radio.fr:8000/").as_str(), host("https://www.a.com/x").as_str()), ("Mon film.mp4", "radio.fr:8000", "a.com"));
        assert_eq!(parse("#EXTM3U\n#EXTINF:-1,Une\nun.mp3\n/deux.mp3\nfile:///C:/x.mp3\n", "http://s.fr/l/a.m3u"), [("http://s.fr/l/un.mp3".into(), "Une".into()), ("http://s.fr/deux.mp3".into(), String::new())]);
    }
    #[test]
    fn releases() {
        let j = br#"[{"tag_name":"v0.9.0","html_url":"https://github.com/a/b","assets":[{"name":"Pylon-Setup.exe"}]},{"tag_name":"v0.2.0-alpha","html_url":"https://github.com/a/c","assets":[{"name":"RLC-Setup-0.2.0.exe"}]}]"#;
        assert_eq!(newer(j, "0.1.0"), Some(Some(("0.2.0".into(), "https://github.com/a/c".into()))));
        assert_eq!(newer(j, "0.2.0"), Some(None));
        assert_eq!(newer(b"{}", "0.2.0"), None);
    }
}
