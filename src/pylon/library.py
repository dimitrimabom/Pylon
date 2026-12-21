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
    return str(link) if link.exists() else None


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
            " last_played REAL DEFAULT 0, thumb TEXT DEFAULT '');")
        self._scanning = False
        self._ffmpeg = find_ffmpeg()
        self.rows = []
        self.roots = []
        self.reload()

    # --- lecture de la base en mémoire ---
    def reload(self):
        with self._lock:
            cols = "path,name,dir,kind,size,mtime,duration,position,last_played,thumb"
            self.rows = [dict(zip(cols.split(","), r)) for r in self._db.execute(f"SELECT {cols} FROM media")]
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

    @Slot(str)
    def removeFolder(self, path):
        p = to_path(path)
        with self._lock:
            self._db.execute("DELETE FROM folders WHERE path=?", (p,))
            self._db.execute("DELETE FROM media WHERE dir=? OR dir LIKE ?", (p, p + os.sep + "%"))
            self._db.commit()
        self.reload()
        self.changed.emit()

    # --- scan ---
    @Slot()
    def rescan(self):
        if self._scanning:
            return
        self._scanning = True
        self.scanningChanged.emit()
        threading.Thread(target=self._scan, daemon=True).start()

    def _scan(self):
        try:
            seen = set()
            for root in list(self.roots):
                for dirpath, _dirs, files in os.walk(root):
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
            with self._lock:
                known = [r[0] for r in self._db.execute("SELECT path FROM media")]
                for p in known:
                    if p not in seen:
                        self._db.execute("DELETE FROM media WHERE path=?", (p,))
                self._db.commit()
            self.reload()
            self.changed.emit()
            self._make_thumbs()
        finally:
            self._scanning = False
            self.scanningChanged.emit()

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
                        capture_output=True, text=True, timeout=30,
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

    # --- progression de lecture ---
    @Slot(str, float, float)
    def saveProgress(self, path, position, duration):
        if not path:
            return
        with self._lock:
            self._db.execute("UPDATE media SET position=?, duration=CASE WHEN ?>0 THEN ? ELSE duration END, last_played=? WHERE path=?",
                             (position, duration, duration, time.time(), path))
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
    NAME, PATH, KIND, THUMB, PROGRESS = (Qt.UserRole + 1 + i for i in range(5))
    modeChanged = Signal()
    pathChanged = Signal()
    filterChanged = Signal()
    countChanged = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self._mode = "browse"
        self._path = ""
        self._filter = ""
        self._items = []
        self._back, self._fwd = [], []
        if EntryModel.library:
            EntryModel.library.changed.connect(self.refresh)

    def roleNames(self):
        return {self.NAME: b"name", self.PATH: b"path", self.KIND: b"kind",
                self.THUMB: b"thumb", self.PROGRESS: b"progress"}

    def rowCount(self, parent=QModelIndex()):
        return len(self._items)

    def data(self, index, role):
        if not index.isValid():
            return None
        it = self._items[index.row()]
        return {self.NAME: it["name"], self.PATH: it["path"], self.KIND: it["kind"],
                self.THUMB: it["thumb"], self.PROGRESS: it["progress"]}.get(role)

    @staticmethod
    def _entry(r):
        thumb = r["thumb"] if r["thumb"] not in ("", "-") else ""
        prog = (r["position"] / r["duration"]) if r["duration"] > 0 and r["position"] > 0 else 0.0
        return {"name": r["name"], "path": r["path"], "kind": r["kind"],
                "thumb": QUrl.fromLocalFile(thumb).toString() if thumb else "", "progress": min(1.0, prog)}

    def _build(self):
        lib = EntryModel.library
        rows = lib.rows if lib else []
        m, out = self._mode, []
        if m == "music":
            out = [self._entry(r) for r in sorted((r for r in rows if r["kind"] == "audio"), key=lambda r: r["name"].lower())]
        elif m == "recent":
            out = [self._entry(r) for r in sorted((r for r in rows if r["last_played"] > 0), key=lambda r: -r["last_played"])[:100]]
        elif m == "continue":
            part = [r for r in rows if r["kind"] == "video" and r["position"] > 0 and r["duration"] > 0
                    and r["position"] / r["duration"] < 0.95]
            out = [self._entry(r) for r in sorted(part, key=lambda r: -r["last_played"])[:12]]
        elif m == "listen":
            out = [self._entry(r) for r in sorted((r for r in rows if r["kind"] == "audio" and r["last_played"] > 0),
                                                   key=lambda r: -r["last_played"])[:12]]
        else:  # browse
            if not self._path:
                out = [{"name": os.path.basename(p) or p, "path": p, "kind": "folder", "thumb": "", "progress": 0.0}
                       for p in (lib.roots if lib else [])]
            else:
                prefix = self._path.rstrip("\\/") + os.sep
                subs, files = {}, []
                for r in rows:
                    if r["dir"] == self._path:
                        files.append(r)
                    elif r["dir"].startswith(prefix):
                        first = r["dir"][len(prefix):].split(os.sep)[0]
                        subs[first] = prefix + first
                out = [{"name": n, "path": p, "kind": "folder", "thumb": "", "progress": 0.0}
                       for n, p in sorted(subs.items(), key=lambda kv: kv[0].lower())]
                out += [self._entry(r) for r in sorted(files, key=lambda r: r["name"].lower())]
        if self._filter:
            f = self._filter.lower()
            out = [e for e in out if f in e["name"].lower()]
        return out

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

    mode = Property(str, lambda self: self._mode, _set_mode, notify=modeChanged)
    path = Property(str, lambda self: self._path, notify=pathChanged)
    filter = Property(str, lambda self: self._filter, _set_filter, notify=filterChanged)
    count = Property(int, lambda self: len(self._items), notify=countChanged)
    crumbs = Property("QVariantList", lambda self: self._crumbs(), notify=pathChanged)
    canBack = Property(bool, lambda self: bool(self._back), notify=pathChanged)
    canForward = Property(bool, lambda self: bool(self._fwd), notify=pathChanged)
