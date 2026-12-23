"""Étape 7 : raccourcis, sous-titres associés, flux réseau, playlists avec vignette, sans fenêtre."""
import ctypes
import os
import sqlite3
import threading
import time
from http.server import BaseHTTPRequestHandler, HTTPServer

import pytest
from PySide6.QtCore import QCoreApplication, Qt
from PySide6.QtGui import QImage

import library
import net
from globalkeys import CTRL, SHIFT, GlobalKeys, to_windows

SRT = b"1\n00:00:01,000 --> 00:00:02,000\nBonjour\n"


@pytest.fixture
def lib(tmp_path, monkeypatch):
    monkeypatch.setenv("PYLON_DATA", str(tmp_path / "data"))
    QCoreApplication.instance() or QCoreApplication([])
    return library.Library()


@pytest.fixture
def web():
    pages = {"/tv.m3u": b"#EXTM3U\n#EXTINF:-1 tvg-id=\"x\",Chaine, 1\nhttp://h/1.ts\n#EXTINF:-1,Deux\nsous/2.ts\n",
             "/live.m3u8": b"#EXTM3U\n#EXT-X-TARGETDURATION:6\n#EXTINF:6,\nseg1.ts\n",
             "/a%20b.srt": SRT, "/dl": SRT, "/page.srt": b"<!DOCTYPE html><html>", "/gros.srt": b"x" * 5_000_100}

    class H(BaseHTTPRequestHandler):
        def do_GET(self):
            self.send_response(200 if self.path in pages else 404)
            self.end_headers()
            try:
                self.wfile.write(pages.get(self.path, b""))
            except OSError:
                pass

        def log_message(self, *a):
            pass
    s = HTTPServer(("127.0.0.1", 0), H)
    threading.Thread(target=s.serve_forever, daemon=True).start()
    yield f"http://127.0.0.1:{s.server_port}"
    s.shutdown()


def test_listes_reseau(web):
    assert net.expand(web + "/tv.m3u") == [("http://h/1.ts", "Chaine, 1"), (web + "/sous/2.ts", "Deux")]
    assert net.expand(web + "/live.m3u8") == [(web + "/live.m3u8", "")]          # direct : libVLC s'en charge
    assert net.expand(web + "/absent.m3u") == [(web + "/absent.m3u", "")]
    assert net.expand("rtsp://x/y") == [("rtsp://x/y", "")]


def test_sous_titres_par_adresse(web, tmp_path):
    assert os.path.basename(net.fetch_subtitle(web + "/a%20b.srt", tmp_path)) == "a b.srt"
    p = net.fetch_subtitle(web + "/dl", tmp_path)
    assert p.endswith("dl.srt") and open(p, "rb").read() == SRT
    for bad in ("/page.srt", "/gros.srt"):
        with pytest.raises(ValueError):
            net.fetch_subtitle(web + bad, tmp_path)
    with pytest.raises(ValueError):
        net.fetch_subtitle("file:///C:/Windows/win.ini", tmp_path)


def test_plusieurs_sous_titres(lib, tmp_path):
    v = tmp_path / "v"
    v.mkdir()
    for n in ("Film_1.mp4", "Film_10.mp4", "Show.S01E02.mkv", "Film_1.srt", "Film_1_fr.srt", "Film_10.srt", "autre s01e02.srt"):
        (v / n).write_bytes(b"x")
    pairs = {p["name"]: p["srtName"] for p in lib.pairSubtitles("folder", str(v), "", [])}
    assert pairs == {"Film_1.mp4": "Film_1.srt", "Film_10.mp4": "Film_10.srt", "Show.S01E02.mkv": "autre s01e02.srt"}
    film = str(v / "Film_1.mp4")
    assert [c["name"] for c in lib.subtitleChoices(film, str(v)) if c["on"]] == ["Film_1.srt", "Film_1_fr.srt"]
    a, b, c = (str(v / n) for n in ("Film_1.srt", "Film_1_fr.srt", "Film_10.srt"))
    lib.setSubtitles(film, [a, b, c], [a, b])
    assert lib.subtitles_for(film) == [a, b]
    lib.saveSubtitles([{"video": film, "srt": c}])
    assert lib.subtitles_for(film) == [c, a, b] and lib.subtitle_for(film) == c
    lib.setSubtitles(film, [a, b], [])           # c, d'un autre dossier, n'était pas montré : il reste
    assert lib.subtitles_for(film) == [c]
    pid = lib.createPlaylist("L", [film, "http://h/x.ts"])
    assert [p["srtName"] for p in lib.pairSubtitles("playlist", str(pid), "", [])] == ["Film_1.srt", ""]


def test_ancienne_base(tmp_path, monkeypatch):
    d = tmp_path / "data"
    d.mkdir()
    srt = tmp_path / "a.srt"
    srt.write_bytes(SRT)
    db = sqlite3.connect(d / "library.db")
    db.executescript("CREATE TABLE subs(video TEXT PRIMARY KEY, srt TEXT); CREATE TABLE playlists(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT);"
                     "CREATE TABLE playlist_items(pl_id INTEGER, path TEXT, pos INTEGER); INSERT INTO playlists(name) VALUES('Vieille');")
    db.execute("INSERT INTO subs VALUES(?,?)", (r"C:\v\film.mp4", str(srt)))
    db.commit()
    db.close()
    monkeypatch.setenv("PYLON_DATA", str(d))
    for _ in range(2):                           # la migration ne se fait qu'une fois
        lib = library.Library()
        assert lib.subtitles_for(r"C:\v\film.mp4") == [str(srt)]
        assert lib.playlists()[0]["name"] == "Vieille" and lib.playlists()[0]["thumb"] == ""


def test_playlist_reseau_et_vignette(lib, tmp_path):
    img = tmp_path / "i.png"
    QImage(900, 500, QImage.Format_RGB32).save(str(img))
    pid = lib.createPlaylist("P", ["http://h/a/1.ts"], img.as_uri(), ["Chaine"])
    assert lib.playlistPaths(pid) == ["http://h/a/1.ts"] and lib.playlist_titles(pid) == {"http://h/a/1.ts": "Chaine"}
    thumb = lib.playlists()[0]["thumb"]
    assert os.path.exists(thumb) and img.exists()
    lib.deletePlaylist(pid)
    assert not os.path.exists(thumb) and img.exists()


def test_touches():
    QCoreApplication.instance() or QCoreApplication([])
    k = GlobalKeys()
    m = lambda *a: sum(x.value for x in a)
    ctrl, shift, alt = Qt.ControlModifier, Qt.ShiftModifier, Qt.AltModifier
    assert k.sequence(Qt.Key_Shift, m(shift)) == ""
    assert k.sequence(Qt.Key_B, m(ctrl, shift)) == "Ctrl+Shift+B"
    assert k.sequence(Qt.Key_Greater, m(shift)) == ">"
    assert k.sequence(Qt.Key_Backslash, m(ctrl, alt)) == "\\"          # AltGr
    assert k.sequence(Qt.Key_Left, m(shift, Qt.KeypadModifier)) == "Shift+Left"
    assert k.sequence(Qt.Key_Escape, 0) == "Esc"
    assert to_windows("F") is None and to_windows("Shift+F") is None and to_windows("Space") is None
    assert to_windows("Ctrl+Shift+F") == (CTRL | SHIFT, ord("F")) and to_windows("F9") == (0, 0x78)
    assert to_windows("Ctrl+Space") == (CTRL, 0x20) and to_windows("Media Next") == (0, 0xB0)


def test_touche_globale_prise_puis_rendue():
    app = QCoreApplication.instance() or QCoreApplication([])
    a, b, lost, got = GlobalKeys(), GlobalKeys(), [], []
    a.pressed.connect(got.append)
    b.refused.connect(lost.extend)
    a.apply({"play": "Ctrl+Alt+Shift+F11"})
    b.apply({"play": "Ctrl+Alt+Shift+F11"})
    for _ in range(20):
        app.processEvents()
    assert lost == ["Ctrl+Alt+Shift+F11"]
    ctypes.windll.user32.PostThreadMessageW(a._tid, 0x0312, 1, 0)      # comme si Windows signalait la touche
    for _ in range(50):
        app.processEvents()
        time.sleep(0.01)
    assert got == ["play"]
    b.stop()
    a.stop()
    lost.clear()
    b.apply({"play": "Ctrl+Alt+Shift+F11"})
    b.stop()
    for _ in range(20):
        app.processEvents()
    assert lost == []
