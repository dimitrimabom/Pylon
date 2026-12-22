"""Bibliothèque : dossiers surveillés, base SQLite, scan, vignettes, progression, et modèle pour QML."""
import hashlib
import os
import re
import shutil
import sqlite3
import subprocess
import threading
import time
from pathlib import Path

from PySide6.QtCore import (Property, QAbstractListModel, QModelIndex, QObject, Qt, QUrl,
                            Signal, Slot)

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
    if value.startswith("file:///"):
        value = QUrl(value).toLocalFile()
    return os.path.normpath(value)


def find_ffmpeg():
    found = shutil.which("ffmpeg")
    if found:
        return found
    link = Path(os.environ.get("LOCALAPPDATA", "")) / "Microsoft" / "WinGet" / "Links" / "ffmpeg.exe"
    try:
        return str(link) if link.exists() else None
    except OSError:  # lien WinGet non « approuvé » (WinError 448) : on l'essaie quand même, les appels échouent proprement
        return str(link)


class Library(QObject):
    changed = Signal()
    scanningChanged = Signal()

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
            "CREATE TABLE IF NOT EXISTS subs(video TEXT PRIMARY KEY, srt TEXT);"
            "CREATE TABLE IF NOT EXISTS playlists(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT);"
            "CREATE TABLE IF NOT EXISTS playlist_items(pl_id INTEGER, path TEXT, pos INTEGER);")
        # migration : ajoute les colonnes absentes (après la création, pour les bases neuves comme anciennes)
        for col in ("artist TEXT DEFAULT ''", "album TEXT DEFAULT ''", "genre TEXT DEFAULT ''", "tagged INTEGER DEFAULT 0"):
            try:
                self._db.execute(f"ALTER TABLE media ADD COLUMN {col}")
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
            cols = "path,name,dir,kind,size,mtime,duration,position,last_played,thumb,artist,album,genre"
            self.rows = [dict(zip(cols.split(","), r)) for r in self._db.execute(f"SELECT {cols} FROM media")]
            self.pins = {r[0] for r in self._db.execute("SELECT path FROM pins")}
            self.roots = [r[0] for r in self._db.execute("SELECT path FROM folders ORDER BY path")]

    # --- dossiers ---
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
            for dirpath, _dirs, files in os.walk(root, onerror=lambda e: unread.append(e.filename)):
                for f in files:
                    ext = os.path.splitext(f)[1].lower()
                    kind = "video" if ext in VIDEO_EXT else "audio" if ext in AUDIO_EXT else None
                    if not kind:
                        continue
                    full = os.path.join(dirpath, f)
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
                for k in ("artist", "album", "genre"):
                    m = re.search(rf"^\s*{k}\s*:\s*(.+)$", head, re.M | re.I)
                    if m:
                        tags[k] = m[1].strip()
            except Exception:
                pass
            with self._lock:
                self._db.execute("UPDATE media SET artist=?, album=?, genre=?, tagged=1 WHERE path=?",
                                 (tags.get("artist", ""), tags.get("album", ""), tags.get("genre", ""), r["path"]))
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
        todo = [r for r in self.rows if r["kind"] == "video" and not r["thumb"]]
        for n, r in enumerate(todo, 1):
            out = self._dir / "thumbs" / (hashlib.sha1(r["path"].encode("utf-8")).hexdigest() + ".jpg")
            dur = 0.0
            for ss in ("3", "0"):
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

    @Slot(str, "QVariantList", result="QVariantList")
    def matchSubtitles(self, folder, srts):
        """Associe chaque vidéo du dossier à un fichier .srt (même nom, ou même code SxxExx)."""
        folder = to_path(folder)
        vids = sorted([r for r in self.rows if r["kind"] == "video" and
                       (r["dir"] == folder or r["dir"].startswith(folder + os.sep))], key=lambda r: r["name"])
        files = [to_path(str(s)) for s in srts]
        if not files:   # par défaut : les sous-titres déjà présents à côté des vidéos
            for d in sorted({v["dir"] for v in vids}):
                try:
                    files += [os.path.join(d, n) for n in sorted(os.listdir(d)) if n.lower().endswith((".srt", ".ass", ".ssa", ".vtt"))]
                except OSError:
                    pass
        out = []
        for v in vids:
            stem = os.path.splitext(v["name"])[0].lower()
            code = self._code(stem)
            best = ""
            for f in files:
                fs = os.path.splitext(os.path.basename(f))[0].lower()
                if fs == stem or fs.startswith(stem) or stem.startswith(fs) or (code and self._code(fs) == code):
                    best = f
                    break
            out.append({"video": v["path"], "name": v["name"], "srt": best, "srtName": os.path.basename(best) if best else ""})
        return out

    @Slot("QVariantList")
    def saveSubtitles(self, pairs):
        with self._lock:
            for p in pairs:
                if p["srt"]:
                    self._db.execute("INSERT OR REPLACE INTO subs(video,srt) VALUES(?,?)", (to_path(p["video"]), p["srt"]))
            self._db.commit()

    def subtitle_for(self, path):
        with self._lock:
            r = self._db.execute("SELECT srt FROM subs WHERE video=?", (to_path(path),)).fetchone()
        return r[0] if r and os.path.exists(r[0]) else ""

    # --- playlists ---
    @Slot(str, "QVariantList", result=int)
    def createPlaylist(self, name, paths):
        name = name.strip() or "Playlist"
        with self._lock:
            cur = self._db.execute("INSERT INTO playlists(name) VALUES(?)", (name,))
            pid = cur.lastrowid
            for i, p in enumerate(paths):
                self._db.execute("INSERT INTO playlist_items(pl_id,path,pos) VALUES(?,?,?)", (pid, to_path(str(p)), i))
            self._db.commit()
        self.changed.emit()
        return pid

    @Slot(int, str)
    def addToPlaylist(self, pid, path):
        with self._lock:
            n = self._db.execute("SELECT COUNT(*) FROM playlist_items WHERE pl_id=?", (pid,)).fetchone()[0]
            self._db.execute("INSERT INTO playlist_items(pl_id,path,pos) VALUES(?,?,?)", (pid, to_path(path), n))
            self._db.commit()
        self.changed.emit()

    @Slot(int)
    def deletePlaylist(self, pid):
        with self._lock:
            self._db.execute("DELETE FROM playlists WHERE id=?", (pid,))
            self._db.execute("DELETE FROM playlist_items WHERE pl_id=?", (pid,))
            self._db.commit()
        self.changed.emit()

    @Slot(result="QVariantList")
    def playlists(self):
        with self._lock:
            rows = self._db.execute(
                "SELECT p.id,p.name,(SELECT COUNT(*) FROM playlist_items i WHERE i.pl_id=p.id) FROM playlists p ORDER BY p.name").fetchall()
        return [{"id": r[0], "name": r[1], "count": r[2]} for r in rows]

    def playlist_name(self, pid):
        with self._lock:
            r = self._db.execute("SELECT name FROM playlists WHERE id=?", (pid,)).fetchone()
        return r[0] if r else ""

    def playlist_paths(self, pid):
        with self._lock:
            return [r[0] for r in self._db.execute("SELECT path FROM playlist_items WHERE pl_id=? ORDER BY pos", (pid,))]

    # --- progression de lecture ---
    @Slot(str, float, float)
    def saveProgress(self, path, position, duration):
        if not path:
            return
        with self._lock:
            self._db.execute("UPDATE media SET position=?, duration=CASE WHEN ?>0 THEN ? ELSE duration END, last_played=? WHERE path=?",
                             (position, duration, duration, time.time(), path))
            self._db.commit()

    @Slot(str, result=float)
    def savedPosition(self, path):
        """Secondes déjà vues d'un fichier (0 si presque fini ou jamais lu)."""
        with self._lock:
            r = self._db.execute("SELECT position, duration FROM media WHERE path=?", (path,)).fetchone()
        if not r or r[0] < 10 or (r[1] > 0 and r[0] > r[1] - 10):
            return 0.0
        return float(r[0])

    @Slot()
    def clearHistory(self):
        with self._lock:
            self._db.execute("UPDATE media SET position=0, last_played=0")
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


class EntryModel(QAbstractListModel):
    """Liste affichée par la bibliothèque : dossiers et fichiers, selon le mode.

    mode : browse (dossiers, avec `path`), music, recent, continue, listen
    """

    library = None   # fixé par main.py avant le chargement de QML
    NAME, PATH, KIND, THUMB, PROGRESS, PINNED, SIZE, DATE = (Qt.UserRole + 1 + i for i in range(8))
    modeChanged = Signal()
    pathChanged = Signal()
    filterChanged = Signal()
    countChanged = Signal()
    sortChanged = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self._sort = "name"
        self._group = ""
        self._mode = "browse"
        self._path = ""
        self._filter = ""
        self._items = []
        self._back, self._fwd = [], []
        if EntryModel.library:
            EntryModel.library.changed.connect(self.refresh)

    def roleNames(self):
        return {self.NAME: b"name", self.PATH: b"path", self.KIND: b"kind",
                self.THUMB: b"thumb", self.PROGRESS: b"progress", self.PINNED: b"pinned",
                self.SIZE: b"size", self.DATE: b"date"}

    def rowCount(self, parent=QModelIndex()):
        return len(self._items)

    def data(self, index, role):
        if not index.isValid():
            return None
        it = self._items[index.row()]
        return {self.NAME: it["name"], self.PATH: it["path"], self.KIND: it["kind"],
                self.THUMB: it["thumb"], self.PROGRESS: it["progress"], self.PINNED: it.get("pinned", False),
                self.SIZE: it.get("size", ""), self.DATE: it.get("date", "")}.get(role)

    @staticmethod
    def _entry(r):
        thumb = r["thumb"] if r["thumb"] not in ("", "-") else ""
        prog = (r["position"] / r["duration"]) if r["duration"] > 0 and r["position"] > 0 else 0.0
        sz = r["size"]
        size = (f"{sz / 1e9:.1f} GB" if sz >= 1e9 else f"{sz / 1e6:.0f} MB" if sz >= 1e6 else f"{sz / 1e3:.0f} KB")
        return {"name": r["name"], "path": r["path"], "kind": r["kind"], "size": size,
                "date": time.strftime("%Y-%m-%d", time.localtime(r["mtime"])) if r["mtime"] else "",
                "thumb": QUrl.fromLocalFile(thumb).toString() if thumb else "", "progress": min(1.0, prog)}

    def _sorted(self, rows):
        k = self._sort
        if k == "modified":
            return sorted(rows, key=lambda r: -r["mtime"])
        if k == "size":
            return sorted(rows, key=lambda r: -r["size"])
        if k == "played":
            return sorted(rows, key=lambda r: -r["last_played"])
        if k == "unwatched":   # jamais lus d'abord, puis commencés, puis terminés
            def rank(r):
                done = r["duration"] > 0 and r["position"] / r["duration"] >= 0.95
                return (2 if done else (1 if r["position"] > 0 else 0), r["name"].lower())
            return sorted(rows, key=rank)
        return sorted(rows, key=lambda r: r["name"].lower())

    def _build(self):
        lib = EntryModel.library
        rows = lib.rows if lib else []
        m, out = self._mode, []
        if m == "music":
            songs = [r for r in rows if r["kind"] == "audio"]
            if self._path.startswith("grp:"):
                _, field, value = self._path.split(":", 2)
                songs = [r for r in songs if (r[field] or "Unknown") == value]
                out = [self._entry(r) for r in self._sorted(songs)]
            elif self._group:
                groups = {}
                for r in songs:
                    groups[r[self._group] or "Unknown"] = groups.get(r[self._group] or "Unknown", 0) + 1
                out = [{"name": f"{v}  ({c})", "path": f"grp:{self._group}:{v}", "kind": "group", "thumb": "", "progress": 0.0}
                       for v, c in sorted(groups.items(), key=lambda kv: kv[0].lower())]
            else:
                out = [self._entry(r) for r in self._sorted(songs)]
        elif m == "recent":
            out = [self._entry(r) for r in sorted((r for r in rows if r["last_played"] > 0), key=lambda r: -r["last_played"])[:100]]
        elif m == "continue":
            part = [r for r in rows if r["kind"] == "video" and r["position"] > 0 and r["duration"] > 0
                    and r["position"] / r["duration"] < 0.95]
            out = [self._entry(r) for r in sorted(part, key=lambda r: -r["last_played"])[:12]]
        elif m == "listen":
            out = [self._entry(r) for r in sorted((r for r in rows if r["kind"] == "audio" and r["last_played"] > 0),
                                                   key=lambda r: -r["last_played"])[:12]]
        elif m == "playlists":
            if not self._path:
                out = [{"name": f"{pl['name']}  ({pl['count']})", "path": f"pl:{pl['id']}", "kind": "playlist", "thumb": "", "progress": 0.0}
                       for pl in lib.playlists()]
            else:
                by = {r["path"]: r for r in rows}
                for p in lib.playlist_paths(int(self._path[3:])):
                    r = by.get(p)
                    if r:
                        out.append(self._entry(r))
                    elif os.path.exists(p):
                        ext = os.path.splitext(p)[1].lower()
                        out.append({"name": os.path.basename(p), "path": p, "kind": "audio" if ext in AUDIO_EXT else "video",
                                    "thumb": "", "progress": 0.0})
        else:  # browse
            if not self._path:
                pins = sorted(lib.pins) if lib else []
                out = [{"name": os.path.basename(p) or p, "path": p, "kind": "folder", "thumb": "", "progress": 0.0, "pinned": True}
                       for p in pins if os.path.isdir(p)]
                out += [{"name": os.path.basename(p) or p, "path": p, "kind": "folder", "thumb": "", "progress": 0.0}
                        for p in (lib.roots if lib else []) if p not in pins]
            else:
                prefix = self._path.rstrip("\\/") + os.sep
                subs, files = {}, []
                for r in rows:
                    if r["dir"] == self._path:
                        files.append(r)
                    elif r["dir"].startswith(prefix):
                        first = r["dir"][len(prefix):].split(os.sep)[0]
                        subs[first] = prefix + first
                out = [{"name": n, "path": p, "kind": "folder", "thumb": "", "progress": 0.0, "pinned": p in (lib.pins if lib else ())}
                       for n, p in sorted(subs.items(), key=lambda kv: kv[0].lower())]
                out += [self._entry(r) for r in self._sorted(files)]
        if self._filter:
            f = self._filter.lower()
            out = [e for e in out if f in e["name"].lower()]
        return out

    @Slot(result="QVariantList")
    def mediaPaths(self):
        return [e["path"] for e in self._items if e["kind"] in ("video", "audio")]

    @Slot()
    def refresh(self):
        self.beginResetModel()
        self._items = self._build()
        self.endResetModel()
        self.countChanged.emit()

    # --- navigation dans les dossiers ---
    @Slot(str)
    def open(self, path):
        if path == self._path:
            return
        self._back.append(self._path)
        self._fwd.clear()
        self._path = path
        self.pathChanged.emit()
        self.refresh()

    @Slot()
    def back(self):
        if self._back:
            self._fwd.append(self._path)
            self._path = self._back.pop()
            self.pathChanged.emit()
            self.refresh()

    @Slot()
    def forward(self):
        if self._fwd:
            self._back.append(self._path)
            self._path = self._fwd.pop()
            self.pathChanged.emit()
            self.refresh()

    def _crumbs(self):
        if self._mode == "music":
            out = [{"name": "Music", "path": ""}]
            if self._path.startswith("grp:"):
                out.append({"name": self._path.split(":", 2)[2], "path": self._path})
            return out
        if self._mode == "playlists":
            out = [{"name": "Playlists", "path": ""}]
            if self._path.startswith("pl:"):
                out.append({"name": EntryModel.library.playlist_name(int(self._path[3:])), "path": self._path})
            return out
        out = [{"name": "Videos", "path": ""}]
        if not self._path:
            return out
        lib = EntryModel.library
        root = next((r for r in (lib.roots if lib else []) if self._path == r or self._path.startswith(r.rstrip("\\/") + os.sep)), None)
        if root is None:
            return out
        out.append({"name": os.path.basename(root) or root, "path": root})
        rel = self._path[len(root):].strip("\\/")
        cur = root
        for seg in [s for s in rel.split(os.sep) if s]:
            cur = os.path.join(cur, seg)
            out.append({"name": seg, "path": cur})
        return out

    def _set_mode(self, v):
        if v != self._mode:
            self._mode = v
            self.modeChanged.emit()
            self.refresh()

    def _set_filter(self, v):
        if v != self._filter:
            self._filter = v
            self.filterChanged.emit()
            self.refresh()

    def _set_group(self, v):
        if v != self._group:
            self._group = v
            self._path = ""
            self._back.clear()
            self._fwd.clear()
            self.groupChanged.emit()
            self.pathChanged.emit()
            self.refresh()

    groupChanged = Signal()
    group = Property(str, lambda self: self._group, _set_group, notify=groupChanged)

    def _set_sort(self, v):
        if v != self._sort:
            self._sort = v
            self.sortChanged.emit()
            self.refresh()

    sortKey = Property(str, lambda self: self._sort, _set_sort, notify=sortChanged)
    mode = Property(str, lambda self: self._mode, _set_mode, notify=modeChanged)
    path = Property(str, lambda self: self._path, notify=pathChanged)
    filter = Property(str, lambda self: self._filter, _set_filter, notify=filterChanged)
    count = Property(int, lambda self: len(self._items), notify=countChanged)
    crumbs = Property("QVariantList", lambda self: self._crumbs(), notify=pathChanged)
    canBack = Property(bool, lambda self: bool(self._back), notify=pathChanged)
    canForward = Property(bool, lambda self: bool(self._fwd), notify=pathChanged)
