//! Conversion d'un fichier, avec le moteur de VLC et en tâche de fond.
//! Le résultat s'écrit d'abord à côté sous un nom provisoire : un fichier fini est toujours complet.
use crate::vlc::Vlc;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, AtomicU32, Ordering::SeqCst};
use std::sync::{Arc, Mutex};

pub struct Format { pub id: &'static str, pub fr: &'static str, pub en: &'static str, pub image: bool }
pub const FORMATS: [Format; 5] = [
    Format { id: "mp4", fr: "MP4, lisible partout", en: "MP4, plays everywhere", image: true }, Format { id: "mkv", fr: "MKV, sans perte de qualité", en: "MKV, no quality loss", image: true },
    Format { id: "mp3", fr: "MP3", en: "MP3", image: false }, Format { id: "m4a", fr: "M4A (AAC)", en: "M4A (AAC)", image: false }, Format { id: "wav", fr: "WAV, sans compression", en: "WAV, uncompressed", image: false },
];
#[derive(Clone, Copy, PartialEq, Debug)]
pub enum End { Done, Stopped, Denied, Silent, Failed }
#[derive(Default)]
pub struct Work { pub busy: AtomicBool, stop: AtomicBool, step: AtomicU32, pub end: Mutex<Option<(End, PathBuf)>> }

/// À côté de l'original, sous un nom encore libre.
pub fn suggest(src: &Path, id: &str) -> PathBuf {
    let name = src.file_stem().unwrap_or_default().to_string_lossy().into_owned();
    (1..).map(|n| src.with_file_name(if n == 1 { format!("{name}.{id}") } else { format!("{name} ({n}).{id}") })).find(|p| !p.exists()).unwrap_or_default()
}
fn chain(id: &str, tall: i32, to: &str) -> Vec<String> {
    let to = to.replace('\\', r"\\").replace('\'', r"\'");
    let sound = |c: &str| format!("transcode{{vcodec=none,scodec=none,acodec={c},channels=2}}:");
    let (work, mux) = match id {
        "mp4" => (format!("transcode{{vcodec=h264,venc=x264{{preset=veryfast,crf=20}}{},acodec=mp4a,ab=192,channels=2,scodec=none}}:", if tall > 0 { format!(",maxheight={tall}") } else { String::new() }), "mp4"),
        "mkv" => (String::new(), "avformat{mux=matroska}"),
        "mp3" => (sound("mp3,ab=192"), "raw"), "m4a" => (sound("mp4a,ab=192"), "mp4"), _ => (sound("s16l"), "wav"),
    };
    let mut o = vec![format!(":sout=#{work}std{{access=file,mux={mux},dst='{to}'}}"), ":no-sub-autodetect-file".into()];
    o.push(if id == "mkv" { ":sout-all" } else if id == "mp4" { ":no-sout-all" } else { ":no-sout-video" }.into());
    o
}
impl Work {
    pub fn progress(&self) -> f32 { f32::from_bits(self.step.load(SeqCst)) }
    pub fn cancel(&self) { self.stop.store(true, SeqCst) }
    pub fn start(self: &Arc<Self>, vlc: Arc<Vlc>, src: PathBuf, id: &'static str, tall: i32, target: PathBuf) -> bool {
        if src == target || !src.is_file() || self.busy.swap(true, SeqCst) { return false }
        self.stop.store(false, SeqCst);
        self.step.store(0, SeqCst);
        let w = self.clone();
        std::thread::spawn(move || {
            let e = w.run(&vlc, &src, id, tall, &target);
            *w.end.lock().unwrap() = Some((e, target));
            w.busy.store(false, SeqCst);
        });
        true
    }
    fn run(&self, vlc: &Vlc, src: &Path, id: &str, tall: i32, target: &Path) -> End {
        let name = target.file_stem().unwrap_or_default().to_string_lossy().into_owned();
        let part = (0..).map(|n| target.with_file_name(format!("{name}{}.part.{id}", if n == 0 { String::new() } else { n.to_string() }))).find(|p| !p.exists()).unwrap_or_default();
        if std::fs::File::create(&part).is_err() { return End::Denied }
        let s = src.to_string_lossy();
        let ok = vlc.send(&s, &chain(id, tall, &part.to_string_lossy()), |v| self.step.store(v.to_bits(), SeqCst), || self.stop.load(SeqCst));
        let size = std::fs::metadata(&part).map_or(0, |m| m.len());
        // un disque plein ou un codec manquant laissent un fichier trop court : on compare les durées
        let (want, got) = if ok && size > 1000 { (vlc.span(&s), vlc.span(&part.to_string_lossy())) } else { (0, 0) };
        let e = if self.stop.load(SeqCst) { End::Stopped } else if ok && size <= 1000 && !matches!(id, "mp4" | "mkv") { End::Silent }
            else if got > 0 && (want == 0 || got >= want - 2000 - want / 20) { if std::fs::rename(&part, target).is_ok() { End::Done } else { End::Denied } } else { End::Failed };
        if e != End::Done { let _ = std::fs::remove_file(&part); }
        e
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    /// Vraie conversion, avec le VLC du PC : `RLC_CONV` donne le fichier à convertir.
    #[test]
    fn converts() {
        let Some(src) = std::env::var_os("RLC_CONV").map(PathBuf::from) else { return };
        let vlc = Arc::new(Vlc::new(true, &[]).unwrap());
        let dir = std::env::temp_dir().join(format!("rlc essai d'été {}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        for f in &FORMATS {
            let out = dir.join(format!("x.{}", f.id));
            let e = Work::default().run(&vlc, &src, f.id, 360, &out);
            println!("{} {e:?} {} octets, {} ms", f.id, std::fs::metadata(&out).map_or(0, |m| m.len()), vlc.span(&out.to_string_lossy()));
            assert_eq!(e, End::Done);
        }
        assert_eq!(std::fs::read_dir(&dir).unwrap().count(), FORMATS.len());
        std::fs::remove_dir_all(dir).unwrap();
    }
}
