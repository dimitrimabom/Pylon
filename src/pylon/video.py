"""Lecture vidéo : libVLC décode, l'image est dessinée dans un élément QML (VideoItem).

Les rappels ctypes doivent rester référencés tant que le lecteur existe.
"""
import ctypes
import hashlib
import math
import os
import random
import re
import shlex
import struct
import wave

import vlc
from pathlib import Path
from PySide6.QtCore import Property, QLocale, QObject, QRectF, QStandardPaths, QTimer, Qt, Signal, Slot
from PySide6.QtGui import QColor, QImage, QPainter
from PySide6.QtQuick import QQuickPaintedItem

from i18n import tr
from library import AUDIO_EXT, data_dir, media_path
from net import parse_m3u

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

    @Slot(str, result=str)
    def snapshot(self, title):
        """Enregistre l'image affichée dans Images/Pylon ; renvoie le dossier, ou rien si c'est impossible."""
        f = self._frame
        if f is None or f.width() == 0:
            return ""
        folder = Path(QStandardPaths.writableLocation(QStandardPaths.PicturesLocation)) / "Pylon"
        name = re.sub(r'[\\/:*?"<>|]', "_", title).strip() or "Pylon"
        try:
            folder.mkdir(parents=True, exist_ok=True)
        except OSError:
            return ""
        n = 1
        while (folder / f"{name} {n}.png").exists():
            n += 1
        return str(folder) if f.save(str(folder / f"{name} {n}.png")) else ""

    def clear(self):
        self._frame = None
        self.update()

    geoChanged = Signal()

    # --- géométrie de l'image : faite ici, donc immédiate et sans relancer libVLC ---
    def _geo(name, kind, default, geoChanged=geoChanged):
        key = "_g_" + name

        def get(self):
            return getattr(self, key, default)

        def put(self, v):
            if get(self) != v:
                setattr(self, key, v)
                self.geoChanged.emit()
                self.update()
        return Property(kind, get, put, notify=geoChanged)

    flip = _geo("flip", int, 0)                 # 0 aucun, 1 horizontal, 2 vertical
    turn = _geo("turn", float, 0.0)             # degrés
    zoomBy = _geo("zoomBy", float, 1.0)         # 1 = image entière dans la fenêtre
    ratio = _geo("ratio", float, 0.0)           # format forcé ; 0 = celui de la vidéo
    cropRatio = _geo("cropRatio", float, 0.0)   # recadrage au centre ; 0 = aucun
    edges = _geo("edges", "QVariantList", [0, 0, 0, 0])   # pixels retirés : haut, bas, gauche, droite

    def layout(self, w, h, fw, fh):
        """Partie de l'image à montrer, et taille à laquelle la dessiner dans w x h."""
        top, bottom, left, right = (max(0.0, float(v)) for v in (list(self.edges) + [0] * 4)[:4])
        src = QRectF(left, top, max(1.0, fw - left - right), max(1.0, fh - top - bottom))
        stretch = (self.ratio * fh / fw) if self.ratio > 0 else 1.0     # pixels élargis par le format forcé
        if self.cropRatio > 0:
            r = self.cropRatio / stretch
            if src.width() / src.height() > r:
                n = src.height() * r
                src = QRectF(src.center().x() - n / 2, src.y(), n, src.height())
            else:
                n = src.width() / r
                src = QRectF(src.x(), src.center().y() - n / 2, src.width(), n)
        dw, dh = src.width() * stretch, src.height()
        a = math.radians(self.turn)
        bw = abs(dw * math.cos(a)) + abs(dh * math.sin(a))
        bh = abs(dw * math.sin(a)) + abs(dh * math.cos(a))
        k = min(w / bw, h / bh) * self.zoomBy
        return src, dw * k, dh * k

    def paint(self, painter: QPainter):
        w, h = self.width(), self.height()
        painter.fillRect(QRectF(0, 0, w, h), QColor("#000000"))
        f = self._frame
        if f is None or f.width() == 0:
            return
        src, tw, th = self.layout(w, h, f.width(), f.height())
        painter.setRenderHint(QPainter.SmoothPixmapTransform, True)
        painter.setClipRect(QRectF(0, 0, w, h))
        painter.translate(w / 2, h / 2)
        painter.rotate(self.turn)
        painter.scale(-1 if self.flip == 1 else 1, -1 if self.flip == 2 else 1)
        painter.drawImage(QRectF(-tw / 2, -th / 2, tw, th), f, src)


# effets audio de libVLC : clé de l'interface -> (option, facteur)
AUDIO_FX = {
    "compressor": ("cmpOn", {"c1": ("compressor-rms-peak", 1), "c2": ("compressor-attack", 1), "c3": ("compressor-release", 1), "c4": ("compressor-threshold", 1),
                             "c5": ("compressor-ratio", 1), "c6": ("compressor-knee", 1), "c7": ("compressor-makeup-gain", 1)}),
    "spatializer": ("spaOn", {"p0": ("spatializer-roomsize", .1), "p1": ("spatializer-width", .1), "p2": ("spatializer-wet", .1), "p3": ("spatializer-dry", .1), "p4": ("spatializer-damp", .1)}),
    "stereo_widen": ("widOn", {"w1": ("stereowiden-delay", 1), "w2": ("stereowiden-feedback", 1), "w3": ("stereowiden-crossfeed", 1), "w4": ("stereowiden-dry-mix", 1)}),
}
LANGS = {"english": "en", "anglais": "en", "french": "fr", "français": "fr", "francais": "fr", "german": "de", "deutsch": "de", "allemand": "de", "spanish": "es",
         "español": "es", "espagnol": "es", "italian": "it", "italien": "it", "japanese": "ja", "japonais": "ja", "portuguese": "pt", "portugais": "pt", "chinese": "zh",
         "chinois": "zh", "korean": "ko", "coréen": "ko", "russian": "ru", "russe": "ru", "arabic": "ar", "arabe": "ar", "dutch": "nl", "hindi": "hi", "turkish": "tr", "polish": "pl"}
CUE_TIME = re.compile(r"(\d+):(\d+):(\d+)[,.](\d+)\s*-->\s*(\d+):(\d+):(\d+)[,.](\d+)")


def parse_srt(path):
    """Répliques d'un fichier .srt : [début s, fin s, texte sur plusieurs lignes]."""
    try:
        raw = Path(path).read_text(encoding="utf-8-sig", errors="replace")
    except OSError:
        return []
    cues = []
    for block in re.split(r"\r?\n\r?\n", raw):
        lines = [ln for ln in block.splitlines() if ln.strip()]
        for i, ln in enumerate(lines):
            m = CUE_TIME.search(ln)
            if m:
                g = [int(x) for x in m.groups()]
                cues.append([g[0] * 3600 + g[1] * 60 + g[2] + g[3] / 1000, g[4] * 3600 + g[5] * 60 + g[6] + g[7] / 1000, "\n".join(lines[i + 1:])])
                break
    return cues


def retime(cues, speed, factor):
    """Répliques accélérées (speed) et dont la durée est multipliée (factor ; 0 = durée d'origine)."""
    out = []
    for i, (a, b, t) in enumerate(cues):
        end = a + (b - a) * (factor if factor > 0 else 1)
        if i + 1 < len(cues):
            end = min(end, max(b, cues[i + 1][0]))       # ne déborde pas sur la réplique suivante
        out.append([a / speed, end / speed, t])
    return out


def write_srt(path, cues):
    def ts(v):
        ms = max(0, round(v * 1000))
        return f"{ms // 3600000:02}:{ms // 60000 % 60:02}:{ms // 1000 % 60:02},{ms % 1000:03}"
    Path(path).write_text("\n".join(f"{i}\n{ts(a)} --> {ts(b)}\n{t}\n" for i, (a, b, t) in enumerate(cues, 1)), encoding="utf-8")


class Player(QObject):
    library = None      # pour retrouver les sous-titres associés
    style_args = []     # arguments libVLC (style des sous-titres, décodage, cache), recalculés par style_from
    settings = None
    """Lecteur exposé à QML : état, position, volume, ouverture de fichier."""

    changed = Signal()
    queueChanged = Signal()
    finished = Signal()         # la file est arrivée au bout
    message = Signal(str)       # texte à montrer à l'écran (fichier illisible…)

    @staticmethod
    def style_from(d):
        """Arguments libVLC dérivés des réglages (couleur, police, contour, fond, marge, décodage, cache)."""
        def num(h, dflt):
            try:
                return int(str(h).lstrip("#"), 16)
            except ValueError:
                return dflt
        a = [f"--freetype-color={num(d['subColor'], 0xFFFFFF)}",
             f"--freetype-rel-fontsize={int(d['subSize'])}" if d.get("subUnit") != "px" else f"--freetype-fontsize={int(d.get('subPixels', 48))}",
             f"--freetype-opacity={round(float(d.get('subOpacity', 100)) * 2.55)}",
             "--freetype-shadow-opacity=" + ("128" if d.get("subShadow", True) else "0"),
             f"--freetype-outline-color={num(d.get('subOutlineColor', '#000000'), 0)}",
             f"--freetype-outline-thickness={int(d.get('subOutline', 4))}",
             f"--freetype-background-opacity={int(round(float(d.get('subBg', 0)) * 2.55))}",
             "--freetype-background-color=0",
             f"--sub-margin={int(d.get('subOffset', 0))}"]
        if d.get("subFont"):
            a.append(f"--freetype-font={d['subFont']}")
        if d["subBold"]:
            a.append("--freetype-bold")
        a.append("--avcodec-hw=" + (d["hwdec"] if d["hwdec"] in ("none", "d3d11va", "dxva2") else "any"))
        a.append(f"--network-caching={int(d['netCache'])}")
        a.append(f"--file-caching={int(d.get('fileCache', 300))}")
        a.append(f"--avcodec-threads={int(d.get('perfThreads', 0))}")
        a.append(f"--avcodec-skiploopfilter={int(d.get('perfLoop', 0))}")
        a.append("--drop-late-frames" if d.get("perfDrop", True) else "--no-drop-late-frames")
        # ce qui suit n'est donné à libVLC que si l'utilisateur l'a changé
        def when(key, dflt, fmt):
            if d.get(key, dflt) != dflt:
                a.append(fmt.format(d[key]))
        when("discCache", 300, "--disc-caching={}")
        when("liveCache", 300, "--live-caching={}")
        when("proxy", "", "--http-proxy={}")
        when("proxyPassword", "", "--http-proxy-pwd={}")
        when("systemTrust", True, "--no-gnutls-system-trust")
        when("cipher", "NORMAL", "--gnutls-priorities={}")
        when("maxQuality", -1, "--preferred-resolution={}")
        when("precise", True, "--input-fast-seek")
        when("videoOn", True, "--no-video")
        when("audioOn", True, "--no-audio")
        when("deint", -1, "--deinterlace={}")
        when("deintMode", "auto", "--deinterlace-mode={}")
        when("gainMode", "none", "--audio-replay-gain-mode={}")
        when("gainPreamp", 0.0, "--audio-replay-gain-preamp={}")
        when("subEncoding", "", "--subsdec-encoding={}")
        when("subAuto", True, "--no-sub-autodetect-file")
        when("subFuzzy", 3, "--sub-autodetect-fuzzy={}")
        when("clockSync", -1, "--clock-synchro={}")
        when("clockJitter", 5000, "--clock-jitter={}")
        when("clockAverage", 40, "--cr-average={}")
        when("stats", True, "--no-stats")
        if d.get("log"):
            a += ["--file-logging", f"--logfile={d.get('logFile') or data_dir() / 'pylon.log'}", f"--log-verbose={int(d.get('logLevel', 0))}", f"--logmode={d.get('logFormat', 'text')}"]
        fx = d.get("fx") or {}
        on = [name for name, (flag, _) in AUDIO_FX.items() if fx.get(flag)]
        extra = []
        if d.get("normOn"):
            extra.append("normvol")
            a.append(f"--norm-max-level={float(d.get('normLevel', 1.6)):g}")
        if d.get("spatialOn"):
            room = d.get("spatialMode") == "room"
            if not (room and "spatializer" in on):
                extra.append("spatializer" if room else "headphone")
        if on or extra:
            a.append("--audio-filter=" + ":".join(extra + on))
            for name in on:
                a += [f"--{opt}={float(fx[k]) * mul:g}" for k, (opt, mul) in AUDIO_FX[name][1].items() if k in fx]
        a += Player.picture_args({**fx, "_postproc": d.get("postproc", 0)})
        if d.get("eq2pass"):
            a.append("--equalizer-2pass")
        if not d.get("subFormat", True):
            a.append("--no-subsdec-formatted")
        if d.get("cmdline", "").strip():
            a += Player.split_line(d["cmdline"])
        return a

    @staticmethod
    def split_line(line):
        try:
            return shlex.split(line.replace("\\", "\\\\"))
        except ValueError:                      # guillemet pas refermé
            return line.split()

    def _engine(self):
        """Instance de libVLC ; elle refuse de démarrer si une option écrite à la main est inconnue : on s'en passe alors et on le dit."""
        i = vlc.Instance("--no-xlib", "--quiet", *self._args)
        if i is None:
            mine = Player.split_line(Player.settings.data.get("cmdline", "")) if Player.settings else []
            i = vlc.Instance("--no-xlib", "--quiet", *[x for x in self._args if x not in mine])
            QTimer.singleShot(0, lambda: self.message.emit(tr("Pylon", "Additional command line options not understood: ignored")))
        return i

    @staticmethod
    def picture_args(fx):
        """Filtres d'image que libVLC charge à la création de l'instance. Les cinq premiers réglages d'image sont en direct (applyPicture)."""
        def rgb(key):
            try:
                return int(str(fx.get(key, "#FF0000")).lstrip("#"), 16) & 0xFFFFFF
            except ValueError:
                return 0xFF0000
        names, a = [], []
        if fx.get("_postproc"):
            names.append("postproc")
            a.append(f"--postproc-q={int(fx['_postproc'])}")

        def use(name, *opts):
            names.append(name)
            a.extend("--" + o for o in opts)
        if fx.get("ban", 4) > 4:
            use("gradfun", f"gradfun-radius={int(fx['ban'])}")
        if fx.get("sha", 0) > 0:
            use("sharpen", f"sharpen-sigma={fx['sha']:g}")
        if fx.get("extOn"):
            use("extract", f"extract-component={rgb('extColor')}")
        if fx.get("thrOn"):
            use("colorthres", f"colorthres-color={rgb('thrColor')}", f"colorthres-saturationthres={int(fx.get('tsa', 51))}", f"colorthres-similaritythres={int(fx.get('tsi', 51))}")
        if fx.get("posOn"):
            use("posterize")
        if fx.get("graOn"):
            use("gradient", f"gradient-mode={fx.get('graMode', 'gradient')}", f"gradient-type={1 if fx.get('graColor') else 0}",
                "gradient-cartoon" if fx.get("graCartoon") else "no-gradient-cartoon")
        if fx.get("sep", 0) > 0:
            use("sepia", f"sepia-intensity={int(fx['sep'] * 85)}")
        if fx.get("negOn"):
            use("invert")
        if fx.get("gra", 0) > 0:
            use("grain", f"grain-variance={fx['gra']:g}")
        return (["--video-filter=" + ":".join(names)] if names else []) + a

    @staticmethod
    def args_for(path):
        """Arguments de l'instance pour ce média : le visualiseur n'existe que pour la musique."""
        vis = Player.settings.data.get("visualizer", "") if Player.settings else ""
        if vis and os.path.splitext(path)[1].lower() in AUDIO_EXT:
            return Player.style_args + ["--audio-visual=visual", f"--effect-list={vis}", "--effect-width=1280", "--effect-height=720"]
        return list(Player.style_args)

    def __init__(self):
        super().__init__()
        self._args = list(Player.style_args)
        self._instance = self._engine()
        self._mp = self._instance.media_player_new()
        self._item = None
        self._repeat = self._one = self._shuffle = False
        self._order = []        # ordre de la file avant le mélange
        self._durs = {}         # durée des fichiers de la file, en secondes (0 = illisible)
        self._probing = []      # médias en cours d'analyse
        self._sub_speed, self._sub_factor = 1.0, 0.0
        self._test = None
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
        self._was_read = False  # le média en cours a réellement été lu
        self._extra_subs = []   # sous-titres ajoutés à la main sur le média en cours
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

    @staticmethod
    def engineVersion():
        v = vlc.libvlc_get_version()
        return (v.decode() if isinstance(v, bytes) else str(v)).split(" ")[0]

    # --- actions ---
    def _tick(self):
        if not self._closed and self._has_media:
            state = self._mp.get_state()
            over = state in (vlc.State.Ended, vlc.State.Error)
            if self._mp.get_length() > 0 or self._mp.get_time() > 0:
                if not self._was_read:
                    self._was_read = True
                    self._started()
            if over and not self._ended_handled:
                self._ended_handled = True
                # un fichier absent ou abîmé finit en « Ended », pas en « Error » : on le reconnaît
                # à ce qu'il n'a jamais eu ni durée ni avancée
                if state == vlc.State.Error or not self._was_read:
                    self.message.emit(tr("Pylon", "Can't play %1").replace("%1", self._title))
                if self._one and self._was_read:
                    self._play_index(self._qi)
                elif Player.settings and Player.settings.data.get("stopAfter") and self._was_read:
                    pass
                elif self._qi + 1 < len(self._queue):
                    self._play_index(self._qi + 1)
                elif self._repeat and self._queue and self._was_read:
                    self._play_index(0)
                else:
                    self.finished.emit()
            elif not over:
                self._ended_handled = False
        self._probe_step()
        self.changed.emit()

    # --- file de lecture ---
    queueRev = Property(int, lambda self: self._qrev, notify=queueChanged)

    @Slot(result="QVariantList")
    def queueItems(self):
        """[chemin, nom, en cours, durée s (0 = inconnue)]"""
        for p in self._queue[:500]:
            if p not in self._durs and "://" not in p and os.path.exists(p) and all(q != p for q, _ in self._probing):
                m = self._instance.media_new(p)
                m.parse_with_options(vlc.MediaParseFlag.local, 5000)
                self._probing.append((p, m))
        return [[p, os.path.basename(p), i == self._qi, self._durs.get(p, 0)] for i, p in enumerate(self._queue)]

    def _probe_step(self):
        left = []
        for p, m in self._probing:
            if m.get_parsed_status() in (None, 0):
                left.append((p, m))
            else:
                self._durs[p] = max(0, m.get_duration()) / 1000
                m.release()
        if len(left) != len(self._probing):
            self._probing = left
            self._touch_queue()

    def _touch_queue(self):
        self._qrev += 1
        self.queueChanged.emit()

    @Slot()
    def reverseQueue(self):
        self._queue.reverse()
        self._qi = len(self._queue) - 1 - self._qi if self._qi >= 0 else -1
        self._touch_queue()

    @Slot(str)
    def setRepeat(self, mode):
        """off, all (toute la file) ou one (le fichier en cours)."""
        self._repeat, self._one = mode == "all", mode == "one"
        self._touch_queue()

    @Slot()
    def toggleRepeat(self):
        self._repeat, self._one = not (self._repeat or self._one), False
        self._touch_queue()

    @Slot()
    def toggleShuffle(self):
        """Mélange ce qui suit le fichier en cours ; une deuxième fois, l'ordre d'avant revient."""
        cur = self._queue[self._qi] if 0 <= self._qi < len(self._queue) else None
        if not self._shuffle:
            self._order = list(self._queue)
            rest = [p for i, p in enumerate(self._queue) if i != self._qi]
            random.shuffle(rest)
            self._queue = ([cur] if cur is not None else []) + rest
        else:
            left = list(self._queue)        # la file a pu changer entre-temps
            back = []
            for p in self._order:
                if p in left:
                    left.remove(p)
                    back.append(p)
            self._queue = back + left
        self._shuffle = not self._shuffle
        self._qi = self._queue.index(cur) if cur is not None else -1
        self._touch_queue()

    @Slot("QVariantList")
    def addToQueue(self, paths):
        paths = [media_path(p) for p in paths]
        if self._closed or not paths:
            return
        if not self._queue:
            self.playQueue(paths, 0)
            return
        self._queue += paths
        self._touch_queue()

    @Slot()
    def removeLast(self):
        for i in range(len(self._queue) - 1, -1, -1):
            if i != self._qi:
                self.removeFromQueue(i)
                return

    @Slot(int)
    def playIndex(self, i):
        if not self._closed and 0 <= i < len(self._queue):
            self._play_index(i)

    @Slot(int, int)
    def moveInQueue(self, a, b):
        n = len(self._queue)
        if not (0 <= a < n and 0 <= b < n) or a == b:
            return
        self._queue.insert(b, self._queue.pop(a))
        # on suit la position, pas le nom : un même fichier peut être plusieurs fois dans la file
        if self._qi == a:
            self._qi = b
        elif a < self._qi <= b:
            self._qi -= 1
        elif b <= self._qi < a:
            self._qi += 1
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
        self._queue = [media_path(p) for p in paths]
        self._shuffle = False
        index = max(0, min(index, len(self._queue) - 1))
        if Player.settings and Player.settings.data.get("shuffle") and len(self._queue) > 1:
            self._qi = index
            self.toggleShuffle()
            index = self._qi
        self._play_index(index)

    @Slot()
    def next(self):
        if self._closed:
            return
        if self._qi + 1 < len(self._queue):
            self._play_index(self._qi + 1)
        elif self._repeat and len(self._queue) > 1:
            self._play_index(0)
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
        path = media_path(path)
        self._queue = [path]
        self._qi = 0
        self._qrev += 1
        self.queueChanged.emit()
        self._open_file(path)

    @Slot(str, result=int)
    def loadM3u(self, path):
        """Charge une liste .m3u/.m3u8 dans la file ; renvoie le nombre d'éléments."""
        path = media_path(path)
        try:
            txt = Path(path).read_text(encoding="utf-8-sig", errors="replace")
        except OSError:
            return 0
        items = [p for p, _ in parse_m3u(txt, Path(path).parent)]
        if items:
            self.playQueue(items, 0)
        return len(items)

    def _open_file(self, path, extra_subs=(), again=False):
        path = media_path(path)
        if self._args != self.args_for(path):
            self._rebuild(path)
        if not again:
            self._sub_speed, self._sub_factor = 1.0, 0.0
        media = self._instance.media_new(path)
        d = Player.settings.data if Player.settings else {}
        for key, opt in (("audLang", "audio-language"), ("subLang", "sub-language")):
            v = str(d.get(key, "")).strip().lower()
            if key == "subLang" and not v:
                v = QLocale.system().name()[:2]     # « System language »
            if v:
                media.add_option(f":{opt}={LANGS.get(v, v)}")
        self._extra_subs = list(extra_subs)
        mine = Player.library.subtitles_for(path) if Player.library else []
        if mine:                       # l'utilisateur a choisi : libVLC n'ajoute pas les autres fichiers de même nom
            media.add_option(":no-sub-autodetect-file")
        self._slaves = mine + [s for s in self._extra_subs if s not in mine]
        for sub in self._slaves:
            media.slaves_add(vlc.MediaSlaveType.subtitle, 4, Path(self._retimed(sub)).as_uri())
        self._was_read = False
        self._again = again
        self._ended_handled = False     # un échec immédiat doit être vu même si aucun passage n'a eu lieu entre-temps
        self._mp.set_media(media)
        self._path = path
        self._title = path.replace("\\", "/").rsplit("/", 1)[-1]
        self._has_media = True
        self._audio_delay = self._sub_delay = 0
        self._rate = 1.0
        self._mp.play()
        self._mp.audio_set_volume(0 if self._muted else self._volume)
        self.changed.emit()

    def _started(self):
        """Le média vient de démarrer : ce que libVLC n'accepte qu'à ce moment-là."""
        d = Player.settings.data if Player.settings else {}
        if d.get("audioDevice"):
            self._mp.audio_output_device_set(None, d["audioDevice"])
        self.setStereo(int(d.get("stereo", 1)))
        self.applyEqualizer()
        self.applyPicture()
        if not self._again:
            self.pickDefault("audio")
            self.pickDefault("subs")
            if not d.get("subsOn", True):
                self.setSubtitleTrack(-1)

    @Slot(str)
    def pickDefault(self, kind):
        """Numéro de piste choisi dans le panneau (1 = la première) ; vide = le choix de libVLC."""
        v = str(Player.settings.data.get("audTrack" if kind == "audio" else "subTrack", "")) if Player.settings else ""
        if self._closed or not v.isdigit():
            return
        ids = [t["id"] for t in (self.audioTracks() if kind == "audio" else self.subtitleTracks()) if t["id"] >= 0]
        n = int(v)
        if n == 0 or n <= len(ids):
            (self.setAudioTrack if kind == "audio" else self.setSubtitleTrack)(-1 if n == 0 else ids[n - 1])

    @Slot(bool)
    def showSubtitles(self, on):
        if self._closed or not self._has_media:
            return
        ids = [t["id"] for t in self.subtitleTracks() if t["id"] >= 0]
        self.setSubtitleTrack(ids[0] if on and ids else -1)
        if on:
            self.pickDefault("subs")

    def _rebuild(self, path):
        for _, m in self._probing:
            m.release()
        self._probing = []
        self._mp.stop()
        self._mp.video_set_callbacks(None, None, None, None)
        self._mp.release()
        self._instance.release()
        self._args = self.args_for(path)
        self._instance = self._engine()
        self._mp = self._instance.media_player_new()
        self.attach(self._item)

    @Slot()
    def restyle(self):
        """Applique les options que libVLC ne prend qu'à la création de l'instance (style des sous-titres, effets audio) :
        on la recrée donc et on reprend la lecture au même endroit (coupure d'environ une seconde)."""
        if self._closed or Player.settings is None or not self._item:
            return
        Player.style_args = Player.style_from(Player.settings.data)
        if self._args == self.args_for(self._path):
            return
        self._reopen()

    def _reopen(self):
        if not self._has_media:
            self._rebuild(self._path)
            return
        t = self._mp.get_time()
        was_playing = self._mp.get_state() == vlc.State.Playing
        spu, aud = self._mp.video_get_spu(), self._mp.audio_get_track()
        ad, sd, rate = self._audio_delay, self._sub_delay, self._rate
        self._mp.stop()
        self._open_file(self._path, self._extra_subs, again=True)
        self._audio_delay, self._sub_delay, self._rate = ad, sd, rate
        path = self._path
        QTimer.singleShot(900, lambda: path == self._path and self._restore(t, spu, aud, was_playing))

    # --- vitesse et durée des sous-titres : libVLC ne sait pas le faire, on réécrit une copie du fichier ---
    def _retimed(self, path):
        if (self._sub_speed == 1.0 and self._sub_factor == 0.0) or not path.lower().endswith(".srt"):
            return path
        out = data_dir() / f"retimed-{hashlib.sha1(path.encode()).hexdigest()[:8]}.srt"
        write_srt(out, retime(parse_srt(path), self._sub_speed, self._sub_factor))
        return str(out)

    @Slot(float, float)
    def setSubtitleTiming(self, speed, factor):
        speed, factor = max(0.1, min(10.0, speed)), max(0.0, min(20.0, factor))
        if self._closed or (speed, factor) == (self._sub_speed, self._sub_factor):
            return
        self._sub_speed, self._sub_factor = speed, factor
        self.changed.emit()
        if self._has_media and self._cue_file():
            self._reopen()

    def _cue_file(self):
        """Fichier .srt affiché : le dernier ajouté, celui associé à la vidéo, ou celui de même nom à côté."""
        files = [f for f in reversed(self._extra_subs) if f.lower().endswith(".srt")]
        if not files and Player.library and self._path:
            files = [Player.library.subtitle_for(self._path)]
        if not files or not files[0]:
            base = os.path.splitext(self._path)[0]
            files = [base + e for e in (".srt", ".SRT") if self._path and os.path.exists(base + e)]
        return files[0] if files else ""

    @Slot(result=bool)
    def canRetime(self):
        f = self._cue_file()
        return bool(f) and f.lower().endswith(".srt") and f in getattr(self, "_slaves", [])

    # --- son : sortie, stéréo, égaliseur ---
    @Slot(result="QVariantList")
    def outputDevices(self):
        if self._closed:
            return []
        want = Player.settings.data.get("audioDevice", "") if Player.settings else ""
        out, node = [], self._mp.audio_output_device_enum()
        first = node
        while node:
            c = node.contents
            did = (c.device or b"").decode("utf-8", "replace")
            out.append({"id": did, "name": tr("Pylon", "Default") if did == "" else (c.description or b"").decode("utf-8", "replace"), "current": did == want})
            node = c.next
        if first:
            vlc.libvlc_audio_output_device_list_release(first)
        return out

    @Slot(str)
    def setOutputDevice(self, did):
        if not self._closed:
            self._mp.audio_output_device_set(None, did or None)

    @Slot(int)
    def setStereo(self, mode):
        """1 stéréo, 2 inversée, 3 gauche, 4 droite, 7 mono."""
        if not self._closed:
            self._mp.audio_set_channel(mode)

    @Slot()
    def testStereo(self):
        """Un son à gauche, puis un à droite, avec le mode choisi."""
        if self._closed:
            return
        f = data_dir() / "test_stereo.wav"
        if not f.exists():
            n, frames = 48000, bytearray()
            for i in range(n * 2):
                t = (i % n) / n
                v = int(9000 * math.sin(2 * math.pi * 523 * t) * min(1, t * 40, max(0, (0.7 - t) * 40)))
                frames += struct.pack("<hh", v if i < n else 0, 0 if i < n else v)
            with wave.open(str(f), "wb") as w:
                w.setnchannels(2)
                w.setsampwidth(2)
                w.setframerate(n)
                w.writeframes(bytes(frames))
        if self._test:
            self._test.stop()
            self._test.release()
        self._test = self._instance.media_player_new()
        self._test.set_mrl(str(f))
        self._test.play()
        mode = int(Player.settings.data.get("stereo", 1)) if Player.settings else 1
        test = self._test
        QTimer.singleShot(60, lambda: test is self._test and test.audio_set_channel(mode))

    @Slot(result="QStringList")
    def eqNames(self):
        return [vlc.libvlc_audio_equalizer_get_preset_name(i).decode() for i in range(vlc.libvlc_audio_equalizer_get_preset_count())]

    @Slot(str, result="QVariantList")
    def eqPreset(self, name):
        """Préampli puis les 10 bandes d'un préréglage de libVLC, en dB."""
        names = self.eqNames()
        if name not in names:
            return [0.0] * 11
        e = vlc.libvlc_audio_equalizer_new_from_preset(names.index(name))
        v = [vlc.libvlc_audio_equalizer_get_preamp(e)] + [vlc.libvlc_audio_equalizer_get_amp_at_index(e, i) for i in range(10)]
        vlc.libvlc_audio_equalizer_release(e)
        return [round(x, 1) for x in v]

    @Slot()
    def applyEqualizer(self):
        if self._closed or not Player.settings:
            return
        d = Player.settings.data
        if d.get("eqPreset", "None") == "None":
            self._mp.set_equalizer(None)
            return
        bands = [float(x) for x in d.get("eqBands") or [0] * 11]
        e = vlc.libvlc_audio_equalizer_new()
        vlc.libvlc_audio_equalizer_set_preamp(e, bands[0])
        for i, v in enumerate(bands[1:11]):
            vlc.libvlc_audio_equalizer_set_amp_at_index(e, v, i)
        self._mp.set_equalizer(e)
        vlc.libvlc_audio_equalizer_release(e)

    @Slot()
    def applyPicture(self):
        """Teinte, luminosité, contraste, saturation, gamma : en direct."""
        if self._closed or not Player.settings:
            return
        fx = Player.settings.data.get("fx") or {}
        keys = (("con", 1, 1.0), ("bri", 2, 1.0), ("hue", 3, 0.0), ("sat", 4, 1.0), ("gam", 5, 1.0))
        self._mp.video_set_adjust_int(0, int(any(k in fx for k, _, _ in keys)))
        for k, opt, dflt in keys:
            self._mp.video_set_adjust_float(opt, float(fx.get(k, dflt)))

    @Slot(result="QVariantList")
    def videoSize(self):
        """[largeur, hauteur] de l'image en cours, vide tant qu'elle n'est pas connue."""
        s = self._mp.video_get_size(0) if not self._closed and self._has_media else None
        return list(s) if s and s[0] else []

    # --- chapitres et statistiques ---
    @Slot(result="QVariantList")
    def chapters(self):
        """[nom, début s] pour chaque chapitre."""
        if self._closed or not self._has_media or self._mp.get_chapter_count() < 1:
            return []
        out = []
        for i, c in enumerate(self._mp.get_full_chapter_descriptions(-1) or []):
            name = c.name.decode("utf-8", "replace") if isinstance(c.name, bytes) else str(c.name or "")
            out.append([name.strip() or tr("Pylon", "Chapter %1").replace("%1", str(i + 1)), c.time_offset / 1000])
        return out

    @Slot(result="QVariantList")
    def stats(self):
        """Lignes [libellé, valeur] du panneau de statistiques."""
        media = self._mp.get_media() if not self._closed and self._has_media else None
        st = vlc.MediaStats()
        if not media or not media.get_stats(st):
            return []
        w, h = self._mp.video_get_size(0) or (0, 0)
        out = [["Resolution", f"{w} x {h}"], ["Frame rate", f"{self._mp.get_fps():.2f} fps"]] if w and self._mp.get_fps() else []
        out += [["Bitrate", f"{st.demux_bitrate * 8000:.0f} kb/s"], ["Decoded frames", str(st.decoded_video)], ["Lost frames", str(st.lost_pictures)],
                ["Lost audio buffers", str(st.lost_abuffers)]]
        media.release()
        return out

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
    def refreshSubtitles(self):
        """Les fichiers associés à la vidéo en cours ont changé : on la rouvre au même endroit, avec le premier affiché."""
        if self._closed or not self._has_media:
            return
        self._extra_subs = []
        self._reopen()
        path, n = self._path, len(self._slaves)

        def first():
            ids = [t["id"] for t in self.subtitleTracks() if t["id"] >= 0]
            if path == self._path and n and len(ids) >= n:
                self.setSubtitleTrack(ids[-n])
        QTimer.singleShot(1000, first)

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
        top = float(Player.settings.data.get("maxVolume", 200)) / 100 if Player.settings else 2.0
        self._volume = int(round(max(0.0, min(top, fraction)) * 100))
        self._muted = False
        self._mp.audio_set_volume(self._volume)
        self.changed.emit()

    @Slot(str)
    def setAspect(self, ratio):
        """Format d'image forcé (« 16:9 », « 4:3 »…) ; chaîne vide = celui de la vidéo."""
        if not self._closed:
            a, _, b = (ratio or "").partition(":")
            if self._item:
                self._item.ratio = float(a) / float(b) if b else 0.0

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

    @Slot(result="QVariantList")
    def videoTracks(self):
        if self._closed:
            return []
        return self.named(self._tracks(self._mp.video_get_track_description(), self._mp.video_get_track()))

    @Slot(int)
    def setVideoTrack(self, tid):
        if not self._closed:
            self._mp.video_set_track(tid)
            if tid < 0 and self._item:
                self._item.clear()

    @staticmethod
    def named(tracks):
        """Noms du panneau : « None », la langue, le titre de la piste, ou « Track 1 »."""
        n = 0
        for t in tracks:
            if t["id"] < 0:
                t["name"] = tr("Pylon", "None")
                continue
            n += 1
            title, _, lang = t["name"].partition(" - [")
            lang = lang.rstrip("]")
            plain = re.fullmatch(r"\S+ \d+", title) is not None         # « Piste 1 » : libVLC n'a pas de titre
            t["name"] = (lang or tr("Pylon", "Track %1").replace("%1", str(n))) if plain else (f"{title} ({lang})" if lang else title)
        return tracks

    @Slot(result="QVariantList")
    def audioTracksNamed(self):
        return self.named(self.audioTracks())

    @Slot(result="QVariantList")
    def subtitleTracksNamed(self):
        """Pistes de la vidéo, puis fichiers ajoutés (« external ») sous leur vrai nom : libVLC les numérote en dernier."""
        tracks = self.subtitleTracks()
        files = getattr(self, "_slaves", []) if self._has_media else []
        real = [t for t in tracks if t["id"] >= 0]
        ext = {t["id"]: os.path.basename(f) for t, f in zip(real[len(real) - len(files):], files)} if len(real) >= len(files) else {}
        out = self.named([t for t in tracks if t["id"] not in ext])
        return [{**t, "external": False} for t in out] + [{**t, "name": ext[t["id"]], "external": True} for t in tracks if t["id"] in ext]

    @Slot(result=str)
    def nextFrame(self):
        """Image suivante (touche E, comme dans VLC) : met en pause puis avance d'une image."""
        if self._closed or not self._has_media:
            return ""
        if self._mp.get_state() == vlc.State.Playing:
            self._mp.set_pause(1)
        self._mp.next_frame()
        self.changed.emit()
        return tr("Pylon", "Next frame")

    @Slot(result=str)
    def prevFrame(self):
        """Image précédente : libVLC 3 ne sait pas le faire, on recule donc d'une durée d'image (approximatif)."""
        if self._closed or not self._has_media:
            return ""
        if self._mp.get_state() == vlc.State.Playing:
            self._mp.set_pause(1)
        fps = self._mp.get_fps() or 25
        self._mp.set_time(max(0, int(self._mp.get_time() - 1000 / fps)))
        self.changed.emit()
        return tr("Pylon", "Previous frame")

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
        path = media_path(path)
        ok = (self._mp.add_slave(vlc.MediaSlaveType.subtitle, Path(path).as_uri(), True) == 0)
        if ok and path not in self._extra_subs:
            self._extra_subs.append(path)
            self._slaves.append(path)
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
        """Répliques du fichier .srt affiché : [début s, fin s, texte], vitesse et durée comprises."""
        f = self._cue_file()
        return [[a, b, t.replace("\n", " ")] for a, b, t in retime(parse_srt(f), self._sub_speed, self._sub_factor)] if f else []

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
        if self._test:
            self._test.stop()
            self._test.release()
        for _, m in self._probing:
            m.release()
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
    subtitleSpeed = Property(float, lambda self: self._sub_speed, notify=changed)
    subtitleFactor = Property(float, lambda self: self._sub_factor, notify=changed)
    repeat = Property(bool, lambda self: self._repeat or self._one, notify=queueChanged)
    shuffled = Property(bool, lambda self: self._shuffle, notify=queueChanged)
    rate = Property(float, lambda self: self._rate, notify=changed)
    state = Property(str, lambda self: "closed" if self._closed else str(self._mp.get_state()), notify=changed)
