"""Étape 4 : ce que montre le panneau de gauche, sans fenêtre."""
import os
import sqlite3

import pytest
from PySide6.QtCore import QCoreApplication

import browse
import library


def media(lib, folder, name, kind="video", **more):
    r = {"path": os.path.join(folder, name), "name": name, "dir": folder, "kind": kind, "size": 1, "mtime": 0, "duration": 100, "position": 0,
         "last_played": 0, "thumb": "-", **more}
    lib._db.execute(f"INSERT INTO media({','.join(r)}) VALUES({','.join('?' * len(r))})", list(r.values()))
    return r["path"]


@pytest.fixture
def nav(tmp_path, monkeypatch):
    QCoreApplication.instance() or QCoreApplication([])
    monkeypatch.setenv("PYLON_DATA", str(tmp_path / "data"))
    lib = library.Library()
    shows, songs = str(tmp_path / "Shows"), str(tmp_path / "My Songs")
    s01 = os.path.join(shows, "The Wand", "S01")
    for i, n in enumerate((1, 2, 10)):
        media(lib, s01, f"E{n}.mp4", mtime=i, position=90 if n == 1 else 0, last_played=5 if n == 1 else 0)
    media(lib, os.path.join(shows, "The Wand", "S02"), "E1.mp4", position=30, last_played=9)
    media(lib, os.path.join(shows, "The Wand 2"), "x.mp4")                 # nom qui commence pareil : dossier à part
    media(lib, songs, "b.mp3", "audio", title="Moon", artist="Jux", album="B", track=2, last_played=3)
    media(lib, songs, "a.mp3", "audio", title="Untangle", artist="Jux", album="A", track=1)
    media(lib, songs, "c.mp3", "audio")
    lib._db.executemany("INSERT INTO folders VALUES(?)", [(shows,), (songs,)])
    lib._db.commit()
    lib.reload()
    monkeypatch.setattr(browse.Browser, "library", lib)
    b = browse.Browser()
    b._set_live(True)
    b.lib, b.shows, b.songs, b.s01 = lib, shows, songs, s01
    yield b
    lib._db.close()


def names(b, kinds=("folder", "video", "audio", "group", "playlist")):
    return [r["name"] for r in b._rows if r["kind"] in kinds]


def crumbs(b):
    return [c["name"] for c in b._crumbs()]


def test_dossiers(nav):
    nav.go("videos")
    assert names(nav) == ["Shows"] and nav._rows[0]["name"] == "Add"        # le dossier de musique n'est pas une vidéo
    nav.go("dir:" + nav.shows)
    assert names(nav) == ["The Wand", "The Wand 2"]
    nav.go("dir:" + os.path.join(nav.shows, "The Wand"))
    assert names(nav) == ["S01", "S02"]
    nav.go("dir:" + nav.s01)
    assert names(nav) == ["E1.mp4", "E2.mp4", "E10.mp4"] and nav._count == 3
    assert crumbs(nav) == ["Videos", "Shows", "The Wand", "S01"] and nav.root == "videos"
    assert nav.back() and nav._name(nav._place) == "The Wand"
    nav.forward()
    assert nav._name(nav._place) == "S01"


def test_retour_au_bout(nav):
    assert not nav.back()
    nav.go("videos")
    assert nav.back() and not nav.back()


def test_musique(nav):
    nav.go("music")
    assert names(nav) == ["Songs", "Albums", "Artists", "Genres"] and nav._count == 4
    nav.go("songs")
    assert names(nav) == ["My Songs"]
    nav.go("sdir:" + nav.songs)
    assert names(nav) == ["c", "Moon - Jux", "Untangle - Jux"] and crumbs(nav) == ["Music", "Songs", "My Songs"]
    nav.go("albums")
    assert names(nav) == ["A", "B", "Unknown"]
    nav.go("album:Unknown")
    assert names(nav) == ["c"] and crumbs(nav) == ["Music", "Albums", "Unknown"]


@pytest.mark.parametrize("tri, attendu", [("unwatched", "E2 E10 E1"), ("watched", "E1 E2 E10"), ("newest", "E10 E2 E1"), ("oldest", "E1 E2 E10"),
                                          ("title", "E1 E2 E10"), ("title-", "E10 E2 E1"), ("uri-", "E10 E2 E1")])
def test_tris_video(nav, tri, attendu):
    nav.go("dir:" + nav.s01)
    nav._set_sort(tri)
    assert [n[:-4] for n in names(nav)] == attendu.split()


@pytest.mark.parametrize("tri, attendu", [("artist-", ["Moon - Jux", "Untangle - Jux", "c"]), ("album", ["c", "Untangle - Jux", "Moon - Jux"]),
                                          ("track", ["c", "Untangle - Jux", "Moon - Jux"]), ("track-", ["Moon - Jux", "Untangle - Jux", "c"])])
def test_tris_musique(nav, tri, attendu):
    nav.go("sdir:" + nav.songs)
    nav._set_sort(tri)
    assert names(nav) == attendu


def test_tous_les_tris_fonctionnent(nav):
    for place in ("home", "dir:" + nav.s01, "sdir:" + nav.songs, "recent"):
        nav.go(place)
        for k, _ in browse.SORTS:
            nav._set_sort(k)
            assert nav._rows


def test_accueil(nav):
    pid = nav.lib.createPlaylist("Liste", [])
    assert [r["name"] for r in nav._rows if r["kind"] == "head"] == ["Continue Watching", "Listen Again"]
    assert names(nav) == ["E1.mp4", "Moon - Jux"] and nav._count == 8        # E1 de S01, presque fini, n'est pas à reprendre
    for p in ("dir:" + nav.shows, f"pl:{pid}", "artist:Jux"):
        nav.lib.visit(p)
    assert len([r for r in nav._rows if r["kind"] == "head"]) == 5
    nav.lib.deletePlaylist(pid)
    assert len([r for r in nav._rows if r["kind"] == "head"]) == 4


def test_playlist_garde_son_ordre(nav):
    a, b = os.path.join(nav.s01, "E2.mp4"), os.path.join(nav.s01, "E1.mp4")
    pid = nav.lib.createPlaylist("Liste", [a, b])
    nav.go(f"pl:{pid}")
    assert names(nav) == ["E2.mp4", "E1.mp4"] and crumbs(nav) == ["Playlists", "Liste"]
    nav._set_sort("title-")
    assert names(nav) == ["E2.mp4", "E1.mp4"]
    nav._set_sort("oldest")
    assert names(nav) == ["E1.mp4", "E2.mp4"]
    assert nav.pathsOf("playlist", f"pl:{pid}") == [a, b]


def test_recherche(nav):
    nav.go("videos")
    nav._set_filter("e1")
    assert names(nav) == ["E1.mp4", "E1.mp4", "E10.mp4"] and nav._count == 3
    nav.go("music")
    assert nav._filter == ""
    nav._set_filter("jux")
    assert names(nav) == ["Moon - Jux", "Untangle - Jux"]


def test_glisser_un_dossier(nav):
    assert [os.path.basename(p) for p in nav.pathsOf("folder", "dir:" + os.path.join(nav.shows, "The Wand"))] == ["E1.mp4", "E2.mp4", "E10.mp4", "E1.mp4"]


def test_marquer_vu(nav):
    p = os.path.join(nav.s01, "E2.mp4")
    nav.go("dir:" + nav.s01)
    nav.lib.markWatched(p, True)
    r = nav._rows[1]
    assert nav.lib.isWatched(p) and not r["bright"] and r["progress"] == 1
    nav.lib.markWatched(p, False)
    assert not nav.lib.isWatched(p) and nav._rows[1]["bright"]


def test_avancement_sans_recharger(nav):
    nav.go("dir:" + nav.s01)
    vus = []
    nav.modelReset.connect(lambda: vus.append(1))
    nav.lib.saveProgress(os.path.join(nav.s01, "E2.mp4"), 50, 100)
    assert nav._rows[1]["progress"] == 0.5 and not vus                      # la liste ne remonte pas en haut


def test_export(nav, tmp_path):
    pid = nav.lib.createPlaylist("Été", [os.path.join(nav.s01, "E1.mp4")])
    assert nav.lib.exportPlaylist(pid, str(tmp_path / "l.m3u8"))
    assert (tmp_path / "l.m3u8").read_text(encoding="utf-8").splitlines() == ["#EXTM3U", os.path.join(nav.s01, "E1.mp4")]


def test_ancienne_base(tmp_path, monkeypatch):
    """Une base d'avant l'étape 4 gagne ses colonnes sans rien perdre."""
    monkeypatch.setenv("PYLON_DATA", str(tmp_path))
    db = sqlite3.connect(tmp_path / "library.db")
    db.execute("CREATE TABLE media(path TEXT PRIMARY KEY, name TEXT, dir TEXT, kind TEXT, size INTEGER, mtime REAL, duration REAL DEFAULT 0, position REAL DEFAULT 0,"
               " last_played REAL DEFAULT 0, thumb TEXT DEFAULT '', artist TEXT DEFAULT '', album TEXT DEFAULT '', genre TEXT DEFAULT '', tagged INTEGER DEFAULT 0)")
    db.execute("INSERT INTO media(path,name,dir,kind,position,artist,tagged) VALUES('a','a','d','audio',12,'Jux',1)")
    db.commit()
    db.close()
    for _ in range(2):
        lib = library.Library()
        r = lib.rows[0]
        assert (r["position"], r["artist"], r["title"], r["seen"]) == (12, "Jux", "", 0)
        lib._db.close()


def test_plein_ecran(nav):
    """La bibliothèque plein écran : « Add » devient un bouton, l'accueil montre plus de fichiers, artiste sur sa ligne."""
    nav.go("songs")
    assert nav.kinds()[0] == "add"
    nav._set_full(True)
    assert "add" not in nav.kinds() and nav.property("canAdd")
    nav.go("dir:" + nav.s01)
    assert not nav.property("canAdd") and nav.at(0)["seen"] and not nav.at(1)["seen"]          # E1 est presque fini
    nav.go("dir:" + nav.shows)
    assert nav.property("canAdd") == (not any(k == "video" for k in nav.kinds()))
    nav.go("home")
    song = next(nav.at(i) for i, k in enumerate(nav.kinds()) if k == "audio")
    assert (song["title"], song["sub"], song["name"]) == ("Moon", "Jux", "Moon - Jux")
    assert nav.at(999)["kind"] == ""


def test_stamp_suit_les_changements(nav):
    nav.go("dir:" + nav.s01)
    avant = nav.property("stamp")
    nav.lib.markWatched(os.path.join(nav.s01, "E2.mp4"), True)
    assert nav.property("stamp") > avant


def test_artiste_et_pochette(nav):
    assert nav.lib.about("inconnu.mp3") == {"title": "", "artist": "", "thumb": ""}
    path = next(r["path"] for r in nav.lib.rows if r["artist"])
    assert nav.lib.about(path)["artist"] == "Jux"
