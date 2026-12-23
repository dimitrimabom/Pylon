"""Bibliothèque (panneau de gauche et plein écran) : un « lieu » (Home, un dossier, un album, une playlist…), ses lignes, son chemin, l'historique.

Lieux : home, home:<rubrique>, videos, dir:<dossier>, music, songs, sdir:<dossier>, albums, artists, genres,
album:<nom>, artist:<nom>, genre:<nom>, network, playlists, pl:<numéro>, recent.
"""
import os

from PySide6.QtCore import QT_TRANSLATE_NOOP as N
from PySide6.QtCore import Property, QAbstractListModel, QModelIndex, Qt, QUrl, Signal, Slot

from i18n import tr
from library import AUDIO_EXT, natural

SORTS = [("unwatched", N("Pylon", "Unwatched First")), ("watched", N("Pylon", "Watched First")), ("newest", N("Pylon", "Newest First")), ("oldest", N("Pylon", "Oldest First")),
         ("title", N("Pylon", "Title A-Z")), ("title-", N("Pylon", "Title Z-A")), ("artist", N("Pylon", "Artist A-Z")), ("artist-", N("Pylon", "Artist Z-A")),
         ("album", N("Pylon", "Album A-Z")), ("album-", N("Pylon", "Album Z-A")), ("track", N("Pylon", "Track Number Ascending")), ("track-", N("Pylon", "Track Number Descending")),
         ("uri", N("Pylon", "URI Ascending")), ("uri-", N("Pylon", "URI Descending")), ("disc", N("Pylon", "Disc Number Ascending")), ("disc-", N("Pylon", "Disc Number Descending"))]
DEFAULT_SORT = "title"
HOME = {"continue": N("Pylon", "Continue Watching"), "listen": N("Pylon", "Listen Again"), "folders": N("Pylon", "Frequently Visited Folders"),
        "lists": N("Pylon", "Frequently Visited Playlists"), "artists": N("Pylon", "Frequently Listened Artists")}
NAMES = {"home": N("Pylon", "Home"), "videos": N("Pylon", "Videos"), "music": N("Pylon", "Music"), "songs": N("Pylon", "Songs"), "albums": N("Pylon", "Albums"), "artists": N("Pylon", "Artists"),
         "genres": N("Pylon", "Genres"), "network": N("Pylon", "Network"), "playlists": N("Pylon", "Playlists"), "recent": N("Pylon", "Recent")}
GROUPS = {"albums": "album", "artists": "artist", "genres": "genre"}
UNKNOWN = N("Pylon", "Unknown")
ROLES = ["kind", "name", "path", "icon", "thumb", "progress", "bright", "first"]


def split(place):
    kind, _, value = place.partition(":")
    return kind, value


def watched(r):
    return bool(r["seen"]) or (r["duration"] > 0 and r["position"] / r["duration"] >= 0.85)


def label(r):
    """Nom affiché : le fichier pour une vidéo, « titre - artiste » pour un morceau."""
    if r["kind"] != "audio":
        return r["name"]
    if r["title"]:
        return f"{r['title']} - {r['artist']}" if r["artist"] else r["title"]
    return os.path.splitext(r["name"])[0]


def base(path):
    return os.path.basename(path.rstrip("\\/")) or path


def inside(path, folder):
    return path == folder or path.startswith(folder.rstrip("\\/") + os.sep)


def order(rows, key):
    rows = sorted(rows, key=lambda r: natural(label(r)))
    k = key.rstrip("-")
    if k == "unwatched":
        rows.sort(key=watched)
    elif k == "watched":
        rows.sort(key=lambda r: not watched(r))
    elif k == "newest":
        rows.sort(key=lambda r: -r["mtime"])
    elif k == "oldest":
        rows.sort(key=lambda r: r["mtime"])
    elif k in ("artist", "album"):
        rows.sort(key=lambda r: natural(r[k]), reverse=key.endswith("-"))
    elif k in ("track", "disc"):
        rows.sort(key=lambda r: r[k], reverse=key.endswith("-"))
    elif k == "uri":
        rows.sort(key=lambda r: natural(r["path"]), reverse=key.endswith("-"))
    elif key == "title-":
        rows.reverse()
    return rows


class Browser(QAbstractListModel):
    library = None      # fixé par main.py avant le chargement de QML
    placeChanged = Signal()
    listChanged = Signal()
    sortChanged = Signal()
    filterChanged = Signal()
    liveChanged = Signal()
    fullChanged = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self._place, self._sort, self._filter, self._live = "home", DEFAULT_SORT, "", False
        self._full, self._stamp = False, 0
        self._rows, self._count = [], 0
        self._back, self._fwd = [], []
        if self.library:
            self.library.changed.connect(self.refresh)
            self.library.progressed.connect(self.refresh)

    # --- modèle ---
    def roleNames(self):
        return {Qt.UserRole + i: n.encode() for i, n in enumerate(ROLES)}

    def rowCount(self, parent=QModelIndex()):
        return 0 if parent.isValid() else len(self._rows)

    def data(self, index, role):
        i = role - Qt.UserRole
        if index.isValid() and index.row() < len(self._rows) and 0 <= i < len(ROLES):
            return self._rows[index.row()][ROLES[i]]
        return None

    @Slot()
    def refresh(self):
        if not self._live:
            return
        rows, count = self._build()
        if [(r["kind"], r["path"]) for r in rows] != [(r["kind"], r["path"]) for r in self._rows]:
            self.beginResetModel()
            self._rows = rows
            self.endResetModel()
        elif rows != self._rows:            # mêmes lignes, autre avancement : la liste ne saute pas
            self._rows = rows
            self.dataChanged.emit(self.index(0), self.index(len(rows) - 1))
        self._count = count
        self._stamp += 1
        self.listChanged.emit()

    # --- lignes ---
    @staticmethod
    def _row(kind, name, path="", icon="", bright=False, first=False, thumb="", progress=0.0, title="", sub="", seen=False):
        return {"kind": kind, "name": name, "path": path, "icon": icon, "thumb": thumb, "progress": progress, "bright": bright, "first": first,
                "title": title or name, "sub": sub, "seen": seen}

    def _file(self, r, home=False):
        done = watched(r)
        part = min(1.0, r["position"] / r["duration"]) if r["duration"] > 0 else 0.0
        thumb = QUrl.fromLocalFile(r["thumb"]).toString() if r["thumb"] not in ("", "-") else ""
        return self._row(r["kind"], label(r), r["path"], thumb=thumb, progress=1.0 if r["seen"] else part if r["kind"] == "video" else 0.0,
                         bright=r["kind"] == "video" and not done and not home, seen=r["kind"] == "video" and done and not home,
                         title=(r["title"] or os.path.splitext(r["name"])[0]) if r["kind"] == "audio" else "", sub=r["artist"] if r["kind"] == "audio" else "")

    def _list(self, p):
        return self._row("playlist", p["name"], f"pl:{p['id']}", "playlist", True, thumb=QUrl.fromLocalFile(p["thumb"]).toString() if p["thumb"] else "")

    def _folder(self, path, kind="dir"):
        return self._row("folder", base(path), f"{kind}:{path}", "folder")

    def _media(self, kind):
        return [r for r in self.library.rows if r["kind"] == kind]

    def _tree(self, folder, media, kind):
        """Sous-dossiers puis fichiers d'un dossier, pour un seul genre de média."""
        head = folder.rstrip("\\/") + os.sep
        subs, files = set(), []
        for r in media:
            if r["dir"] == folder:
                files.append(r)
            elif r["dir"].startswith(head):
                subs.add(head + r["dir"][len(head):].split(os.sep)[0])
        out = sorted(subs, key=lambda p: natural(base(p)), reverse=self._sort == "title-")
        return [self._folder(p, kind) for p in out], [self._file(r) for r in order(files, self._sort)]

    def _roots(self, media, kind, other=()):
        """Dossiers de la bibliothèque qui contiennent ce genre de média (ou rien encore, pour les vidéos)."""
        lib, keep = self.library, []
        for p in sorted(lib.pins) + sorted((r for r in lib.roots if r not in lib.pins), key=lambda p: natural(base(p))):
            if any(inside(r["dir"], p) for r in media) or (kind == "dir" and not any(inside(r["dir"], p) for r in other)):
                keep.append(self._folder(p, kind))
        return keep

    def _chosen(self, rows):
        """Listes qui ont leur propre ordre (récents, playlist) : le tri ne joue que s'il a été choisi."""
        return rows if self._sort == DEFAULT_SORT else order(rows, self._sort)

    def _home(self, part):
        lib = self.library
        if part == "continue":
            rows = [r for r in self._media("video") if r["position"] > 0 and r["duration"] > 0 and not watched(r)]
        elif part == "listen":
            rows = [r for r in self._media("audio") if r["last_played"] > 0]
        else:
            names = {f"pl:{p['id']}": p["name"] for p in lib.playlists()} if part == "lists" else {}
            out = []
            for place in lib.frequent({"folders": "dir", "lists": "pl", "artists": "artist"}[part]):
                kind, value = split(place)
                if kind == "dir" and any(inside(value, p) for p in lib.roots):
                    out.append(self._folder(value))
                elif place in names:
                    out.append(self._row("playlist", names[place], place, "playlist"))
                elif kind == "artist":
                    out.append(self._row("group", value, place, "artist"))
            return out
        return [self._file(r, True) for r in self._chosen(sorted(rows, key=lambda r: -r["last_played"]))]

    def _paths(self, paths, names={}):
        by = self.library.by_path
        blank = {"name": "", "dir": "", "size": 0, "mtime": 0, "duration": 0, "position": 0, "last_played": 0, "thumb": "", "artist": "", "album": "",
                 "genre": "", "title": "", "track": 0, "disc": 0, "seen": 0}
        return [by.get(p) or {**blank, "path": p, "name": names.get(p) or base(p), "kind": "audio" if os.path.splitext(p)[1].lower() in AUDIO_EXT else "video"}
                for p in paths]

    def _search(self, kind, value):
        """Recherche : tout ce que contient le lieu, sous-dossiers compris."""
        root = self.root
        if kind == "playlists":
            return [self._list(p) for p in self.library.playlists()]
        if kind == "pl":
            rows = self._paths(self.library.playlist_paths(int(value)), self.library.playlist_titles(int(value)))
        elif kind == "recent":
            rows = [r for r in self.library.rows if r["last_played"] > 0]
        elif root == "network":
            rows = []
        else:
            rows = self.library.rows if root == "home" else self._media("audio" if root == "music" else "video")
            if kind in ("dir", "sdir"):
                rows = [r for r in rows if inside(r["dir"], value)]
            elif kind in GROUPS.values():
                rows = [r for r in rows if (r[kind] or UNKNOWN) == value]
        return [self._file(r) for r in order(rows, self._sort)]

    def _add(self):
        """Ce qu'on peut ajouter ici : première ligne du panneau, bouton « + » en plein écran. Rien dans un dossier de vidéos."""
        kind, value = split(self._place)
        if kind in ("network", "playlists"):
            return tr("Pylon", "Add Network Stream") if kind == "network" else tr("Pylon", "Create playlist")
        if kind == "dir" and any(r["dir"] == value for r in self._media("video")):
            return None
        return tr("Pylon", "Add") if kind in ("videos", "music", "songs", "dir", "sdir", "pl") else None

    def _build(self):
        lib = self.library
        if not lib:
            return [], 0
        kind, value = split(self._place)
        if self._filter:
            f = self._filter.lower()
            out = [r for r in self._search(kind, value) if f in r["name"].lower()]
            return out[:500], len(out)
        add, out = self._add(), []
        if self._place == "home":
            for k, name in HOME.items():
                part = self._home(k)
                if part:
                    out += [self._row("head", tr("Pylon", name), "home:" + k, first=not out)] + part[:20 if self._full else 3]
            return out, len(lib.rows)
        if kind == "home":
            out = self._home(value)
        elif kind == "videos":
            out = self._roots(self._media("video"), "dir", self._media("audio"))
        elif kind == "music":
            out = [self._row("group", tr("Pylon", NAMES[p]), p, i) for p, i in (("songs", "music"), ("albums", "album"), ("artists", "artist"), ("genres", "genre"))]
        elif kind == "songs":
            out = self._roots(self._media("audio"), "sdir")
        elif kind in ("dir", "sdir"):
            subs, files = self._tree(value, self._media("video" if kind == "dir" else "audio"), kind)
            out = subs + files
        elif kind in GROUPS:
            field = GROUPS[kind]
            names = {r[field] or UNKNOWN for r in self._media("audio")}
            out = [self._row("group", tr("Pylon", n) if n == UNKNOWN else n, f"{field}:{n}", {"albums": "album", "artists": "artist", "genres": "genre"}[kind]) for n in sorted(names, key=natural)]
        elif kind in GROUPS.values():
            out = [self._file(r) for r in order([r for r in self._media("audio") if (r[kind] or UNKNOWN) == value], self._sort)]
        elif kind == "playlists":
            out = [self._list(p) for p in lib.playlists()]
        elif kind == "pl":
            out = [self._file(r) for r in self._chosen(self._paths(lib.playlist_paths(int(value)), lib.playlist_titles(int(value))))]
        elif kind == "recent":
            rows = sorted((r for r in lib.rows if r["last_played"] > 0), key=lambda r: -r["last_played"])[:100]
            out = [self._file(r) for r in self._chosen(rows)]
        return ([self._row("add", add, icon="add")] if add and not self._full else []) + out, len(out)

    # --- déplacements ---
    def _move(self, place):
        self._place = place
        self._filter = ""
        self.filterChanged.emit()
        self.placeChanged.emit()
        self.refresh()

    @Slot(str)
    def go(self, place):
        if place == self._place:
            return
        self._back.append(self._place)
        self._fwd.clear()
        self._move(place)
        if split(place)[0] in ("dir", "pl", "artist"):
            self.library.visit(place)

    @Slot(str)
    def start(self, place):
        """Premier lieu montré, sans historique."""
        self._back.clear()
        self._fwd.clear()
        self._move(place)

    @Slot(result=bool)
    def back(self):
        if not self._back:
            return False
        self._fwd.append(self._place)
        self._move(self._back.pop())
        return True

    @Slot()
    def forward(self):
        if self._fwd:
            self._back.append(self._place)
            self._move(self._fwd.pop())

    @Slot(str, result=str)
    def placeOf(self, path):
        """Dossier d'un fichier de la bibliothèque, sinon rien."""
        r = self.library.by_path.get(path) if self.library else None
        return ("dir:" if r["kind"] == "video" else "sdir:") + r["dir"] if r else ""

    @Slot(result="QVariantList")
    def files(self):
        return [r["path"] for r in self._rows if r["kind"] in ("video", "audio")]

    @Slot(result="QStringList")
    def kinds(self):
        return [r["kind"] for r in self._rows]

    @Slot(int, result="QVariantMap")
    def at(self, i):
        return self._rows[i] if 0 <= i < len(self._rows) else self._row("", "")

    @Slot(str, str, result="QVariantList")
    def pathsOf(self, kind, path):
        """Fichiers d'une ligne ou d'un lieu : lui-même, tout le dossier, ou la playlist."""
        if kind in ("video", "audio"):
            return [path]
        k, value = split(path)
        if k == "pl":
            return self.library.playlist_paths(int(value))
        if k in ("dir", "sdir"):
            rows = [r for r in self._media("video" if k == "dir" else "audio") if inside(r["dir"], value)]
            return [r["path"] for r in sorted(rows, key=lambda r: natural(r["path"]))]
        if k in GROUPS.values():
            return [r["path"] for r in order([r for r in self._media("audio") if (r[k] or UNKNOWN) == value], "title")]
        return []

    @Slot(result="QVariantList")
    def sorts(self):
        return [{"id": k, "text": tr("Pylon", t)} for k, t in SORTS]

    def _name(self, place):
        kind, value = split(place)
        if kind == "pl":
            return self.library.playlist_name(int(value))
        if kind in ("dir", "sdir"):
            return base(value)
        if value and kind != "home" and value != UNKNOWN:
            return value
        return tr("Pylon", HOME[value] if value and kind == "home" else value or NAMES.get(kind, ""))

    def _crumbs(self):
        kind, value = split(self._place)
        trail = [self.root]
        if kind in ("dir", "sdir"):
            if kind == "sdir":
                trail.append("songs")
            top = next((p for p in sorted(self.library.roots, key=len, reverse=True) if inside(value, p)), value)
            parts = [top]
            for seg in [s for s in value[len(top):].split(os.sep) if s]:
                parts.append(os.path.join(parts[-1], seg))
            trail += [f"{kind}:{p}" for p in parts]
        else:
            if kind in GROUPS.values():
                trail.append(kind + "s")
            if self._place != trail[0]:
                trail.append(self._place)
        return [{"name": self._name(p), "place": p} for p in trail]

    @property
    def root(self):
        kind = split(self._place)[0]
        if kind == "dir":
            return "videos"
        if kind == "pl":
            return "playlists"
        return kind if kind in ("home", "videos", "network", "playlists", "recent") else "music"

    def _set_sort(self, v):
        if v != self._sort and v in dict(SORTS):
            self._sort = v
            self.sortChanged.emit()
            self.refresh()

    def _set_filter(self, v):
        if v != self._filter:
            self._filter = v
            self.filterChanged.emit()
            self.refresh()

    def _set_live(self, v):
        if v != self._live:
            self._live = v
            self.liveChanged.emit()
            self.refresh()

    def _set_full(self, v):
        if v != self._full:
            self._full = v
            self.fullChanged.emit()
            self.refresh()

    place = Property(str, lambda self: self._place, notify=placeChanged)
    section = Property(str, lambda self: self.root, notify=placeChanged)
    title = Property(str, lambda self: self._name(self._place), notify=listChanged)
    crumbs = Property("QVariantList", _crumbs, notify=placeChanged)
    canBack = Property(bool, lambda self: bool(self._back), notify=placeChanged)
    canForward = Property(bool, lambda self: bool(self._fwd), notify=placeChanged)
    count = Property(int, lambda self: self._count, notify=listChanged)
    sortKey = Property(str, lambda self: self._sort, _set_sort, notify=sortChanged)
    customSort = Property(bool, lambda self: self._sort != DEFAULT_SORT, notify=sortChanged)
    filter = Property(str, lambda self: self._filter, _set_filter, notify=filterChanged)
    full = Property(bool, lambda self: self._full, _set_full, notify=fullChanged)          # plein écran : accueil plus long, « Add » devient un bouton
    stamp = Property(int, lambda self: self._stamp, notify=listChanged)                    # change à chaque mise à jour des lignes
    canAdd = Property(bool, lambda self: bool(self.library and self._add()), notify=listChanged)
    live = Property(bool, lambda self: self._live, _set_live, notify=liveChanged)
