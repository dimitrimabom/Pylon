//! Liaison directe avec libVLC 3 (chargée au lancement).
use std::ffi::{c_char, c_int, c_void, CStr, CString};
use windows::core::{HSTRING, PCSTR};
use windows::Win32::Foundation::HMODULE;
use windows::Win32::System::LibraryLoader::*;

pub type P = *mut c_void;
macro_rules! vlc { ($($n:ident = $s:literal ($($t:ty),*) $(-> $r:ty)?;)*) => {
    struct Api { $($n: unsafe extern "C" fn($($t),*) $(-> $r)?,)* }
    impl Api { unsafe fn load(m: HMODULE) -> Option<Self> { Some(Api { $($n: std::mem::transmute::<unsafe extern "system" fn() -> isize, unsafe extern "C" fn($($t),*) $(-> $r)?>(GetProcAddress(m, PCSTR(concat!($s, "\0").as_ptr()))?),)* }) } }
}}
vlc! {
    new = "libvlc_new" (c_int, *const *const c_char) -> P;
    media = "libvlc_media_new_path" (P, *const c_char) -> P;
    location = "libvlc_media_new_location" (P, *const c_char) -> P;
    subitems = "libvlc_media_subitems" (P) -> P;
    item_count = "libvlc_media_list_count" (P) -> c_int;
    item = "libvlc_media_list_item_at_index" (P, c_int) -> P;
    drop_items = "libvlc_media_list_release" (P);
    progress = "libvlc_media_player_get_position" (P) -> f32;
    option = "libvlc_media_add_option" (P, *const c_char);
    drop_media = "libvlc_media_release" (P);
    tracks = "libvlc_media_tracks_get" (P, *mut *mut *mut MTrack) -> u32;
    free_tracks = "libvlc_media_tracks_release" (*mut *mut MTrack, u32);
    meta = "libvlc_media_get_meta" (P, c_int) -> *mut c_char;
    free = "libvlc_free" (P);
    player = "libvlc_media_player_new" (P) -> P;
    drop_player = "libvlc_media_player_release" (P);
    set_media = "libvlc_media_player_set_media" (P, P);
    play = "libvlc_media_player_play" (P) -> c_int;
    set_pause = "libvlc_media_player_set_pause" (P, c_int);
    stop = "libvlc_media_player_stop" (P);
    state = "libvlc_media_player_get_state" (P) -> c_int;
    time = "libvlc_media_player_get_time" (P) -> i64;
    set_time = "libvlc_media_player_set_time" (P, i64);
    length = "libvlc_media_player_get_length" (P) -> i64;
    has_vout = "libvlc_media_player_has_vout" (P) -> u32;
    set_hwnd = "libvlc_media_player_set_hwnd" (P, P);
    volume = "libvlc_audio_set_volume" (P, c_int) -> c_int;
    mouse = "libvlc_video_set_mouse_input" (P, u32);
    keys = "libvlc_video_set_key_input" (P, u32);
    set_rate = "libvlc_media_player_set_rate" (P, f32) -> c_int;
    next_frame = "libvlc_media_player_next_frame" (P);
    audio = "libvlc_audio_get_track" (P) -> c_int;
    set_audio = "libvlc_audio_set_track" (P, c_int) -> c_int;
    audio_list = "libvlc_audio_get_track_description" (P) -> *mut Track;
    spu = "libvlc_video_get_spu" (P) -> c_int;
    set_spu = "libvlc_video_set_spu" (P, c_int) -> c_int;
    spu_list = "libvlc_video_get_spu_description" (P) -> *mut Track;
    video = "libvlc_video_get_track" (P) -> c_int;
    set_video = "libvlc_video_set_track" (P, c_int) -> c_int;
    video_list = "libvlc_video_get_track_description" (P) -> *mut Track;
    drop_tracks = "libvlc_track_description_list_release" (*mut Track);
    slave = "libvlc_media_player_add_slave" (P, c_int, *const c_char, bool) -> c_int;
    audio_delay = "libvlc_audio_set_delay" (P, i64) -> c_int;
    spu_delay = "libvlc_video_set_spu_delay" (P, i64) -> c_int;
    channel = "libvlc_audio_set_channel" (P, c_int) -> c_int;
    aspect = "libvlc_video_set_aspect_ratio" (P, *const c_char);
    crop = "libvlc_video_set_crop_geometry" (P, *const c_char);
    scale = "libvlc_video_set_scale" (P, f32);
    adjust_on = "libvlc_video_set_adjust_int" (P, u32, c_int);
    adjust = "libvlc_video_set_adjust_float" (P, u32, f32);
    devices = "libvlc_audio_output_device_enum" (P) -> *mut Device;
    drop_devices = "libvlc_audio_output_device_list_release" (*mut Device);
    device = "libvlc_audio_output_device_set" (P, *const c_char, *const c_char);
    chapters = "libvlc_media_player_get_full_chapter_descriptions" (P, c_int, *mut *mut *mut Chapter) -> c_int;
    drop_chapters = "libvlc_chapter_descriptions_release" (*mut *mut Chapter, u32);
    eq_new = "libvlc_audio_equalizer_new" () -> P;
    eq_preset = "libvlc_audio_equalizer_new_from_preset" (u32) -> P;
    eq_count = "libvlc_audio_equalizer_get_preset_count" () -> u32;
    eq_name = "libvlc_audio_equalizer_get_preset_name" (u32) -> *const c_char;
    eq_preamp = "libvlc_audio_equalizer_get_preamp" (P) -> f32;
    eq_amp = "libvlc_audio_equalizer_get_amp_at_index" (P, u32) -> f32;
    eq_set_preamp = "libvlc_audio_equalizer_set_preamp" (P, f32) -> c_int;
    eq_set_amp = "libvlc_audio_equalizer_set_amp_at_index" (P, f32, u32) -> c_int;
    eq_drop = "libvlc_audio_equalizer_release" (P);
    equalizer = "libvlc_media_player_set_equalizer" (P, P) -> c_int;
    parse = "libvlc_media_parse_with_options" (P, c_int, c_int) -> c_int;
    parsed = "libvlc_media_get_parsed_status" (P) -> c_int;
    duration = "libvlc_media_get_duration" (P) -> i64;
    frames = "libvlc_video_set_callbacks" (P, Lock, Unlock, Show, P);
    frame_format = "libvlc_video_set_format_callbacks" (P, Setup, P);
}

type Lock = unsafe extern "C" fn(P, *mut P) -> P;
type Unlock = unsafe extern "C" fn(P, P, *const P);
type Show = unsafe extern "C" fn(P, P);
type Setup = unsafe extern "C" fn(*mut P, *mut c_char, *mut u32, *mut u32, *mut u32, *mut u32) -> u32;
/// Image tirée d'une vidéo : VLC la dessine ici au lieu d'une fenêtre.
struct Shot { buf: Vec<u8>, w: u32, h: u32, n: std::sync::atomic::AtomicU32 }
unsafe extern "C" fn setup(op: *mut P, chroma: *mut c_char, w: *mut u32, h: *mut u32, pitch: *mut u32, lines: *mut u32) -> u32 {
    let s = &mut *(*op as *mut Shot);
    let k = (480.0 / (*w).max(*h).max(1) as f64).min(1.0);
    s.w = ((*w as f64 * k) as u32).max(16) & !7;
    s.h = ((*h as f64 * k) as u32).max(16) & !1;
    std::ptr::copy_nonoverlapping(c"RV32".as_ptr(), chroma, 4);
    (*w, *h, *pitch, *lines) = (s.w, s.h, s.w * 4, s.h);
    s.buf = vec![0; (s.w * (s.h + 2) * 4) as usize + 64];
    1
}
unsafe extern "C" fn lock(op: P, planes: *mut P) -> P { *planes = (*(op as *mut Shot)).buf.as_mut_ptr() as P; std::ptr::null_mut() }
unsafe extern "C" fn unlock(_: P, _: P, _: *const P) {}
unsafe extern "C" fn display(op: P, _: P) { (*(op as *mut Shot)).n.fetch_add(1, std::sync::atomic::Ordering::SeqCst); }
#[derive(Default)]
pub struct Info { pub dur: i64, pub tags: [String; 4], pub track: u32, pub image: Option<image::RgbImage> }

#[repr(C)] struct Track { id: c_int, name: *const c_char, next: *mut Track }
#[repr(C)] struct Device { next: *mut Device, id: *const c_char, name: *const c_char }
#[repr(C)] struct MTrack { codec: u32, fourcc: u32, id: c_int, kind: c_int, profile: c_int, level: c_int, video: *const VTrack, rate: u32, lang: *mut c_char, about: *mut c_char }
#[repr(C)] struct VTrack { h: u32, w: u32, sar_num: u32, sar_den: u32, fps_num: u32, fps_den: u32, turn: c_int }
#[repr(C)] struct Chapter { at: i64, long: i64, name: *const c_char }
unsafe fn text(s: *const c_char) -> String { if s.is_null() { String::new() } else { CStr::from_ptr(s).to_string_lossy().into_owned() } }
fn c(s: &str) -> CString { CString::new(s).unwrap_or_default() }
/// Adresse file:/// d'un fichier, pour les sous-titres ajoutés.
fn uri(path: &str) -> CString {
    let mut s = String::from(if path.starts_with(r"\\") { "file:" } else { "file:///" });
    for b in path.replace('\\', "/").bytes() { if b.is_ascii_alphanumeric() || b"/:-_.~".contains(&b) { s.push(b as char) } else { s += &format!("%{b:02X}") } }
    c(&s)
}
/// Chemin d'une adresse file:///.
fn file_of(u: &str) -> Option<String> {
    let t = u.strip_prefix("file:///")?.as_bytes();
    let (mut out, mut i) = (vec![], 0);
    while i < t.len() {
        match (t[i], t.get(i + 1..i + 3).and_then(|h| u8::from_str_radix(std::str::from_utf8(h).ok()?, 16).ok())) { (b'%', Some(b)) => { out.push(b); i += 3 } (b, _) => { out.push(b); i += 1 } }
    }
    String::from_utf8(out).ok()
}
#[derive(PartialEq, Clone, Copy)]
pub enum Kind { Video, Audio, Subs }

#[derive(PartialEq, Clone, Copy, Debug)]
pub enum State { Idle, Opening, Playing, Paused, Ended, Error }

/// Le moteur : une instance et un lecteur.
pub struct Vlc { api: Api, inst: P, mp: P, media: std::cell::Cell<P> }
unsafe impl Send for Vlc {}
unsafe impl Sync for Vlc {}

fn dossier() -> Option<std::path::PathBuf> {
    let here = std::env::current_exe().ok()?.parent()?.join("vlc");
    let pf = std::env::var_os("ProgramFiles").map(|p| std::path::PathBuf::from(p).join(r"VideoLAN\VLC"));
    [Some(here), pf].into_iter().flatten().find(|d| d.join("libvlc.dll").exists())
}

impl Vlc {
    pub fn new(no_audio: bool, more: &[String]) -> Option<Vlc> {
        unsafe {
            let m = LoadLibraryExW(&HSTRING::from(dossier()?.join("libvlc.dll").as_os_str()), None, LOAD_WITH_ALTERED_SEARCH_PATH).ok()?;
            let api = Api::load(m)?;
            let mut o = vec!["--ignore-config", "--no-video-title-show", "--avcodec-hw=any", "--no-osd", "--quiet"];
            if no_audio { o.push("--no-audio") }
            let o: Vec<CString> = o.into_iter().chain(more.iter().map(String::as_str)).map(c).collect();
            let a: Vec<_> = o.iter().map(|s| s.as_ptr()).collect();
            let inst = (api.new)(a.len() as c_int, a.as_ptr());
            if inst.is_null() { return None }
            let mp = (api.player)(inst);
            (api.mouse)(mp, 0);
            (api.keys)(mp, 0);
            Some(Vlc { api, inst, mp, media: std::cell::Cell::new(std::ptr::null_mut()) })
        }
    }
    unsafe fn media(&self, path: &str) -> P {
        if crate::net::url(path) { return CString::new(path).map_or(std::ptr::null_mut(), |c| (self.api.location)(self.inst, c.as_ptr())) }
        CString::new(path.replace('/', "\\")).map_or(std::ptr::null_mut(), |c| (self.api.media)(self.inst, c.as_ptr()))
    }
    pub fn hwnd(&self, h: isize) { unsafe { (self.api.set_hwnd)(self.mp, h as P) } }
    pub fn open(&self, path: &str, from_ms: i64) -> bool {
        unsafe {
            let m = self.media(path);
            if m.is_null() { return false }
            if from_ms > 0 { (self.api.option)(m, c(&format!(":start-time={:.3}", from_ms as f64 / 1000.0)).as_ptr()) }
            (self.api.set_media)(self.mp, m);
            let old = self.media.replace(m);
            if !old.is_null() { (self.api.drop_media)(old) }
            (self.api.play)(self.mp) == 0
        }
    }
    /// L'adresse donnait une liste et non une vidéo : lit son premier élément.
    pub fn follow(&self) -> bool {
        unsafe {
            let old = self.media.get();
            if old.is_null() { return false }
            let l = (self.api.subitems)(old);
            if l.is_null() { return false }
            let m = if (self.api.item_count)(l) > 0 { (self.api.item)(l, 0) } else { std::ptr::null_mut() };
            (self.api.drop_items)(l);
            if m.is_null() { return false }
            (self.api.set_media)(self.mp, m);
            (self.api.drop_media)(old);
            self.media.set(m);
            (self.api.play)(self.mp) == 0
        }
    }
    /// Fait passer un fichier dans une chaîne de sortie de VLC, sans rien afficher. Vrai si la lecture est allée au bout.
    pub fn send(&self, path: &str, options: &[String], step: impl Fn(f32), stop: impl Fn() -> bool) -> bool {
        unsafe {
            let m = self.media(path);
            if m.is_null() { return false }
            for o in options { (self.api.option)(m, c(o).as_ptr()) }
            let mp = (self.api.player)(self.inst);
            (self.api.set_media)(mp, m);
            (self.api.play)(mp);
            while !matches!((self.api.state)(mp), 5..=7) && !stop() { step((self.api.progress)(mp).clamp(0.0, 0.99)); std::thread::sleep(std::time::Duration::from_millis(100)) }
            let ok = (self.api.state)(mp) == 6 && !stop();
            (self.api.stop)(mp);        // ferme le fichier écrit
            (self.api.drop_player)(mp);
            (self.api.drop_media)(m);
            ok
        }
    }
    pub fn play(&self) { unsafe { (self.api.play)(self.mp); } }
    pub fn stop(&self) { unsafe { (self.api.stop)(self.mp) } }
    pub fn pause(&self, on: bool) { unsafe { (self.api.set_pause)(self.mp, on as c_int) } }
    pub fn state(&self) -> State {
        match unsafe { (self.api.state)(self.mp) } { 1 | 2 => State::Opening, 3 => State::Playing, 4 => State::Paused, 6 => State::Ended, 7 => State::Error, _ => State::Idle }
    }
    pub fn time(&self) -> i64 { unsafe { (self.api.time)(self.mp) }.max(0) }
    pub fn length(&self) -> i64 { unsafe { (self.api.length)(self.mp) }.max(0) }
    pub fn seek(&self, ms: i64) { unsafe { (self.api.set_time)(self.mp, ms) } }
    pub fn shown(&self) -> bool { unsafe { (self.api.has_vout)(self.mp) > 0 } }
    /// Taille de l'image telle qu'on la voit : pixels étirés et vidéo tournée (téléphone) compris.
    pub fn size(&self) -> Option<(f32, f32)> {
        unsafe {
            let (m, on) = (self.media.get(), (self.api.video)(self.mp));
            if m.is_null() { return None }
            let mut l: *mut *mut MTrack = std::ptr::null_mut();
            let n = (self.api.tracks)(m, &mut l);
            if n == 0 || l.is_null() { return None }
            let all = std::slice::from_raw_parts(l, n as usize);
            let seen = |t: &&*mut MTrack| (***t).kind == 1 && !(***t).video.is_null();
            let v = all.iter().filter(seen).find(|t| (***t).id == on).or_else(|| all.iter().find(seen)).map(|t| &*(**t).video);
            let out = v.filter(|v| v.w > 0 && v.h > 0).map(|v| {
                let sar = if v.sar_num > 0 && v.sar_den > 0 { v.sar_num as f32 / v.sar_den as f32 } else { 1.0 };
                let (w, h) = (v.w as f32 * sar, v.h as f32);
                if v.turn >= 4 { (h, w) } else { (w, h) }
            });
            (self.api.free_tracks)(l, n);
            out
        }
    }
    pub fn volume(&self, v: i32) { unsafe { (self.api.volume)(self.mp, v); } }
    pub fn rate(&self, v: f32) { unsafe { (self.api.set_rate)(self.mp, v); } }
    pub fn next_frame(&self) { unsafe { (self.api.next_frame)(self.mp) } }
    /// Pistes d'un genre : (numéro, nom, choisie). La première est « aucune » (-1).
    pub fn tracks(&self, k: Kind) -> Vec<(i32, String, bool)> {
        unsafe {
            let (l, now) = match k { Kind::Video => ((self.api.video_list)(self.mp), (self.api.video)(self.mp)), Kind::Audio => ((self.api.audio_list)(self.mp), (self.api.audio)(self.mp)), Kind::Subs => ((self.api.spu_list)(self.mp), (self.api.spu)(self.mp)) };
            let (mut p, mut out) = (l, vec![]);
            while let Some(t) = p.as_ref() { out.push((t.id, text(t.name), t.id == now)); p = t.next }
            if !l.is_null() { (self.api.drop_tracks)(l) }
            out
        }
    }
    pub fn pick(&self, k: Kind, id: i32) { unsafe { match k { Kind::Video => (self.api.set_video)(self.mp, id), Kind::Audio => (self.api.set_audio)(self.mp, id), Kind::Subs => (self.api.set_spu)(self.mp, id) }; } }
    pub fn add_subs(&self, path: &str) -> bool { unsafe { (self.api.slave)(self.mp, 0, uri(path).as_ptr(), true) == 0 } }
    pub fn delay(&self, k: Kind, s: f64) { let us = (s * 1e6) as i64; unsafe { if k == Kind::Audio { (self.api.audio_delay)(self.mp, us) } else { (self.api.spu_delay)(self.mp, us) }; } }
    pub fn channel(&self, n: i32) { unsafe { (self.api.channel)(self.mp, n); } }
    pub fn aspect(&self, r: &str) { let s = c(r); unsafe { (self.api.aspect)(self.mp, if r.is_empty() { std::ptr::null() } else { s.as_ptr() }) } }
    pub fn crop(&self, r: &str) { let s = c(r); unsafe { (self.api.crop)(self.mp, if r.is_empty() { std::ptr::null() } else { s.as_ptr() }) } }
    pub fn scale(&self, v: f32) { unsafe { (self.api.scale)(self.mp, v) } }
    /// Contraste, luminosité, teinte, saturation, gamma ; None = image d'origine.
    pub fn picture(&self, v: Option<[f32; 5]>) { unsafe { (self.api.adjust_on)(self.mp, 0, v.is_some() as c_int); for (i, x) in v.into_iter().flatten().enumerate() { (self.api.adjust)(self.mp, i as u32 + 1, x) } } }
    /// Sorties audio : (identifiant, nom).
    pub fn devices(&self) -> Vec<(String, String)> {
        unsafe {
            let l = (self.api.devices)(self.mp);
            let (mut p, mut out) = (l, vec![]);
            while let Some(d) = p.as_ref() { out.push((text(d.id), text(d.name))); p = d.next }
            if !l.is_null() { (self.api.drop_devices)(l) }
            out
        }
    }
    pub fn device(&self, id: &str) { let s = c(id); unsafe { (self.api.device)(self.mp, std::ptr::null(), if id.is_empty() { std::ptr::null() } else { s.as_ptr() }) } }
    /// Chapitres : (début en ms, nom).
    pub fn chapters(&self) -> Vec<(i64, String)> {
        unsafe {
            let mut l = std::ptr::null_mut();
            let n = (self.api.chapters)(self.mp, -1, &mut l);
            if n <= 0 || l.is_null() { return vec![] }
            let out = (0..n as usize).filter_map(|i| (*l.add(i)).as_ref()).map(|x| (x.at, text(x.name))).collect();
            (self.api.drop_chapters)(l, n as u32);
            out
        }
    }
    pub fn eq_names(&self) -> Vec<String> { unsafe { (0..(self.api.eq_count)()).map(|i| text((self.api.eq_name)(i))).collect() } }
    /// Préampli puis dix bandes d'un préréglage.
    pub fn eq_values(&self, i: u32) -> Vec<f64> { unsafe { let e = (self.api.eq_preset)(i); if e.is_null() { return vec![0.0; 11] } let v = std::iter::once((self.api.eq_preamp)(e)).chain((0..10).map(|b| (self.api.eq_amp)(e, b))).map(|x| (x as f64 * 10.0).round() / 10.0 + 0.0).collect(); (self.api.eq_drop)(e); v } }
    pub fn equalizer(&self, v: Option<&[f64]>) {
        unsafe {
            let Some(v) = v else { (self.api.equalizer)(self.mp, std::ptr::null_mut()); return };
            let e = (self.api.eq_new)();
            (self.api.eq_set_preamp)(e, v[0] as f32);
            for (i, x) in v[1..].iter().enumerate() { (self.api.eq_set_amp)(e, *x as f32, i as u32); }
            (self.api.equalizer)(self.mp, e);
            (self.api.eq_drop)(e);
        }
    }
    /// Durée d'un fichier en ms. Bloquant (2 s au plus).
    pub fn duration(&self, path: &str) -> i64 {
        unsafe {
            let m = self.media(path);
            if m.is_null() || (self.api.parse)(m, 0, 2000) != 0 { return 0 }
            for _ in 0..110 { if (self.api.parsed)(m) != 0 { break } std::thread::sleep(std::time::Duration::from_millis(20)) }
            let d = (self.api.duration)(m);
            (self.api.drop_media)(m);
            d.max(0)
        }
    }
    /// Pochette rangée dans le fichier audio.
    pub fn artwork(&self) -> Option<String> { unsafe { let m = self.media.get(); if m.is_null() { None } else { file_of(&self.tag(m, 15)) } } }
    /// Titre et artiste du fichier ouvert ; pour une radio, ce qui passe en ce moment.
    pub fn song(&self) -> (String, String) { unsafe { let m = self.media.get(); if m.is_null() { return Default::default() } let live = self.tag(m, 12); (if live.is_empty() { self.tag(m, 0) } else { live }, self.tag(m, 1)) } }
    unsafe fn tag(&self, m: P, k: c_int) -> String { let s = (self.api.meta)(m, k); if s.is_null() { return String::new() } let t = text(s); (self.api.free)(s as P); t.trim().to_string() }
    /// Durée, étiquettes et image d'un fichier. Bloquant : à appeler hors du fil de l'interface.
    /// Durée d'un fichier, en millisecondes.
    pub fn span(&self, path: &str) -> i64 {
        unsafe {
            let m = self.media(path);
            if m.is_null() { return 0 }
            if (self.api.parse)(m, 2, 6000) == 0 { for _ in 0..320 { if (self.api.parsed)(m) != 0 { break } std::thread::sleep(std::time::Duration::from_millis(20)) } }
            let n = (self.api.duration)(m).max(0);
            (self.api.drop_media)(m);
            n
        }
    }
    pub fn probe(&self, path: &str, audio: bool) -> Info {
        unsafe {
            let m = self.media(path);
            if m.is_null() { return Info::default() }
            if (self.api.parse)(m, 2, 6000) == 0 { for _ in 0..320 { if (self.api.parsed)(m) != 0 { break } std::thread::sleep(std::time::Duration::from_millis(20)) } }
            let mut i = Info { dur: (self.api.duration)(m).max(0), tags: [0, 1, 4, 2].map(|k| self.tag(m, k)), track: self.tag(m, 5).chars().take_while(char::is_ascii_digit).collect::<String>().parse().unwrap_or(0), image: None };
            if audio { i.image = file_of(&self.tag(m, 15)).and_then(|p| image::open(p).ok()).map(|p| p.thumbnail(400, 400).to_rgb8()) }
            if i.tags[0] == path.rsplit('\\').next().unwrap_or("") { i.tags[0].clear() }        // sans titre, VLC donne le nom du fichier
            (self.api.drop_media)(m);
            if !audio { i.image = self.frame(path, if i.dur > 4000 { (i.dur / 10).clamp(1000, 60_000) } else { 0 }) }
            i
        }
    }
    /// Image à cet instant, en petit. Bloquant : à appeler hors du fil de l'interface.
    pub fn shot(&self, path: &str, at: i64) -> Option<image::RgbImage> { unsafe { self.frame(path, at) } }
    unsafe fn frame(&self, path: &str, at: i64) -> Option<image::RgbImage> {
        let m = self.media(path);
        if m.is_null() { return None }
        for o in [":no-audio", ":avcodec-hw=none", ":no-spu", ":no-sub-autodetect-file", ":input-fast-seek", ":avcodec-threads=2"] { (self.api.option)(m, c(o).as_ptr()) }
        (self.api.option)(m, c(&format!(":start-time={:.3}", at as f64 / 1000.0)).as_ptr());
        let mut shot = Box::new(Shot { buf: vec![], w: 0, h: 0, n: 0.into() });
        let op = &mut *shot as *mut Shot as P;
        let mp = (self.api.player)(self.inst);
        (self.api.frames)(mp, lock, unlock, display, op);
        (self.api.frame_format)(mp, setup, std::ptr::null_mut());
        (self.api.set_media)(mp, m);
        (self.api.play)(mp);
        let t0 = std::time::Instant::now();
        let n = || (*(op as *const Shot)).n.load(std::sync::atomic::Ordering::SeqCst);
        while n() < 2 && !matches!((self.api.state)(mp), 5..=7) && t0.elapsed().as_secs() < 8 { std::thread::sleep(std::time::Duration::from_millis(15)) }
        (self.api.stop)(mp);
        (self.api.drop_player)(mp);
        (self.api.drop_media)(m);
        if n() == 0 { return None }
        let px = shot.buf.chunks_exact(4).take((shot.w * shot.h) as usize).flat_map(|p| [p[2], p[1], p[0]]).collect();
        image::RgbImage::from_raw(shot.w, shot.h, px)
    }
    /// Volume réel du fichier en `n` hauteurs de 0 à 1. Bloquant : à appeler hors du fil de l'interface.
    pub fn waveform(&self, path: &str, n: usize, stop: impl Fn() -> bool) -> Option<Vec<f32>> {
        let out = std::env::temp_dir().join(format!("rlc-{}-{:p}.wav", std::process::id(), &path));
        let o = CString::new(format!(":sout=#transcode{{vcodec=none,acodec=s16l,channels=1,samplerate=4000}}:std{{access=file,mux=wav,dst='{}'}}", out.display())).ok()?;
        unsafe {
            let m = self.media(path);
            if m.is_null() { return None }
            (self.api.option)(m, o.as_ptr());
            (self.api.option)(m, c":no-sout-video".as_ptr());
            let mp = (self.api.player)(self.inst);
            (self.api.set_media)(mp, m);
            (self.api.play)(mp);
            let t0 = std::time::Instant::now();
            while !matches!((self.api.state)(mp), 5..=7) && !stop() && t0.elapsed().as_secs() < 300 { std::thread::sleep(std::time::Duration::from_millis(40)) }
            (self.api.stop)(mp);
            (self.api.drop_player)(mp);
            (self.api.drop_media)(m);
        }
        let b = std::fs::read(&out);
        let _ = std::fs::remove_file(&out);
        let b = b.ok()?;
        if stop() || b.len() < 44 + n * 2 { return None }
        let s: Vec<f32> = b[44..].chunks_exact(2).map(|c| i16::from_le_bytes([c[0], c[1]]) as f32).collect();
        let k = s.len() / n;
        let v: Vec<f32> = (0..n).map(|i| (s[i * k..(i + 1) * k].iter().map(|x| x * x).sum::<f32>() / k as f32).sqrt()).collect();
        let top = v.iter().cloned().fold(1.0, f32::max);
        Some(v.iter().map(|x| x / top).collect())
    }
}
