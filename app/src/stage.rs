//! Fenêtre où VLC dessine : elle suit la fenêtre de l'interface, juste derrière elle.
use std::sync::atomic::{AtomicBool, AtomicI32, AtomicIsize, Ordering::SeqCst};
use windows::core::w;
use windows::Win32::Foundation::*;
use windows::Win32::Graphics::Gdi::{ClientToScreen, GetStockObject, BLACK_BRUSH, HBRUSH};
use windows::Win32::System::LibraryLoader::GetModuleHandleW;
use windows::Win32::UI::Shell::{DefSubclassProc, SetWindowSubclass};
use windows::Win32::UI::WindowsAndMessaging::*;

static UI: AtomicIsize = AtomicIsize::new(0);
static VIDEO: AtomicIsize = AtomicIsize::new(0);
static VISIBLE: AtomicBool = AtomicBool::new(false);
static FULL: AtomicBool = AtomicBool::new(false);
/// Petite fenêtre : forme à garder quand on l'agrandit (0 : pas de petite fenêtre), en millièmes.
static RATIO: AtomicI32 = AtomicI32::new(0);
/// Petite barre audio : hauteur fixe, et zones où la souris agit au lieu de déplacer la fenêtre (x négatif : compté depuis la droite).
static FLAT: AtomicI32 = AtomicI32::new(0);
static HOLES: std::sync::Mutex<[[i32; 4]; 3]> = std::sync::Mutex::new([[0; 4]; 3]);
static DRAG: AtomicBool = AtomicBool::new(false);
static TWICE: AtomicBool = AtomicBool::new(false);
// tailles en pixels : barre du haut, barre du bas, zone de boutons à gauche et à droite de la barre du haut
/// Petite carte de la bibliothèque : la vidéo passe devant l'interface, à cette place (en pixels). Largeur 0 : cachée.
static CARD: std::sync::Mutex<Option<[i32; 4]>> = std::sync::Mutex::new(None);
static HIT: AtomicBool = AtomicBool::new(false);
static TOP: AtomicI32 = AtomicI32::new(41);
static BOTTOM: AtomicI32 = AtomicI32::new(54);
/// Bibliothèque à côté de la vidéo : largeur prise à gauche.
static SIDE: AtomicI32 = AtomicI32::new(0);
static LEFT: AtomicI32 = AtomicI32::new(300);
static RIGHT: AtomicI32 = AtomicI32::new(160);

fn h(a: &AtomicIsize) -> HWND { HWND(a.load(SeqCst) as _) }

pub fn card(at: Option<[i32; 4]>) { let mut c = CARD.lock().unwrap(); if *c != at { *c = at; drop(c); place() } }
/// La carte vient d'être cliquée.
pub fn hit() -> bool { HIT.swap(false, SeqCst) }
unsafe extern "system" fn plain(h: HWND, m: u32, w: WPARAM, l: LPARAM) -> LRESULT {
    if m == WM_MOUSEACTIVATE { return LRESULT(MA_NOACTIVATE as isize) }
    if m == WM_LBUTTONDOWN || (m == WM_PARENTNOTIFY && w.0 & 0xffff == WM_LBUTTONDOWN as usize) { HIT.store(CARD.lock().unwrap().is_some(), SeqCst) }
    DefWindowProcW(h, m, w, l) }
/// Crée la fenêtre vidéo dans son propre fil : arrêter VLC ne peut pas bloquer l'interface.
pub fn video() -> isize { VIDEO.load(SeqCst) }
pub fn create() {
    let (tx, rx) = std::sync::mpsc::channel();
    std::thread::spawn(move || unsafe {
        let inst = GetModuleHandleW(None).unwrap();
        RegisterClassW(&WNDCLASSW { lpfnWndProc: Some(plain), hInstance: inst.into(), hbrBackground: HBRUSH(GetStockObject(BLACK_BRUSH).0), lpszClassName: w!("RlcVideo"), ..Default::default() });
        let v = CreateWindowExW(WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE, w!("RlcVideo"), w!("RLC video"), WS_POPUP | WS_CLIPCHILDREN, 0, 0, 16, 16, None, None, Some(inst.into()), None).unwrap();
        VIDEO.store(v.0 as isize, SeqCst);
        let _ = tx.send(());
        let mut m = MSG::default();
        while GetMessageW(&mut m, None, 0, 0).as_bool() { let _ = TranslateMessage(&m); DispatchMessageW(&m); }
    });
    let _ = rx.recv();
}
pub fn attach(ui: isize) { UI.store(ui, SeqCst); unsafe { let _ = SetWindowSubclass(h(&UI), Some(follow), 1, 0); } place(); }
pub fn sizes(top: i32, bottom: i32, left: i32, right: i32) { TOP.store(top, SeqCst); BOTTOM.store(bottom, SeqCst); LEFT.store(left, SeqCst); RIGHT.store(right, SeqCst); place(); }
pub fn side(w: i32) { if SIDE.swap(w, SeqCst) != w { place() } }
pub fn show(on: bool) { if VISIBLE.swap(on, SeqCst) != on { place() } }
pub fn ratio(r: f32) { RATIO.store((r * 1000.0) as i32, SeqCst); place() }
pub fn flat(tall: i32, holes: [[i32; 4]; 3]) { *HOLES.lock().unwrap() = holes; FLAT.store(tall, SeqCst) }
/// La petite fenêtre se tire par l'image.
pub fn drag(on: bool) { DRAG.store(on, SeqCst) }
/// Double-clic sur l'image de la petite fenêtre.
pub fn twice() -> bool { TWICE.swap(false, SeqCst) }
/// La souris est sur notre fenêtre, et rien ne la cache à cet endroit.
pub fn over() -> bool {
    let (mut p, ui, v) = (POINT::default(), h(&UI), h(&VIDEO));
    unsafe { if GetCursorPos(&mut p).is_err() { return false } let w = GetAncestor(WindowFromPoint(p), GA_ROOT); !w.is_invalid() && (w == ui || w == v) }
}
pub fn full(on: bool) { FULL.store(on, SeqCst); place(); }

/// Surface du bureau sans la barre des tâches, sur l'écran de la fenêtre : gauche, haut, droite, bas.
pub fn desk() -> (i32, i32, i32, i32) {
    use windows::Win32::Graphics::Gdi::{GetMonitorInfoW, MonitorFromWindow, MONITORINFO, MONITOR_DEFAULTTONEAREST};
    let mut i = MONITORINFO { cbSize: std::mem::size_of::<MONITORINFO>() as u32, ..Default::default() };
    unsafe { let _ = GetMonitorInfoW(MonitorFromWindow(h(&UI), MONITOR_DEFAULTTONEAREST), &mut i); }
    (i.rcWork.left, i.rcWork.top, i.rcWork.right, i.rcWork.bottom)
}

pub fn place() {
    let (ui, v) = (h(&UI), h(&VIDEO));
    if ui.is_invalid() || v.is_invalid() { return }
    unsafe {
        if !VISIBLE.load(SeqCst) || IsIconic(ui).as_bool() || !IsWindowVisible(ui).as_bool() { let _ = ShowWindow(v, SW_HIDE); return }
        let (mut r, mut p) = (RECT::default(), POINT::default());
        let _ = GetClientRect(ui, &mut r);
        let _ = ClientToScreen(ui, &mut p);
        if let Some([x, y, w, h]) = *CARD.lock().unwrap() {
            if w == 0 { let _ = ShowWindow(v, SW_HIDE); return }
            // juste devant l'interface, sans passer devant les autres programmes
            let over = GetWindow(ui, GW_HWNDPREV).unwrap_or_default();
            let top = GetWindowLongW(ui, GWL_EXSTYLE) as u32 & WS_EX_TOPMOST.0 != 0;
            let (after, keep) = if over == v { (HWND_TOP, SWP_NOZORDER) } else if !over.is_invalid() { (over, SWP_SHOWWINDOW) } else if top { (HWND_TOPMOST, SWP_SHOWWINDOW) } else { (HWND_TOP, SWP_SHOWWINDOW) };
            let _ = SetWindowPos(v, Some(after), p.x + x, p.y + y, w, h, SWP_NOACTIVATE | SWP_SHOWWINDOW | SWP_NOSENDCHANGING | keep);
            return
        }
        let (t, b, s) = if FULL.load(SeqCst) || RATIO.load(SeqCst) > 0 { (0, 0, 0) } else { (TOP.load(SeqCst), BOTTOM.load(SeqCst), SIDE.load(SeqCst)) };
        let _ = SetWindowPos(v, Some(ui), p.x + s, p.y + t, (r.right - s).max(1), (r.bottom - t - b).max(1), SWP_NOACTIVATE | SWP_SHOWWINDOW | SWP_NOSENDCHANGING);
    }
}
unsafe extern "system" fn follow(hw: HWND, m: u32, wp: WPARAM, lp: LPARAM, _: usize, _: usize) -> LRESULT {
    if m == WM_NCHITTEST && !FULL.load(SeqCst) {
        let mut r = RECT::default();
        let _ = GetWindowRect(hw, &mut r);
        let (x, y) = ((lp.0 & 0xffff) as i16 as i32 - r.left, ((lp.0 >> 16) & 0xffff) as i16 as i32 - r.top);
        let (w, he, e) = (r.right - r.left, r.bottom - r.top, 6);
        let flat = FLAT.load(SeqCst) > 0 && RATIO.load(SeqCst) > 0;
        if flat && x >= e && x < w - e {
            let (y, side) = (y, |v: i32| if v <= 0 { w + v } else { v });
            return LRESULT(if HOLES.lock().unwrap().iter().any(|o| x >= side(o[0]) && x < side(o[1]) && y >= o[2] && y < o[3]) { HTCLIENT } else { HTCAPTION } as isize);
        }
        if flat { return LRESULT(if x < e { HTLEFT } else { HTRIGHT } as isize) }
        if !IsZoomed(hw).as_bool() {
            let hit = match (x < e, x >= w - e, y < e, y >= he - e) {
                (true, _, true, _) => HTTOPLEFT, (_, true, true, _) => HTTOPRIGHT, (true, _, _, true) => HTBOTTOMLEFT, (_, true, _, true) => HTBOTTOMRIGHT,
                (true, ..) => HTLEFT, (_, true, ..) => HTRIGHT, (_, _, true, _) => HTTOP, (_, _, _, true) => HTBOTTOM, _ => HTCLIENT,
            };
            if hit != HTCLIENT { return LRESULT(hit as isize) }
        }
        if DRAG.load(SeqCst) && y >= TOP.load(SeqCst) && y < he - BOTTOM.load(SeqCst) { return LRESULT(HTCAPTION as isize) }
        return LRESULT(if y < TOP.load(SeqCst) && x > LEFT.load(SeqCst) && x < w - RIGHT.load(SeqCst) { HTCAPTION } else { HTCLIENT } as isize);
    }
    if RATIO.load(SeqCst) > 0 {
        if m == WM_NCLBUTTONDBLCLK { TWICE.store(true, SeqCst); return LRESULT(0) }      // et non « agrandir »
        // la molette arrive aussi là où l'image sert à tirer la fenêtre : on dit d'abord à l'interface où est la souris
        if matches!(m, WM_MOUSEWHEEL | WM_MOUSEHWHEEL) {
            let mut p = POINT { x: (lp.0 & 0xffff) as i16 as i32, y: ((lp.0 >> 16) & 0xffff) as i16 as i32 };
            let _ = windows::Win32::Graphics::Gdi::ScreenToClient(hw, &mut p);
            DefSubclassProc(hw, WM_MOUSEMOVE, WPARAM(0), LPARAM(((p.y << 16) | (p.x & 0xffff)) as isize));
        }
        if m == WM_SIZING && FLAT.load(SeqCst) > 0 {
            let (r, low) = (&mut *(lp.0 as *mut RECT), FLAT.load(SeqCst));
            let w = (r.right - r.left).max(low * 7 / 2);
            if wp.0 as u32 == WMSZ_LEFT { r.left = r.right - w } else { r.right = r.left + w }
            r.bottom = r.top + low;
            return LRESULT(1)
        }
        if m == WM_SIZING {
            let (r, q, side) = (&mut *(lp.0 as *mut RECT), RATIO.load(SeqCst) as f32 / 1000.0, wp.0 as u32);
            let w = if matches!(side, WMSZ_TOP | WMSZ_BOTTOM) { (r.bottom - r.top) as f32 * q } else { (r.right - r.left) as f32 }.max(240.0).max(135.0 * q);
            let he = (w / q).round() as i32;
            if matches!(side, WMSZ_LEFT | WMSZ_TOPLEFT | WMSZ_BOTTOMLEFT) { r.left = r.right - w as i32 } else { r.right = r.left + w as i32 }
            if matches!(side, WMSZ_TOP | WMSZ_TOPLEFT | WMSZ_TOPRIGHT) { r.top = r.bottom - he } else { r.bottom = r.top + he }
            return LRESULT(1)
        }
    }
    let r = DefSubclassProc(hw, m, wp, lp);
    if matches!(m, WM_WINDOWPOSCHANGED | WM_SHOWWINDOW | WM_SIZE) { place() }
    r
}
