//! Aperçu de l'image sous la souris, sur la barre de lecture. Préparé hors du fil de l'interface ; seule la dernière demande compte.
use crate::{vlc::Vlc, Main};
use slint::{Image, Rgb8Pixel, SharedPixelBuffer};
use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::atomic::{AtomicU64, Ordering::SeqCst};
use std::sync::{Arc, Condvar, Mutex};

type Want = (Arc<Vlc>, PathBuf, i64, u64);        // lecteur, fichier, instant en ms, numéro du fichier ouvert
#[derive(Default)]
pub struct Peek { desk: Arc<(Mutex<Option<Want>>, Condvar)>, on: std::cell::Cell<bool> }

/// Instant de l'image montrée : 240 images au plus pour tout le fichier, une par seconde au mieux.
pub fn step(at: i64, dur: i64) -> i64 { let s = ((dur + 239_999) / 240_000).max(1) * 1000; at.clamp(0, (dur - 500).max(0)) / s * s }
impl Peek {
    pub fn ask(&self, w: Want, job: &Arc<AtomicU64>, ui: &slint::Weak<Main>) {
        if !self.on.replace(true) {
            let (desk, job, ui) = (self.desk.clone(), job.clone(), ui.clone());
            std::thread::spawn(move || {
                let mut kept: HashMap<i64, SharedPixelBuffer<Rgb8Pixel>> = HashMap::new();
                let mut of = 0;
                loop {
                    let (vlc, p, at, id) = { let mut l = desk.0.lock().unwrap(); loop { if let Some(w) = l.take() { break w } l = desk.1.wait(l).unwrap() } };
                    if of != id { kept.clear(); of = id }
                    if !kept.contains_key(&at) { if let Some(i) = vlc.shot(&p.to_string_lossy(), at) { kept.insert(at, SharedPixelBuffer::clone_from_slice(i.as_raw(), i.width(), i.height())); } }
                    let Some(px) = kept.get(&at).cloned() else { continue };
                    let job = job.clone();
                    let _ = ui.upgrade_in_event_loop(move |ui| if job.load(SeqCst) == id { ui.set_peek_pic(Image::from_rgb8(px)) });
                }
            });
        }
        *self.desk.0.lock().unwrap() = Some(w);
        self.desk.1.notify_one();
    }
    pub fn forget(&self) { *self.desk.0.lock().unwrap() = None }
}
#[cfg(test)]
mod tests {
    #[test]
    fn steps() { assert_eq!(super::step(7_400, 20_000), 7_000); assert_eq!(super::step(3_599_000, 3_600_000), 3_585_000); assert_eq!(super::step(-5, 0), 0); }
}
