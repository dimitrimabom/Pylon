//! Dessins calculés : ondes de l'interface et couverture propre à chaque fichier.
use std::f32::consts::TAU;
use std::fmt::Write;

const TONES: [[&str; 3]; 6] = [["#38BDF8", "#6C8CFF", "#F052B3"], ["#38BDF8", "#18AAD3", "#19D3A2"], ["#6C8CFF", "#8E42FF", "#38BDF8"], ["#F052B3", "#8E42FF", "#38BDF8"], ["#19D3A2", "#38BDF8", "#185DD3"], ["#38BDF8", "#8E42FF", "#E15032"]];
const GROUNDS: [u32; 6] = [0x0c1a30, 0x0a1f2b, 0x150f30, 0x1c0f2c, 0x0a2024, 0x141230];

fn line(pts: impl Iterator<Item = (f32, f32)>) -> String {
    let mut s = String::new();
    for (i, (x, y)) in pts.enumerate() { let _ = write!(s, "{}{x:.1} {y:.2}", if i == 0 { "M" } else { "L" }); }
    s
}
/// Sinusoïde de largeur `w` autour de `mid` ; l'amplitude dépend de x.
pub fn wave(w: f32, mid: f32, period: f32, amp: impl Fn(f32) -> f32) -> String {
    let n = (w / 1.5) as usize;
    line((0..=n).map(|i| { let x = w * i as f32 / n as f32; (x, mid + amp(x) * (TAU * x / period).sin()) }))
}

struct Rng(u64);
impl Rng {
    /// Graine tirée du nom : le même fichier garde toujours sa couverture.
    fn new(name: &str) -> Rng { Rng(name.bytes().fold(0xcbf29ce484222325, |h, b| (h ^ b as u64).wrapping_mul(0x100000001b3))) }
    fn next(&mut self) -> u64 { self.0 = self.0.wrapping_add(0x9e3779b97f4a7c15); let mut z = self.0; z = (z ^ (z >> 30)).wrapping_mul(0xbf58476d1ce4e5b9); z = (z ^ (z >> 27)).wrapping_mul(0x94d049bb133111eb); z ^ (z >> 31) }
    fn range(&mut self, a: f32, b: f32) -> f32 { a + (b - a) * ((self.next() >> 40) as f32 / (1u64 << 24) as f32) }
}

/// Fond propre à un nom.
pub fn ground(name: &str) -> u32 { GROUNDS[(Rng::new(name).next() % 6) as usize] }
/// Couverture d'un fichier sans image : ruban d'ondes (vidéo) ou onde en cercle (audio). Renvoie le SVG et la couleur du fond.
pub fn cover(name: &str, audio: bool) -> (String, u32) {
    let mut r = Rng::new(name);
    let tone = (r.next() % 6) as usize;
    let (w, h) = if audio { (200.0, 200.0) } else { (316.0f32, 178.0f32) };
    let mut s = format!(r##"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{}" height="{}"><defs><linearGradient id="g" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="{w}" y2="{}">"##, w * 4.0, h * 4.0, h * 0.3);
    for (i, c) in TONES[tone].iter().enumerate() { let _ = write!(s, r#"<stop offset="{}" stop-color="{c}"/>"#, i as f32 / 2.0); }
    s += r##"</linearGradient></defs><g fill="none" stroke="url(#g)">"##;
    let n = if audio { 26 } else { 30 };
    let (p, tw) = (r.range(0.0, TAU), r.range(0.8, 1.7));
    let (f, a, c, k) = (r.range(1.1, 2.1), h * r.range(0.24, 0.34), r.range(0.35, 0.65) * w, 3.0 + (r.next() % 4) as f32);
    for i in 0..n {
        let u = 2.0 * i as f32 / (n - 1) as f32 - 1.0;
        let v = 1.0 - u.abs();
        let d = if audio {
            line((0..=180).map(|j| { let q = TAU * j as f32 / 180.0; let l = 52.0 + u * 17.0 + 13.0 * (k * q + p + u * tw).sin() * (1.0 - 0.3 * u.abs()); (100.0 + l * q.cos(), 100.0 + l * q.sin()) })) + "Z"
        } else {
            line((-2..73).map(|j| { let x = w * j as f32 / 70.0; (x, h / 2.0 + (-((x - c) / (w * 0.55)).powi(2)).exp() * a * (TAU * f * x / w + p + u * tw).sin() * (1.0 - 0.4 * u.abs()) + u * h * 0.1) }))
        };
        let _ = write!(s, r#"<path d="{d}" stroke-width="{:.2}" stroke-opacity="{:.2}"/>"#, 0.7 + 0.65 * v, 0.25 + 0.65 * v);
    }
    s += "</g>";
    if audio { s += r##"<circle cx="100" cy="100" r="9" fill="#fff"/>"## }
    (s + "</svg>", GROUNDS[tone])
}

#[cfg(test)]
mod tests {
    #[test]
    fn same_name_same_cover() {
        assert_eq!(super::cover("Film.mp4", false), super::cover("Film.mp4", false));
        assert_ne!(super::cover("Film.mp4", false).0, super::cover("Autre.mp4", false).0);
    }
}
