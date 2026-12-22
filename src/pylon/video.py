"""Lecture vidéo : libVLC décode, l'image est dessinée dans un élément QML (VideoItem).

Les rappels ctypes doivent rester référencés tant que le lecteur existe.
"""
import ctypes
import os
import re

import vlc
from pathlib import Path
from PySide6.QtCore import Property, QObject, QRectF, QTimer, Qt, Signal, Slot
from PySide6.QtGui import QColor, QImage, QPainter
from PySide6.QtQuick import QQuickPaintedItem

# même signature que libVLC, mais avec un pointeur d'écriture pour la chroma
_FormatCb = ctypes.CFUNCTYPE(
    ctypes.c_uint, ctypes.POINTER(ctypes.c_void_p), ctypes.POINTER(ctypes.c_char),
    ctypes.POINTER(ctypes.c_uint), ctypes.POINTER(ctypes.c_uint),
    ctypes.POINTER(ctypes.c_uint), ctypes.POINTER(ctypes.c_uint))


class VideoItem(QQuickPaintedItem):
    """Dessine la dernière image décodée, centrée, en gardant le rapport largeur/hauteur."""

    frameReady = Signal()
    hasVideoChanged = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self._buf = None
        self._w = self._h = 0
        self._frame = None
        self.frames = 0
        self.frameReady.connect(self.update)

    # --- appelés depuis le fil de libVLC ---
    def setup(self, w, h):
        self._w, self._h = w, h
        self._buf = (ctypes.c_ubyte * (w * h * 4))()

    def lock(self, opaque, planes):
        planes[0] = ctypes.cast(self._buf, ctypes.c_void_p)

    def display(self, opaque, picture):
        # RV32 = octets B,G,R,A -> Format_RGB32 (little-endian)
        self._frame = QImage(self._buf, self._w, self._h, self._w * 4, QImage.Format_RGB32).copy()
        self.frames += 1
        self.frameReady.emit()

    def clear(self):
        self._frame = None
        self.update()

    def paint(self, painter: QPainter):
        w, h = self.width(), self.height()
        painter.fillRect(QRectF(0, 0, w, h), QColor("#000000"))
        f = self._frame
        if f is None or f.width() == 0:
            return
        s = min(w / f.width(), h / f.height())
        tw, th = f.width() * s, f.height() * s
        painter.setRenderHint(QPainter.SmoothPixmapTransform, True)
        painter.drawImage(QRectF((w - tw) / 2, (h - th) / 2, tw, th), f)


class Player(QObject):
    library = None      # pour retrouver les sous-titres associés
    style_args = []     # arguments libVLC (style des sous-titres, décodage, cache), recalculés par style_from
    settings = None
    """Lecteur exposé à QML : état, position, volume, ouverture de fichier."""

    changed = Signal()
    queueChanged = Signal()

    @staticmethod
    def style_from(d):
        """Arguments libVLC dérivés des réglages (couleur, police, contour, fond, marge, décodage, cache)."""
        def num(h, dflt):
            try:
                return int(str(h).lstrip("#"), 16)
            except ValueError:
                return dflt
        a = [f"--freetype-color={num(d['subColor'], 0xFFFFFF)}",
             f"--freetype-rel-fontsize={int(d['subSize'])}",
             f"--freetype-outline-color={num(d.get('subOutlineColor', '#000000'), 0)}",
             f"--freetype-outline-thickness={int(d.get('subOutline', 4))}",
             f"--freetype-background-opacity={int(round(float(d.get('subBg', 0)) * 2.55))}",
             "--freetype-background-color=0",
             f"--sub-margin={int(d.get('subOffset', 0))}"]
        if d.get("subFont"):
            a.append(f"--freetype-font={d['subFont']}")
        if d["subBold"]:
            a.append("--freetype-bold")
        a.append("--avcodec-hw=" + ("none" if d["hwdec"] == "none" else "any"))
        a.append(f"--network-caching={int(d['netCache'])}")
        a.append(f"--file-caching={int(d.get('fileCache', 300))}")
        a.append(f"--avcodec-threads={int(d.get('perfThreads', 0))}")
        a.append(f"--avcodec-skiploopfilter={int(d.get('perfLoop', 0))}")
        a.append("--drop-late-frames" if d.get("perfDrop", True) else "--no-drop-late-frames")
        if d.get("perfPriority"):
            a.append("--high-priority")
        return a

    def __init__(self):
        super().__init__()
        self._instance = vlc.Instance("--no-xlib", "--quiet", *Player.style_args)
        self._mp = self._instance.media_player_new()
        self._item = None
        self._refs = []
        self._volume = 70
        self._muted = False
        self._has_media = False
        self._closed = False
        self._audio_delay = 0   # ms
        self._sub_delay = 0     # ms
        self._rate = 1.0
        self._title = ""
        self._path = ""
        self._queue = []
        self._qi = -1
        self._qrev = 0
        self._ended_handled = True
        self._mp.audio_set_volume(self._volume)
        self._timer = QTimer(self)
        self._timer.setInterval(200)
        self._timer.timeout.connect(self._tick)
        self._timer.start()

    # --- branchement de l'élément vidéo ---
    def attach(self, item: VideoItem):
        self._item = item

        def fmt(opaque, chroma, width, height, pitches, lines):
            ctypes.memmove(ctypes.cast(chroma, ctypes.c_void_p).value, b"RV32", 4)
            w, h = width[0], height[0]
            pitches[0] = w * 4
            lines[0] = h
            item.setup(w, h)
            return 1

        fmt_cb = _FormatCb(fmt)
        fmt_vlc = vlc.CallbackDecorators.VideoFormatCb(ctypes.cast(fmt_cb, ctypes.c_void_p).value)
        lock_cb = vlc.CallbackDecorators.VideoLockCb(item.lock)
        unlock_cb = vlc.CallbackDecorators.VideoUnlockCb(lambda o, p, pl: None)
        display_cb = vlc.CallbackDecorators.VideoDisplayCb(item.display)
        cleanup_cb = vlc.CallbackDecorators.VideoCleanupCb(lambda o: None)
        self._refs = [fmt_cb, fmt_vlc, lock_cb, unlock_cb, display_cb, cleanup_cb]
        self._mp.video_set_callbacks(lock_cb, unlock_cb, display_cb, None)
        self._mp.video_set_format_callbacks(fmt_vlc, cleanup_cb)

    # --- actions ---
    def _tick(self):
        if not self._closed and self._has_media:
            ended = self._mp.get_state() == vlc.State.Ended
            if ended and not self._ended_handled:
                self._ended_handled = True
                if self._qi + 1 < len(self._queue):
                    self._play_index(self._qi + 1)
            elif not ended:
                self._ended_handled = False
        self.changed.emit()

    # --- file de lecture ---
    queueRev = Property(int, lambda self: self._qrev, notify=queueChanged)

    @Slot(result="QVariantList")
    def queueItems(self):
        return [[p, os.path.basename(p), i == self._qi] for i, p in enumerate(self._queue)]

    @Slot(int)
    def playIndex(self, i):
        if not self._closed and 0 <= i < len(self._queue):
            self._play_index(i)

    @Slot(int, int)
    def moveInQueue(self, a, b):
        n = len(self._queue)
        if not (0 <= a < n and 0 <= b < n) or a == b:
            return
        cur = self._queue[self._qi] if 0 <= self._qi < n else None
        self._queue.insert(b, self._queue.pop(a))
        if cur is not None:
            self._qi = self._queue.index(cur)
        self._qrev += 1
        self.queueChanged.emit()

    @Slot(int)
    def removeFromQueue(self, i):
        if not (0 <= i < len(self._queue)) or i == self._qi:
            return
        self._queue.pop(i)
        if i < self._qi:
            self._qi -= 1
        self._qrev += 1
        self.queueChanged.emit()

    def _play_index(self, i):
        self._qi = i
        self._qrev += 1
        self.queueChanged.emit()
        self._open_file(self._queue[i])

    @Slot("QVariantList", int)
    def playQueue(self, paths, index):
        if self._closed or not paths:
            return
        self._queue = [str(p) for p in paths]
        self._play_index(max(0, min(index, len(self._queue) - 1)))

    @Slot()
    def next(self):
        if self._closed:
            return
        if self._qi + 1 < len(self._queue):
            self._play_index(self._qi + 1)
        else:
            self.seekBy(10000)

    @Slot()
    def previous(self):
        if self._closed:
            return
        if self._has_media and self._mp.get_time() > 3000 or self._qi <= 0:
            self._mp.set_time(0)
            self.changed.emit()
        else:
            self._play_index(self._qi - 1)

    @Slot()
    def stop(self):
        if self._closed:
            return
        self._mp.stop()
        self._has_media = False
        self._path = self._title = ""
        if self._item:
            self._item.clear()
        self.changed.emit()

    @Slot(str)
    def open(self, path):
        if self._closed:
            return
        self._queue = [path]
        self._qi = 0
        self._qrev += 1
        self.queueChanged.emit()
        self._open_file(path)

    @Slot(str, result=int)
    def loadM3u(self, path):
        """Charge une liste .m3u/.m3u8 dans la file ; renvoie le nombre d'éléments."""
        if path.startswith("file:///"):
            path = path[8:] if len(path) > 9 and path[9] == ":" else path[7:]
        try:
            txt = Path(path).read_text(encoding="utf-8-sig", errors="replace")
        except OSError:
            return 0
        base = Path(path).parent
        items = []
        for ln in txt.splitlines():
            ln = ln.strip()
            if not ln or ln.startswith("#"):
                continue
            if "://" in ln or Path(ln).is_absolute():
                items.append(ln)
            else:
                items.append(str(base / ln))
        if items:
            self.playQueue(items, 0)
        return len(items)

    def _open_file(self, path):
        if path.startswith("file:///"):
            path = path[8:] if len(path) > 9 and path[9] == ":" else path[7:]
        media = self._instance.media_new(path)
        srt = Player.library.subtitle_for(path) if Player.library else ""
        if srt:
            media.slaves_add(vlc.MediaSlaveType.subtitle, 4, Path(srt).as_uri())
        self._mp.set_media(media)
        self._path = path
        self._title = path.replace("\\", "/").rsplit("/", 1)[-1]
        self._has_media = True
        self._audio_delay = self._sub_delay = 0
        self._rate = 1.0
        self._mp.play()
        self._mp.audio_set_volume(0 if self._muted else self._volume)
        self.changed.emit()

    @Slot()
    def restyle(self):
        """Applique le nouveau style de sous-titres : libVLC ne le permet qu'à la création de l'instance,
        on la recrée donc et on reprend la lecture au même endroit (coupure d'environ une seconde)."""
        if self._closed or Player.settings is None or not self._item:
            return
        Player.style_args = Player.style_from(Player.settings.data)
        t = self._mp.get_time() if self._has_media else 0
        was_playing = self._mp.get_state() == vlc.State.Playing
        spu, aud = self._mp.video_get_spu(), self._mp.audio_get_track()
        path, ad, sd, rate = self._path, self._audio_delay, self._sub_delay, self._rate
        self._mp.stop()
        self._mp.video_set_callbacks(None, None, None, None)
        self._mp.release()
        self._instance.release()
        self._instance = vlc.Instance("--no-xlib", "--quiet", *Player.style_args)
        self._mp = self._instance.media_player_new()
        self.attach(self._item)
        if not self._has_media:
            return
        self._open_file(path)
        self._audio_delay, self._sub_delay, self._rate = ad, sd, rate
        QTimer.singleShot(900, lambda: self._restore(t, spu, aud, was_playing))

    def _restore(self, t, spu, aud, was_playing):
        if self._closed:
            return
        self._mp.set_time(t)
        if spu >= 0:
            self._mp.video_set_spu(spu)
        if aud >= 0:
            self._mp.audio_set_track(aud)
        self._mp.audio_set_delay(self._audio_delay * 1000)
        self._mp.video_set_spu_delay(self._sub_delay * 1000)
        self._mp.set_rate(self._rate)
        if not was_playing:
            self._mp.set_pause(1)

    @Slot()
    def toggle(self):
        if self._closed:
            return
        if not self._has_media:
            return
        if self._mp.get_state() == vlc.State.Ended:
            self._mp.stop()
            self._mp.play()
        else:
            self._mp.pause()
        self.changed.emit()

    @Slot(float)
    def seek(self, fraction):
        if self._closed:
            return
        if self._has_media:
            if self._mp.get_state() in (vlc.State.Ended, vlc.State.Stopped):
                self._mp.play()
            self._mp.set_position(max(0.0, min(1.0, fraction)))
            self.changed.emit()

    @Slot(int)
    def seekBy(self, ms):
        if self._closed:
            return
        if self._has_media:
            self._mp.set_time(max(0, self._mp.get_time() + ms))
            self.changed.emit()

    @Slot(float)
    def setVolume(self, fraction):
        if self._closed:
            return
        self._volume = int(round(max(0.0, min(2.0, fraction)) * 100))   # 0 à 200 %, comme VLC
        self._muted = False
        self._mp.audio_set_volume(self._volume)
        self.changed.emit()

    @Slot(str)
    def setAspect(self, ratio):
        """Format d'image forcé (« 16:9 », « 4:3 »…) ; chaîne vide = celui de la vidéo."""
        if not self._closed:
            self._mp.video_set_aspect_ratio(ratio or None)

    @Slot()
    def toggleMute(self):
        if self._closed:
            return
        self._muted = not self._muted
        self._mp.audio_set_volume(0 if self._muted else self._volume)
        self.changed.emit()

    # --- pistes, délais, vitesse ---
    @staticmethod
    def _tracks(desc, current):
        out = []
        for tid, name in (desc or []):
            label = name.decode("utf-8", "replace") if isinstance(name, bytes) else str(name)
            out.append({"id": int(tid), "name": label, "current": int(tid) == current})
        return out

    @Slot(result="QVariantList")
    def audioTracks(self):
        if self._closed:
            return []
        return self._tracks(self._mp.audio_get_track_description(), self._mp.audio_get_track())

    @Slot(result="QVariantList")
    def subtitleTracks(self):
        if self._closed:
            return []
        return self._tracks(self._mp.video_get_spu_description(), self._mp.video_get_spu())

    @Slot(result=str)
    def nextFrame(self):
        """Image suivante (touche E, comme dans VLC) : met en pause puis avance d'une image."""
        if self._closed or not self._has_media:
            return ""
        if self._mp.get_state() == vlc.State.Playing:
            self._mp.set_pause(1)
        self._mp.next_frame()
        self.changed.emit()
        return "Next frame"

    @Slot(str, result=str)
    def cycleTrack(self, kind):
        """Piste suivante (V : sous-titres, B : audio, comme dans VLC) ; renvoie son nom."""
        if self._closed:
            return ""
        tracks = self.subtitleTracks() if kind == "subs" else self.audioTracks()
        if not tracks:
            return ""
        cur = next((i for i, t in enumerate(tracks) if t["current"]), -1)
        t = tracks[(cur + 1) % len(tracks)]
        if kind == "subs":
            self._mp.video_set_spu(t["id"])
        else:
            self._mp.audio_set_track(t["id"])
        return t["name"]

    @Slot(int)
    def setAudioTrack(self, tid):
        if not self._closed:
            self._mp.audio_set_track(tid)

    @Slot(int)
    def setSubtitleTrack(self, tid):
        if not self._closed:
            self._mp.video_set_spu(tid)

    @Slot(str, result=bool)
    def addSubtitleFile(self, path):
        if self._closed or not self._has_media:
            return False
        if path.startswith("file:///"):
            path = path[8:] if len(path) > 9 and path[9] == ":" else path[7:]
        ok = (self._mp.add_slave(vlc.MediaSlaveType.subtitle, "file:///" + path.replace("\\", "/").lstrip("/"), True) == 0)
        return ok

    @Slot(int)
    def setAudioDelayMs(self, ms):
        if not self._closed:
            self._audio_delay = int(ms)
            self._mp.audio_set_delay(self._audio_delay * 1000)
            self.changed.emit()

    @Slot(int)
    def setSubtitleDelayMs(self, ms):
        if not self._closed:
            self._sub_delay = int(ms)
            self._mp.video_set_spu_delay(self._sub_delay * 1000)
            self.changed.emit()

    @Slot(result="QVariantList")
    def subtitleCues(self):
        """Lignes du fichier .srt associé (ou de même nom à côté de la vidéo) : [début s, fin s, texte]."""
        srt = ""
        if Player.library and self._path:
            srt = Player.library.subtitle_for(self._path)
        if not srt and self._path:
            base = Path(self._path).with_suffix("")
            for ext in (".srt", ".SRT"):
                if os.path.exists(str(base) + ext):
                    srt = str(base) + ext
                    break
        if not srt:
            return []
        try:
            raw = Path(srt).read_text(encoding="utf-8-sig", errors="replace")
        except OSError:
            return []
        cues = []
        pat = re.compile(r"(\d+):(\d+):(\d+)[,.](\d+)\s*-->\s*(\d+):(\d+):(\d+)[,.](\d+)")
        for block in re.split(r"\r?\n\r?\n", raw):
            lines = [l for l in block.splitlines() if l.strip()]
            for i, l in enumerate(lines):
                m = pat.search(l)
                if m:
                    g = [int(x) for x in m.groups()]
                    cues.append([g[0] * 3600 + g[1] * 60 + g[2] + g[3] / 1000,
                                 g[4] * 3600 + g[5] * 60 + g[6] + g[7] / 1000,
                                 " ".join(lines[i + 1:])])
                    break
        return cues

    @Slot(int)
    def shiftAudioDelay(self, ms):
        if self._closed:
            return
        self._audio_delay = 0 if ms == 0 else self._audio_delay + ms
        self._mp.audio_set_delay(self._audio_delay * 1000)
        self.changed.emit()

    @Slot(int)
    def shiftSubtitleDelay(self, ms):
        if self._closed:
            return
        self._sub_delay = 0 if ms == 0 else self._sub_delay + ms
        self._mp.video_set_spu_delay(self._sub_delay * 1000)
        self.changed.emit()

    @Slot(float)
    def setRate(self, rate):
        if self._closed:
            return
        self._rate = rate
        self._mp.set_rate(rate)
        self.changed.emit()

    def shutdown(self):
        """Arrête libVLC avant la sortie de Python (sinon plantage à la fermeture)."""
        self._closed = True
        self._timer.stop()
        self._mp.stop()
        self._mp.video_set_callbacks(None, None, None, None)
        self._mp.release()
        self._instance.release()

    # --- propriétés lues par QML ---
    def _get_playing(self):
        return not self._closed and self._mp.get_state() == vlc.State.Playing

    def _get_position(self):
        return max(0.0, self._mp.get_position()) if self._has_media and not self._closed else 0.0

    def _get_duration(self):
        return max(0, self._mp.get_length()) / 1000.0 if self._has_media and not self._closed else 0.0

    def _get_volume(self):
        return 0.0 if self._muted else self._volume / 100.0

    playing = Property(bool, _get_playing, notify=changed)
    position = Property(float, _get_position, notify=changed)
    duration = Property(float, _get_duration, notify=changed)
    volume = Property(float, _get_volume, notify=changed)
    hasMedia = Property(bool, lambda self: self._has_media, notify=changed)
    path = Property(str, lambda self: self._path, notify=changed)
    title = Property(str, lambda self: self._title, notify=changed)
    audioDelay = Property(int, lambda self: self._audio_delay, notify=changed)
    subtitleDelay = Property(int, lambda self: self._sub_delay, notify=changed)
    rate = Property(float, lambda self: self._rate, notify=changed)
    state = Property(str, lambda self: "closed" if self._closed else str(self._mp.get_state()), notify=changed)
