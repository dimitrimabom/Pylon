"""Étape 0 : bugs de lecture. Les tests de lecture utilisent le vrai libVLC, sans le son."""
import shutil
import time

import pytest
import vlc
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication

from library import Library, media_path
from settings import Settings
from video import Player, VideoItem


def wait(cond, secs=8):
    end = time.time() + secs
    while time.time() < end:
        QGuiApplication.processEvents()
        if cond():
            return True
        time.sleep(0.02)
    return False


@pytest.fixture
def player(monkeypatch):
    real = Player.style_from
    monkeypatch.setattr(Player, "style_from", staticmethod(lambda d: real(d) + ["--aout=dummy"]))
    monkeypatch.setattr(Player, "settings", Settings())
    monkeypatch.setattr(Player, "style_args", ["--aout=dummy"])
    p = Player()
    p.attach(VideoItem())
    yield p
    p.shutdown()


NAMES = ["Film #1.mp4", "100% vrai.mp4", "a%20b.mp4", "été 2.mp4"]


@pytest.mark.parametrize("name", NAMES)
def test_noms_speciaux(player, clip, tmp_path, name):
    f = tmp_path / name
    shutil.copy(clip, f)
    player.open(QUrl.fromLocalFile(str(f)).toString(QUrl.FullyEncoded))
    assert player.path == str(f) and player.title == name
    assert wait(lambda: player.playing)


def test_m3u_et_sous_titres_noms_speciaux(player, clip, tmp_path):
    f = tmp_path / "Film #1.mp4"
    shutil.copy(clip, f)
    lst = tmp_path / "liste #1.m3u"
    lst.write_text(f"{f.name}\nhttp://exemple.test/a%20b.mp4\n", encoding="utf-8")
    assert player.loadM3u(QUrl.fromLocalFile(str(lst)).toString(QUrl.FullyEncoded)) == 2
    assert player._queue == [str(f), "http://exemple.test/a%20b.mp4"]
    assert wait(lambda: player.playing)
    srt = tmp_path / "sous #1.srt"
    srt.write_text("1\n00:00:00,000 --> 00:00:09,000\nBonjour\n", encoding="utf-8")
    assert player.addSubtitleFile(QUrl.fromLocalFile(str(srt)).toString(QUrl.FullyEncoded))
    assert wait(lambda: len(player.subtitleTracks()) >= 2)


@pytest.mark.parametrize("url", ["http://a.b/c%20d.mp4#t=3", "rtsp://cam/1", "udp://@:1234"])
def test_adresses_reseau_intactes(url):
    assert media_path(url) == url


def test_reprise_depuis_une_url(tmp_path):
    lib = Library()
    f = tmp_path / "Film #1.mp4"
    lib._db.execute("INSERT INTO media(path,name) VALUES(?,?)", (str(f), f.name))
    url = QUrl.fromLocalFile(str(f)).toString(QUrl.FullyEncoded)
    lib.saveProgress(url, 120.0, 600.0)
    assert lib.savedPosition(url) == 120.0
    assert lib.savedPosition(str(f)) == 120.0
    assert lib.savedPosition(str(f).replace("\\", "/")) == 120.0


@pytest.mark.parametrize("contenu", [None, b"", b"pas une video" * 50])
def test_fichier_illisible_passe_au_suivant(player, clip, tmp_path, contenu):
    if contenu is not None:
        (tmp_path / "absent.mp4").write_bytes(contenu)
    said = []
    player.message.connect(said.append)
    player.playQueue([str(tmp_path / "absent.mp4"), str(clip)], 0)
    assert wait(lambda: player._qi == 1 and player.playing)
    assert said == ["Can't play absent.mp4"]


def test_dernier_fichier_illisible(player, tmp_path):
    said = []
    player.message.connect(said.append)
    player.open(str(tmp_path / "absent.mp4"))
    assert wait(lambda: said)
    wait(lambda: False, 0.7)
    assert len(said) == 1          # un seul message, pas un par passage


def test_restyle_garde_format_et_sous_titres(player, clip, tmp_path):
    srt = tmp_path / "ajout.srt"
    srt.write_text("1\n00:00:00,000 --> 00:00:09,000\nBonjour\n", encoding="utf-8")
    player.open(str(clip))
    assert wait(lambda: player.playing)
    player.setAspect("4:3")
    assert player.addSubtitleFile(str(srt))
    assert wait(lambda: len(player.subtitleTracks()) >= 2)
    n = len(player.subtitleTracks())
    Player.settings.set("subSize", 20)      # sans changement, restyle ne coupe pas la lecture
    player.restyle()
    assert abs(player._item.ratio - 4 / 3) < 0.001
    assert wait(lambda: len(player.subtitleTracks()) == n)
    player.open(str(clip))         # autre ouverture : les ajouts à la main ne suivent pas
    assert player._extra_subs == []


@pytest.mark.parametrize("a,b,qi,expect", [(1, 0, 2, 2), (0, 2, 2, 1), (2, 0, 2, 0), (0, 1, 2, 2), (2, 1, 0, 0)])
def test_deplacer_avec_doublons(player, a, b, qi, expect):
    player._queue, player._qi = ["A", "B", "A"], qi
    player.moveInQueue(a, b)
    assert player._qi == expect


def test_capture_de_l_image(tmp_path, monkeypatch):
    """Snapshot : un fichier par appui, rien sans image."""
    import video
    monkeypatch.setattr(video.QStandardPaths, "writableLocation", staticmethod(lambda where: str(tmp_path)))
    v = VideoItem()
    assert v.snapshot("Film") == ""
    v._frame = video.QImage(8, 6, video.QImage.Format_RGB32)
    assert v.snapshot("a:b") and v.snapshot("a:b")
    assert sorted(p.name for p in (tmp_path / "Pylon").iterdir()) == ["a_b 1.png", "a_b 2.png"]


def test_favoris():
    lib = Library()
    a, b = "C:/essai/fav a.mp4", "C:/essai/fav b.mp4"
    assert not lib.isFavorite(a) and lib.toggleFavorite(a) and lib.toggleFavorite(b) and lib.isFavorite(a)
    pid = [p["id"] for p in lib.playlists() if p["name"] == "Favorites"]
    assert len(pid) == 1 and len(lib.playlist_paths(pid[0])) == 2
    assert lib.toggleFavorite(a) is False and not lib.isFavorite(a) and lib.isFavorite(b)
    lib.deletePlaylist(pid[0])
