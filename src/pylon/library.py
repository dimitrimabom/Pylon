"""Bibliothèque : dossiers surveillés, base SQLite, scan, vignettes, progression, et modèle pour QML."""
import fnmatch
import hashlib
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import threading
import time
from pathlib import Path

from PySide6.QtGui import QDesktopServices, QImage
from PySide6.QtCore import (Property, QAbstractListModel, QModelIndex, QObject, Qt, QUrl,
                            Signal, Slot)

from net import SUB_EXT, expand, fetch_subtitle

VIDEO_EXT = {".mp4", ".mkv", ".avi", ".mov", ".webm", ".wmv", ".flv", ".m4v", ".ts", ".mpg", ".mpeg", ".m2ts"}
AUDIO_EXT = {".mp3", ".flac", ".ogg", ".wav", ".m4a", ".aac", ".opus", ".wma"}


def data_dir() -> Path:
    custom = os.environ.get("PYLON_DATA")   # tests : base de données à part
    base = os.environ.get("APPDATA") or str(Path.home() / ".config")
    d = Path(custom) if custom else Path(base) / "Pylon"
    (d / "thumbs").mkdir(parents=True, exist_ok=True)
    return d


def to_path(value: str) -> str:
    """Accepte un chemin ou une URL file:/// et rend un chemin local normalisé."""
    if value.startswith("file:"):
        value = QUrl(value).toLocalFile()   # décode %23, %25, %20… (jamais à la main)
    return os.path.normpath(value) if value else value


def media_path(value: str) -> str:
    """Forme unique d'un média : chemin local normalisé, ou adresse réseau laissée telle quelle.

    Les URL file:/// sont décodées par Qt (« Film%231.mp4 » -> « Film#1.mp4 »). C'est cette forme,
    et elle seule, qui sert de clé pour la reprise de lecture et les sous-titres associés.
    """
    value = str(value or "")
    if "://" in value and not value.lower().startswith("file:"):
        return value                         # http, rtsp, udp… : à libVLC de les lire
    return to_path(value)


def natural(name: str):
    return [int(p) if p.isdigit() else p.lower() for p in re.split(r"(\d+)", name)]


def find_ffmpeg():
    """Celui livré avec Pylon, sinon celui de l'ordinateur ; None : pas de miniatures, de tags ni de forme d'onde."""
    own = Path(getattr(sys, "_MEIPASS", Path(__file__).parent)) / "ffmpeg" / "ffmpeg.exe"
    if own.exists():
        return str(own)
    found = shutil.which("ffmpeg")
    if found:
        return found
    link = Path(os.environ.get("LOCALAPPDATA", "")) / "Microsoft" / "WinGet" / "Links" / "ffmpeg.exe"
    try:
        return str(link) if link.exists() else None
    except OSError:  # lien WinGet non « approuvé » (WinError 448) : on l'essaie quand même, les appels échouent proprement
        return str(link)


class Library(QObject):
    settings = None              # posé par main.py
    changed = Signal()
    progressed = Signal()        # avancement d'un fichier, ou lieu visité
    scanningChanged = Signal()
    subtitleFetched = Signal(str, str)          # adresse, fichier (vide = échec)
    streamsReady = Signal(int, "QVariantList")  # playlist, chemins

    def __init__(self):
        super().__init__()
        self._dir = data_dir()
        self._db = sqlite3.connect(self._dir / "library.db", check_same_thread=False)
        self._lock = threading.RLock()
        self._db.executescript(
            "CREATE TABLE IF NOT EXISTS folders(path TEXT PRIMARY KEY);"
            "CREATE TABLE IF NOT EXISTS media(path TEXT PRIMARY KEY, name TEXT, dir TEXT, kind TEXT,"
            " size INTEGER, mtime REAL, duration REAL DEFAULT 0, position REAL DEFAULT 0,"
            " last_played REAL DEFAULT 0, thumb TEXT DEFAULT '');"
            "CREATE TABLE IF NOT EXISTS bookmarks(id INTEGER PRIMARY KEY AUTOINCREMENT, video TEXT, secs REAL);"
            "CREATE TABLE IF NOT EXISTS pins(path TEXT PRIMARY KEY);"
            "CREATE TABLE IF NOT EXISTS subs(video TEXT, srt TEXT, pos INTEGER DEFAULT 0, PRIMARY KEY(video, srt));"
            "CREATE TABLE IF NOT EXISTS visits(place TEXT PRIMARY KEY, n INTEGER, last REAL);"
            "CREATE TABLE IF NOT EXISTS playlists(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT);"
            "CREATE TABLE IF NOT EXISTS playlist_items(pl_id INTEGER, path TEXT, pos INTEGER);")
        # migration : ajoute les colonnes absentes (après la création, pour les bases neuves comme anciennes)
        for col in ("artist TEXT DEFAULT ''", "album TEXT DEFAULT ''", "genre TEXT DEFAULT ''", "tagged INTEGER DEFAULT 0"):
            try:
                self._db.execute(f"ALTER TABLE media ADD COLUMN {col}")
            except sqlite3.OperationalError:
                pass
        for table, col in (("playlists", "thumb TEXT DEFAULT ''"), ("playlist_items", "title TEXT DEFAULT ''")):
            try:
                self._db.execute(f"ALTER TABLE {table} ADD COLUMN {col}")
            except sqlite3.OperationalError:
                pass
        if "pos" not in [r[1] for r in self._db.execute("PRAGMA table_info(subs)")]:     # avant : un seul fichier par vidéo
            self._db.executescript("BEGIN; ALTER TABLE subs RENAME TO subs_old;"
                                   "CREATE TABLE subs(video TEXT, srt TEXT, pos INTEGER DEFAULT 0, PRIMARY KEY(video, srt));"
                                   "INSERT INTO subs(video,srt) SELECT video,srt FROM subs_old WHERE srt<>''; DROP TABLE subs_old; COMMIT;")
        try:   # titre, piste et disque : ajoutés plus tard, il faut relire les étiquettes déjà lues
            for col in ("title TEXT DEFAULT ''", "track INTEGER DEFAULT 0", "disc INTEGER DEFAULT 0", "seen INTEGER DEFAULT 0"):
                self._db.execute(f"ALTER TABLE media ADD COLUMN {col}")
            self._db.execute("UPDATE media SET tagged=0")
            self._db.commit()
        except sqlite3.OperationalError:
            pass
        self._scanning = False
        self._again = False   # un scan a été redemandé pendant le scan en cours
        self._ffmpeg = find_ffmpeg()
        self.rows = []
        self.roots = []
        self.reload()

    # --- lecture de la base en mémoire ---
    def reload(self):
        with self._lock:
            cols = "path,name,dir,kind,size,mtime,duration,position,last_played,thumb,artist,album,genre,title,track,disc,seen"
            self.rows = [dict(zip(cols.split(","), r)) for r in self._db.execute(f"SELECT {cols} FROM media")]
            self.by_path = {r["path"]: r for r in self.rows}
            self.pins = {r[0] for r in self._db.execute("SELECT path FROM pins")}
            self.roots = [r[0] for r in self._db.execute("SELECT path FROM folders ORDER BY path")]

    # --- dossiers ---
    @Slot(str, result=bool)
    def isFolder(self, path):
        return os.path.isdir(to_path(path))

    @Slot(str)
    def addFolder(self, path):
        p = to_path(path)
        if not os.path.isdir(p):
            return
        with self._lock:
            self._db.execute("INSERT OR IGNORE INTO folders(path) VALUES(?)", (p,))
            self._db.commit()
        self.reload()
        self.changed.emit()
        self.rescan()

    @Slot(result="QVariantList")
    def folders(self):
        return list(self.roots)

    @Slot(str)
    def removeFolder(self, path):
        p = to_path(path)
        with self._lock:
            self._db.execute("DELETE FROM folders WHERE path=?", (p,))
            sub = p.rstrip("\\/") + os.sep   # comparaison exacte : avec LIKE, « _ » et « % » sont des jokers
            self._db.execute("DELETE FROM media WHERE dir=? OR substr(dir,1,?)=?", (p, len(sub), sub))
            self._db.commit()
        self.reload()
        self.changed.emit()

    # --- scan ---
    @Slot()
    def rescan(self):
        with self._lock:
            if self._scanning:
                self._again = True
                return
            self._scanning = True
            self._again = False
        self.scanningChanged.emit()
        threading.Thread(target=self._scan, daemon=True).start()

    def _scan(self):
        try:
            while True:
                self._scan_once()
                with self._lock:
                    if not self._again:
                        self._scanning = False
                        return
                    self._again = False
        except Exception:
            with self._lock:
                self._scanning = False
            raise
        finally:
            self.scanningChanged.emit()

    def _scan_once(self):
        seen = set()
        unread = []   # dossiers illisibles (disque débranché, réseau coupé) : on garde ce qu'on en sait
        for root in list(self.roots):
            if not os.path.isdir(root):
                unread.append(root)
                continue
            for dirpath, dirs, files in os.walk(root, onerror=lambda e: unread.append(e.filename)):
                dirs[:] = [x for x in dirs if not self.concealed(os.path.join(dirpath, x))]
                for f in files:
                    ext = os.path.splitext(f)[1].lower()
                    kind = "video" if ext in VIDEO_EXT else "audio" if ext in AUDIO_EXT else None
                    if not kind:
                        continue
                    full = os.path.join(dirpath, f)
                    if self.concealed(full):
                        continue
                    seen.add(full)
                    try:
                        st = os.stat(full)
                    except OSError:
                        continue
                    with self._lock:
                        self._db.execute(
                            "INSERT INTO media(path,name,dir,kind,size,mtime) VALUES(?,?,?,?,?,?) "
                            "ON CONFLICT(path) DO UPDATE SET name=excluded.name,size=excluded.size,mtime=excluded.mtime",
                            (full, f, dirpath, kind, st.st_size, st.st_mtime))
        keep = tuple(d.rstrip("\\/") + os.sep for d in unread if d)
        with self._lock:
            known = [r[0] for r in self._db.execute("SELECT path FROM media")]
            for p in known:
                if p not in seen and not p.startswith(keep):
                    self._db.execute("DELETE FROM media WHERE path=?", (p,))
            self._db.commit()
        self.reload()
        self.changed.emit()
        self._read_tags()
        self._make_thumbs()

    def _read_tags(self):
        """Artiste, album, genre des fichiers audio, lus avec ffmpeg (une seule fois par fichier)."""
        if not self._ffmpeg:
            return
        todo = [r for r in self.rows if r["kind"] == "audio" and not self._tagged(r["path"])]
        for n, r in enumerate(todo, 1):
            tags = {}
            try:
                p = subprocess.run([self._ffmpeg, "-hide_banner", "-i", r["path"]], capture_output=True, encoding="utf-8", errors="replace",
                                   timeout=20, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
                head = (p.stderr or "").split("Duration:")[0]
                for k in ("artist", "album", "genre", "title", "track", "disc"):
                    m = re.search(rf"^\s*{k}\s*:\s*(.+)$", head, re.M | re.I)
                    if m:
                        tags[k] = m[1].strip()
            except Exception:
                pass
            with self._lock:
                self._db.execute("UPDATE media SET artist=?, album=?, genre=?, title=?, track=?, disc=?, tagged=1 WHERE path=?",
                                 (*(tags.get(k, "") for k in ("artist", "album", "genre", "title")), *(int((re.match(r"\d+", tags.get(k, "")) or [0])[0]) for k in ("track", "disc")), r["path"]))
                self._db.commit()
            if n % 8 == 0 or n == len(todo):
                self.reload()
                self.changed.emit()

    def _tagged(self, path):
        with self._lock:
            r = self._db.execute("SELECT tagged FROM media WHERE path=?", (path,)).fetchone()
        return bool(r and r[0])

    def _make_thumbs(self):
        if not self._ffmpeg:
            return
        todo = sorted((r for r in self.rows if not r["thumb"]), key=lambda r: r["kind"] == "audio")
        for n, r in enumerate(todo, 1):
            out = self._dir / "thumbs" / (hashlib.sha1(r["path"].encode("utf-8")).hexdigest() + ".jpg")
            dur = 0.0
            for ss in ("3", "0") if r["kind"] == "video" else ("0",):
                try:
                    p = subprocess.run(
                        [self._ffmpeg, "-y", "-hide_banner", "-ss", ss, "-i", r["path"], "-frames:v", "1",
                         "-vf", "scale=480:-2", "-q:v", "4", str(out)],
                        capture_output=True, encoding="utf-8", errors="replace", timeout=30,
                        creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
                except Exception:
                    continue
                m = re.search(r"Duration:\s*(\d+):(\d+):(\d+\.?\d*)", p.stderr or "")
                if m:
                    dur = int(m[1]) * 3600 + int(m[2]) * 60 + float(m[3])
                if out.exists():
                    break
            with self._lock:
                self._db.execute("UPDATE media SET thumb=?, duration=CASE WHEN ?>0 THEN ? ELSE duration END WHERE path=?",
                                 (str(out) if out.exists() else "-", dur, dur, r["path"]))
                self._db.commit()
            if n % 4 == 0 or n == len(todo):
                self.reload()
                self.changed.emit()

    # --- sous-titres associés aux vidéos ---
    @staticmethod
    def _code(stem):
        m = re.search(r"s(\d{1,2})[ ._-]?e(\d{1,3})", stem, re.I) or re.search(r"(\d{1,2})x(\d{1,3})", stem, re.I)
        return (int(m.group(1)), int(m.group(2))) if m else None

    @classmethod
    def _fits(cls, video, sub):
        """Le fichier de sous-titres va-t-il avec la vidéo ? 3 = même nom, 2 = nom suivi d'une langue, 1 = même SxxExx, 0 = non."""
        a, b = (os.path.splitext(os.path.basename(p))[0].lower() for p in (video, sub))
        if a == b:
            return 3
        if b.startswith(a) and not b[len(a)].isalnum() or a.startswith(b) and b and not a[len(b)].isalnum():
            return 2
        return 1 if cls._code(a) and cls._code(a) == cls._code(b) else 0

    @staticmethod
    def _subs_in(folder, deep=False):
        out = []
        for d, dirs, names in os.walk(folder):
            dirs.sort(key=natural)
            out += [os.path.join(d, n) for n in sorted(names, key=natural) if n.lower().endswith(SUB_EXT)]
            if not deep or len(out) > 5000:
                break
        return out

    def _videos_of(self, kind, target):
        if kind == "playlist":
            return [p for p in self.playlist_paths(int(target)) if os.path.splitext(p)[1].lower() not in AUDIO_EXT]
        folder = to_path(target)
        known = [r["path"] for r in self.rows if r["kind"] == "video" and (r["dir"] == folder or r["dir"].startswith(folder.rstrip("\\/") + os.sep))]
        if not known:                   # dossier pas suivi par la bibliothèque
            known = [p for p in self.mediaIn(folder) if os.path.splitext(p)[1].lower() in VIDEO_EXT]
        return sorted(known, key=natural)

    @Slot(str, str, str, "QVariantList", result="QVariantList")
    def pairSubtitles(self, kind, target, source, extra):
        """Chaque vidéo d'un dossier ou d'une playlist avec le fichier de sous-titres qui lui va, pris dans `source` (vide : à côté d'elle)."""
        vids = self._videos_of(kind, target)
        files = [to_path(str(p)) for p in extra]
        if source:
            files += self._subs_in(to_path(source), True)
        elif not files:
            for d in dict.fromkeys(os.path.dirname(v) for v in vids if "://" not in v):
                files += self._subs_in(d)
        out = []
        for v in vids:
            best = max(files, key=lambda f: self._fits(v, f), default="")
            best = best if best and self._fits(v, best) else ""
            out.append({"video": v, "name": os.path.basename(v), "srt": best, "srtName": os.path.basename(best)})
        return out

    @Slot(str, str, result="QVariantList")
    def subtitleChoices(self, video, folder):
        """Fichiers de sous-titres d'un dossier ; on = déjà associé à la vidéo, ou même nom si rien ne l'est encore."""
        mine = self.subtitles_for(video)
        return [{"path": f, "name": os.path.basename(f), "on": f in mine if mine else self._fits(video, f) > 0} for f in self._subs_in(to_path(folder))] \
            if folder else []

    @Slot("QVariantList")
    def saveSubtitles(self, pairs):
        """Ajoute à chaque vidéo son fichier, en premier ; ceux qu'elle avait déjà restent."""
        for p in pairs:
            if p["srt"]:
                srt = to_path(p["srt"])
                self._link(p["video"], [srt] + [s for s in self.subtitles_for(p["video"]) if s != srt])

    @Slot(str, "QVariantList", "QVariantList")
    def setSubtitles(self, video, shown, chosen):
        """Vidéo seule : parmi les fichiers montrés, seuls les cochés restent associés."""
        shown, chosen = [to_path(str(p)) for p in shown], [to_path(str(p)) for p in chosen]
        self._link(video, chosen + [s for s in self.subtitles_for(video) if s not in shown and s not in chosen])

    def _link(self, video, srts):
        video = media_path(video)
        with self._lock:
            self._db.execute("DELETE FROM subs WHERE video=?", (video,))
            self._db.executemany("INSERT INTO subs(video,srt,pos) VALUES(?,?,?)", [(video, s, i) for i, s in enumerate(srts)])
            self._db.commit()

    @Slot(str, result=str)
    def localPath(self, url):
        return media_path(url)

    @Slot(str, result="QVariantList")
    def subtitles_for(self, path):
        with self._lock:
            rows = self._db.execute("SELECT srt FROM subs WHERE video=? ORDER BY pos", (media_path(path),)).fetchall()
        return [r[0] for r in rows if os.path.exists(r[0])]

    def subtitle_for(self, path):
        return next(iter(self.subtitles_for(path)), "")

    @Slot(str)
    def fetchSubtitle(self, url):
        def work():
            try:
                path = fetch_subtitle(url, self._dir / "subs")
            except (OSError, ValueError):
                path = ""
            self.subtitleFetched.emit(url, path)
        threading.Thread(target=work, daemon=True).start()

    @Slot(str, result=str)
    def niceFolder(self, path):
        """« Videos / Shows / The Wand / S01 » : à partir du dossier suivi, sinon les quatre derniers niveaux."""
        path = to_path(path)
        for f in self.folders():
            if path == f or path.startswith(f.rstrip("\\/") + os.sep):
                parts = Path(path).parts[len(Path(f).parts) - 1:]
                break
        else:
            parts = Path(path).parts[-4:]
        return " / ".join(p.rstrip("\\/") for p in parts)

    # --- playlists ---
    @Slot(str, "QVariantList", result=int)
    @Slot(str, "QVariantList", str, result=int)
    def createPlaylist(self, name, paths, thumb="", titles=()):
        name = name.strip() or "Playlist"
        paths = [media_path(str(p)) for p in paths]
        titles = list(titles) or [""] * len(paths)
        with self._lock:
            pid = self._db.execute("INSERT INTO playlists(name) VALUES(?)", (name,)).lastrowid
            self._db.executemany("INSERT INTO playlist_items(pl_id,path,pos,title) VALUES(?,?,?,?)", [(pid, p, i, t) for i, (p, t) in enumerate(zip(paths, titles))])
            if thumb:
                img = QImage(to_path(thumb))
                out = str(self._dir / "thumbs" / f"playlist-{pid}-{int(time.time())}.jpg")
                if not img.isNull() and img.scaled(640, 640, Qt.KeepAspectRatioByExpanding, Qt.SmoothTransformation).save(out, quality=88):
                    self._db.execute("UPDATE playlists SET thumb=? WHERE id=?", (out, pid))
            self._db.commit()
        self.changed.emit()
        return pid

    @Slot(str, str)
    def openStreams(self, text, name):
        """Adresses réseau (une par ligne) -> une playlist. Les listes .m3u sont lues, ailleurs que dans le fil de l'interface."""
        urls = [u for u in (ln.strip() for ln in text.splitlines()) if u]

        def work():
            items = [i for u in urls for i in expand(u)]
            paths = [media_path(p) for p, _ in items]
            title = name.strip() or "Network stream"
            pid = next((p["id"] for p in self.playlists() if p["name"] == title and self.playlist_paths(p["id"]) == paths), 0)
            if not pid:
                pid = self.createPlaylist(title, paths, "", [t for _, t in items])
            self.streamsReady.emit(pid, paths)
        if urls:
            threading.Thread(target=work, daemon=True).start()

    @Slot(int, str)
    def addToPlaylist(self, pid, path):
        with self._lock:
            n = self._db.execute("SELECT COUNT(*) FROM playlist_items WHERE pl_id=?", (pid,)).fetchone()[0]
            self._db.execute("INSERT INTO playlist_items(pl_id,path,pos) VALUES(?,?,?)", (pid, media_path(path), n))
            self._db.commit()
        self.changed.emit()

    # --- favoris : une playlist comme les autres, nommée « Favorites » ---
    def _favorites(self):
        r = self._db.execute("SELECT id FROM playlists WHERE name='Favorites' ORDER BY id").fetchone()
        return r[0] if r else 0

    @Slot(str, result=bool)
    def isFavorite(self, path):
        with self._lock:
            return bool(self._db.execute("SELECT 1 FROM playlist_items WHERE pl_id=? AND path=?", (self._favorites(), media_path(path))).fetchone())

    @Slot(str, result=bool)
    def toggleFavorite(self, path):
        """Ajoute le fichier aux favoris, ou l'en retire ; renvoie vrai s'il y est maintenant."""
        with self._lock:
            pid = self._favorites()
        if not self.isFavorite(path):
            if pid:
                self.addToPlaylist(pid, path)
            else:
                self.createPlaylist("Favorites", [path])
            return True
        with self._lock:
            self._db.execute("DELETE FROM playlist_items WHERE pl_id=? AND path=?", (pid, media_path(path)))
            for i, (row,) in enumerate(self._db.execute("SELECT rowid FROM playlist_items WHERE pl_id=? ORDER BY pos", (pid,)).fetchall()):
                self._db.execute("UPDATE playlist_items SET pos=? WHERE rowid=?", (i, row))
            self._db.commit()
        self.changed.emit()
        return False

    @Slot(int)
    def deletePlaylist(self, pid):
        with self._lock:
            r = self._db.execute("SELECT thumb FROM playlists WHERE id=?", (pid,)).fetchone()
            if r and r[0]:
                Path(r[0]).unlink(missing_ok=True)
            self._db.execute("DELETE FROM playlists WHERE id=?", (pid,))
            self._db.execute("DELETE FROM playlist_items WHERE pl_id=?", (pid,))
            self._db.execute("DELETE FROM visits WHERE place=?", (f"pl:{pid}",))
            self._db.commit()
        self.changed.emit()

    @Slot(result="QVariantList")
    def playlists(self):
        with self._lock:
            rows = self._db.execute(
                "SELECT p.id,p.name,(SELECT COUNT(*) FROM playlist_items i WHERE i.pl_id=p.id),p.thumb FROM playlists p ORDER BY p.name").fetchall()
        return [{"id": r[0], "name": r[1], "count": r[2], "thumb": r[3] if r[3] and os.path.exists(r[3]) else ""} for r in rows]

    def playlist_name(self, pid):
        with self._lock:
            r = self._db.execute("SELECT name FROM playlists WHERE id=?", (pid,)).fetchone()
        return r[0] if r else ""

    def playlist_titles(self, pid):
        with self._lock:
            return dict(self._db.execute("SELECT path,title FROM playlist_items WHERE pl_id=? AND title<>''", (pid,)).fetchall())

    @Slot(int, result="QVariantList")
    def playlistPaths(self, pid):
        return self.playlist_paths(pid)

    def playlist_paths(self, pid):
        with self._lock:
            return [r[0] for r in self._db.execute("SELECT path FROM playlist_items WHERE pl_id=? ORDER BY pos", (pid,))]

    # --- progression de lecture ---
    @Slot(str, float, float)
    def saveProgress(self, path, position, duration):
        """Où l'on en est (« Remember the playback position ») et quand on a regardé (« Save recently played items »)."""
        d = Library.settings.data if Library.settings else {}
        where, seen = d.get("remember", True), d.get("history", True)
        if not path or not (where or seen) or self.hushed(path):
            return
        with self._lock:
            r = self.by_path.get(to_path(path)) or {}
            position = position if where else r.get("position") or 0
            now = time.time() if seen else r.get("last_played") or 0
            self._db.execute("UPDATE media SET position=?, duration=CASE WHEN ?>0 THEN ? ELSE duration END, last_played=? WHERE path=?",
                             (position, duration, duration, now, to_path(path)))
            self._db.commit()
            if r:
                r.update(position=position, duration=duration or r["duration"], last_played=now)
        self.progressed.emit()

    @Slot(str, bool)
    def markWatched(self, path, seen):
        with self._lock:
            self._db.execute("UPDATE media SET seen=?, position=CASE WHEN ? THEN position ELSE 0 END WHERE path=?", (int(seen), seen, to_path(path)))
            self._db.commit()
        self.refreshSoon()

    @Slot(str, result=bool)
    def isWatched(self, path):
        r = self.by_path.get(to_path(path))
        return bool(r) and (bool(r["seen"]) or (r["duration"] > 0 and r["position"] / r["duration"] >= 0.85))

    @Slot(str, result="QVariantMap")
    def about(self, path):
        """Artiste et pochette d'un fichier (vides s'il n'est pas dans la bibliothèque)."""
        r = self.by_path.get(to_path(path))
        if not r:
            return {"title": "", "artist": "", "thumb": ""}
        return {"title": r["title"], "artist": r["artist"], "thumb": QUrl.fromLocalFile(r["thumb"]).toString() if r["thumb"] not in ("", "-") else ""}

    # --- lieux souvent ouverts : dossiers, playlists, artistes ---
    @Slot(str)
    def visit(self, place):
        with self._lock:
            self._db.execute("INSERT INTO visits(place,n,last) VALUES(?,1,?) ON CONFLICT(place) DO UPDATE SET n=n+1, last=excluded.last", (place, time.time()))
            self._db.commit()
        self.progressed.emit()

    @Slot(str)
    def played(self, path):
        """Un fichier lancé compte pour son dossier (vidéo) ou son artiste (musique)."""
        if not self.remembers(path):
            return
        r = self.by_path.get(to_path(path))
        if r and r["kind"] == "video":
            self.visit("dir:" + r["dir"])
        elif r and r["artist"]:
            self.visit("artist:" + r["artist"])

    def frequent(self, kind):
        with self._lock:
            return [r[0] for r in self._db.execute("SELECT place FROM visits WHERE substr(place,1,?)=? ORDER BY n DESC, last DESC LIMIT 20", (len(kind) + 1, kind + ":"))]

    @Slot(str)
    def reveal(self, path):
        """Montre le fichier dans l'explorateur."""
        path = to_path(path)
        if os.name == "nt":
            subprocess.Popen(f'explorer /select,"{path}"')
        else:
            QDesktopServices.openUrl(QUrl.fromLocalFile(os.path.dirname(path)))

    @Slot(int, str, result=bool)
    def exportPlaylist(self, pid, target):
        try:
            Path(to_path(target)).write_text("#EXTM3U\n" + "".join(p + "\n" for p in self.playlist_paths(pid)), encoding="utf-8")
            return True
        except OSError:
            return False

    @Slot(str, result=float)
    def savedPosition(self, path):
        """Secondes déjà vues d'un fichier (0 si presque fini ou jamais lu)."""
        with self._lock:
            r = self._db.execute("SELECT position, duration FROM media WHERE path=?", (to_path(path),)).fetchone()
        if not r or r[0] < 10 or (r[1] > 0 and r[0] > r[1] - 10):
            return 0.0
        return float(r[0])

    @Slot(int, result="QVariantList")
    def recent(self, n):
        """Derniers fichiers lus : [chemin, nom]. Ceux qui n'existent plus sont passés."""
        with self._lock:
            rows = self._db.execute("SELECT path FROM media WHERE last_played>0 ORDER BY last_played DESC LIMIT ?", (n * 3,)).fetchall()
        return [[p, os.path.basename(p)] for (p,) in rows if os.path.exists(p)][:n]

    def hushed(self, path):
        """Fichier visé par « Never remember items matching » : des mots ou des motifs (*secret*) séparés par des virgules."""
        pats = str(Library.settings.data.get("neverMatch", "")).lower().replace(";", ",").split(",") if Library.settings else []
        p = to_path(path).lower()
        return any(fnmatch.fnmatchcase(p, x if "*" in x or "?" in x else f"*{x}*") or fnmatch.fnmatchcase(os.path.basename(p), x) for x in (x.strip() for x in pats) if x)

    def remembers(self, path):
        return not (Library.settings and not Library.settings.data.get("history", True)) and not self.hushed(path)

    @staticmethod
    def concealed(path):
        """Fichier caché (attribut de Windows, ou nom qui commence par un point), alors que les réglages ne les montrent pas."""
        if Library.settings is None or Library.settings.data.get("showHidden"):
            return False
        if os.path.basename(path).startswith("."):
            return True
        try:
            return bool(getattr(os.stat(path), "st_file_attributes", 0) & 2)
        except OSError:
            return False

    @Slot(str, result="QVariantList")
    def mediaIn(self, folder):
        """Tous les médias d'un dossier et de ses sous-dossiers, dans l'ordre naturel (2 avant 10)."""
        out = []
        for base, dirs, files in os.walk(to_path(folder)):
            dirs[:] = sorted((d for d in dirs if not self.concealed(os.path.join(base, d))), key=natural) if self.deep() else []
            out += [p for p in (os.path.join(base, f) for f in sorted(files, key=natural) if os.path.splitext(f)[1].lower() in VIDEO_EXT | AUDIO_EXT) if not self.concealed(p)]
            if len(out) >= 5000:
                break
        return out

    @staticmethod
    def deep():
        return Library.settings is None or Library.settings.data.get("deepFolders", True)

    @Slot(str, result="QVariantList")
    def mediaOf(self, url):
        """Un fichier déposé, ou tout ce que contient un dossier."""
        path = media_path(url)
        return self.mediaIn(path) if os.path.isdir(path) else [path]

    @Slot(str, result=str)
    def folderOf(self, path):
        return os.path.dirname(media_path(path))

    @Slot(result=int)
    def mediaCount(self):
        return len(self.rows)

    @Slot()
    def clearHistory(self):
        with self._lock:
            self._db.execute("UPDATE media SET position=0, last_played=0")
            self._db.execute("DELETE FROM visits")
            self._db.commit()
        self.refreshSoon()

    # --- épingles ---
    @Slot(str)
    def togglePin(self, path):
        p = to_path(path)
        with self._lock:
            if self._db.execute("SELECT 1 FROM pins WHERE path=?", (p,)).fetchone():
                self._db.execute("DELETE FROM pins WHERE path=?", (p,))
            else:
                self._db.execute("INSERT INTO pins(path) VALUES(?)", (p,))
            self._db.commit()
        self.refreshSoon()

    @Slot(str, result=bool)
    def isPinned(self, path):
        return to_path(path) in self.pins

    # --- signets ---
    @Slot(str, float)
    def addBookmark(self, path, secs):
        if not path:
            return
        with self._lock:
            self._db.execute("INSERT INTO bookmarks(video, secs) VALUES(?,?)", (to_path(path), secs))
            self._db.commit()

    @Slot(str, result="QVariantList")
    def bookmarks(self, path):
        with self._lock:
            return [[r[0], r[1]] for r in self._db.execute("SELECT id, secs FROM bookmarks WHERE video=? ORDER BY secs", (to_path(path),))]

    @Slot(int)
    def removeBookmark(self, bid):
        with self._lock:
            self._db.execute("DELETE FROM bookmarks WHERE id=?", (bid,))
            self._db.commit()

    def refreshSoon(self):
        self.reload()
        self.changed.emit()

    @Slot(result=bool)
    def scanning(self):
        return self._scanning

    hasFolders = Property(bool, lambda self: bool(self.roots), notify=changed)
    isScanning = Property(bool, lambda self: self._scanning, notify=scanningChanged)
    hasFfmpeg = Property(bool, lambda self: self._ffmpeg is not None, constant=True)
