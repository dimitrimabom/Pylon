"""Vignettes au survol de la barre de lecture et forme d'onde : ffmpeg, en tâche de fond, avec cache disque.

Sans ffmpeg (ou pour une adresse réseau), rien n'est renvoyé : la barre montre l'heure seule.
"""
import hashlib
import json
import math
import os
import re
import subprocess
import threading
from pathlib import Path

from PySide6.QtCore import QObject, QRect, QUrl, Signal, Slot
from PySide6.QtGui import QImage

CACHE_MAX = 200 * 1024 * 1024
WAVE_POINTS = 512
WAVE_HEIGHT = 128
BACK = 960              # côté du fond flouté ; il est étiré à la largeur de la fenêtre
BLUR = 5
BACK_LIGHT = 46         # clarté au plus du fond (0 à 255) sous le titre gris : au-delà, il se lirait mal


class Preview(QObject):
    thumbReady = Signal(str, int, str)      # chemin, seconde, image
    waveReady = Signal(str, "QVariantList")  # chemin, hauteurs de 0 à 1
    coverReady = Signal(str, "QVariantMap")  # chemin, voir cover()

    def __init__(self, folder, ffmpeg):
        super().__init__()
        self._dir = Path(folder)
        self._dir.mkdir(parents=True, exist_ok=True)
        self._ffmpeg = ffmpeg
        self._cond = threading.Condition()
        self._want = None           # dernière vignette demandée : les précédentes sont abandonnées
        self._procs = set()
        self._waves = set()         # formes d'onde en cours
        self._covers = {}           # pochettes déjà lues ; None = en cours
        self._closed = False
        if ffmpeg:
            threading.Thread(target=self._loop, daemon=True).start()

    # --- outils ---
    @staticmethod
    def step(duration):
        """Écart entre deux vignettes : 1 s pour les clips, davantage pour les films (240 au plus)."""
        return max(1, math.ceil(duration / 240))

    def _key(self, path):
        try:
            st = os.stat(path)
        except OSError:
            return ""                   # réseau, fichier disparu
        return hashlib.sha1(f"{path}|{st.st_mtime_ns}|{st.st_size}".encode("utf-8")).hexdigest()[:20]

    def _run(self, args, timeout):
        with self._cond:
            if self._closed:
                return None
            p = subprocess.Popen([self._ffmpeg, "-hide_banner", "-loglevel", "error", "-nostdin", *args],
                                 stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL,
                                 creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0)
                                 | getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0))
            self._procs.add(p)
        try:
            out, _ = p.communicate(timeout=timeout)
            return out if p.returncode == 0 else None
        except subprocess.TimeoutExpired:
            p.kill()
            p.communicate()
            return None
        finally:
            with self._cond:
                self._procs.discard(p)

    # --- vignettes ---
    @Slot(str, float, float, result=str)
    def thumb(self, path, sec, duration):
        """Image déjà prête (URL), sinon "" et elle arrive par thumbReady."""
        if not self._ffmpeg or duration <= 0:
            return ""
        st = self.step(duration)
        t = int(max(0, min(sec, duration - 0.5)) // st * st)
        key = self._key(path)
        if not key:
            return ""
        out = self._dir / f"{key}_{t}.jpg"
        if out.exists():
            return QUrl.fromLocalFile(str(out)).toString()
        with self._cond:
            self._want = (path, t, out)
            self._cond.notify()
        return ""

    def _loop(self):
        self._trim()
        while True:
            with self._cond:
                while self._want is None and not self._closed:
                    self._cond.wait()
                if self._closed:
                    return
                path, t, out = self._want
                self._want = None
            tmp = out.with_suffix(".part.jpg")
            try:
                self._run(["-y", "-ss", str(t), "-i", path, "-an", "-sn", "-frames:v", "1", "-vf",
                           "scale=512:288:force_original_aspect_ratio=decrease,pad=512:288:(ow-iw)/2:(oh-ih)/2",
                           "-q:v", "4", str(tmp)], 15)
                if tmp.exists() and tmp.stat().st_size:
                    tmp.replace(out)
                    self.thumbReady.emit(path, t, QUrl.fromLocalFile(str(out)).toString())
            except (OSError, RuntimeError):     # ffmpeg illisible, disque plein, appli en train de fermer
                pass

    def _trim(self):
        """Le cache ne dépasse pas 200 Mo : les plus anciens fichiers partent d'abord."""
        try:
            files = sorted(((f.stat().st_mtime, f.stat().st_size, f) for f in self._dir.iterdir() if f.is_file()), key=lambda x: x[0], reverse=True)
        except OSError:
            return
        total = 0
        for _, size, f in files:
            total += size
            if total > CACHE_MAX:
                try:
                    f.unlink()
                except OSError:
                    pass

    # --- forme d'onde ---
    @Slot(str, result="QVariantList")
    def wave(self, path):
        """Hauteurs déjà calculées, sinon [] et elles arrivent par waveReady."""
        key = self._key(path) if self._ffmpeg else ""
        if not key:
            return []
        out = self._dir / f"{key}.wave.json"
        try:
            return json.loads(out.read_text())
        except (OSError, ValueError):
            pass
        if path not in self._waves:
            self._waves.add(path)
            threading.Thread(target=self._make_wave, args=(path, out), daemon=True).start()
        return []

    def _make_wave(self, path, out):
        try:
            raw = self._run(["-i", path, "-vn", "-sn", "-filter_complex",
                             f"[0:a:0]aformat=channel_layouts=mono,showwavespic=s={WAVE_POINTS}x{WAVE_HEIGHT}:colors=white,format=gray",
                             "-frames:v", "1", "-f", "rawvideo", "-"], 600)
            if not raw or len(raw) < WAVE_POINTS * WAVE_HEIGHT:
                return
            tall = [sum(raw[y * WAVE_POINTS + x] > 40 for y in range(WAVE_HEIGHT)) for x in range(WAVE_POINTS)]
            top = max(tall) or 1
            levels = [round(v / top, 3) for v in tall]
            out.write_text(json.dumps(levels))
            self.waveReady.emit(path, levels)
        except (OSError, RuntimeError):
            pass
        finally:
            self._waves.discard(path)

    # --- pochette et étiquettes ---
    @Slot(str, result="QVariantMap")
    def cover(self, path):
        """Pochette et étiquettes d'un fichier audio : cover, back (floutée), shade (voile, 0 à 1), title, artist.

        {} = pas encore prêt, la réponse arrive par coverReady ; cover vide = le fichier n'a pas d'image.
        """
        key = self._key(path) if self._ffmpeg else ""
        if not key:
            return {"cover": "", "back": "", "shade": 0.0, "title": "", "artist": ""}
        if key not in self._covers:
            self._covers[key] = None
            threading.Thread(target=self._make_cover, args=(path, key), daemon=True).start()
        return self._covers[key] or {}

    @staticmethod
    def _tags(text):
        out = {}
        for line in text.splitlines():
            m = re.match(r"(title|artist)=(.*)", line, re.I)
            if m:
                out.setdefault(m[1].lower(), re.sub(r"\\(.)", r"\1", m[2]).strip())
        return out

    def _make_cover(self, path, key):
        res = {"cover": "", "back": "", "shade": 0.0, "title": "", "artist": ""}
        try:
            tags = None
            front, back = self._dir / f"{key}.cover.jpg", self._dir / f"{key}.back.png"
            if not (front.exists() and back.exists()):
                a, b = front.with_suffix(".part.jpg"), back.with_suffix(".part.png")
                tags = self._run(["-y", "-i", path, "-filter_complex",
                                  f"[0:v:0]split[a][b];[a]scale='min(1476,iw)':-2[front];"
                                  f"[b]scale={BACK}:{BACK}:force_original_aspect_ratio=increase,crop={BACK}:{BACK},format=rgb24,gblur=sigma={BLUR}:steps=3[back]",
                                  "-map", "[front]", "-frames:v", "1", "-q:v", "2", str(a),
                                  "-map", "[back]", "-frames:v", "1", str(b),
                                  "-map_metadata", "0", "-f", "ffmetadata", "-"], 20)
                if tags is not None and a.exists() and b.exists():
                    a.replace(front)
                    b.replace(back)
            if tags is None:                    # images déjà prêtes, ou fichier sans pochette : étiquettes seules
                tags = self._run(["-i", path, "-f", "ffmetadata", "-"], 20)
            res.update(self._tags((tags or b"").decode("utf-8", "replace")))
            if front.exists() and back.exists():
                img = QImage(str(back))
                line = img.copy(QRect(BACK // 4, BACK * 65 // 100, BACK // 2, BACK // 10)).scaled(1, 1)   # la bande où se pose le titre
                c = line.pixelColor(0, 0)
                light = 0.21 * c.red() + 0.72 * c.green() + 0.07 * c.blue()
                res.update(cover=QUrl.fromLocalFile(str(front)).toString(), back=QUrl.fromLocalFile(str(back)).toString(),
                           shade=max(0.0, 1 - BACK_LIGHT / light) if light else 0.0)
        except (OSError, RuntimeError):
            pass
        self._covers[key] = res
        try:
            self.coverReady.emit(path, res)
        except RuntimeError:                    # appli en train de fermer
            pass

    def shutdown(self):
        with self._cond:
            self._closed = True
            self._cond.notify_all()
            for p in self._procs:
                p.kill()
