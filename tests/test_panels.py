"""Étape 3 : ce que font les panneaux de droite, avec le vrai libVLC (sans le son)."""
import json

import pytest
from conftest import ROOT
from PySide6.QtCore import QRectF
from PySide6.QtGui import QColor, QImage, QPainter
from PySide6.QtQml import QJSEngine
from test_playback import player, wait  # noqa: F401

from settings import Settings
from video import Player, VideoItem, parse_srt, retime, write_srt


def near(a, b, tol=0.5):
    return all(abs(x - y) <= tol for x, y in zip(a, b))


def test_geometrie():
    v = VideoItem()
    src, w, h = v.layout(1000, 500, 200, 100)
    assert src == QRectF(0, 0, 200, 100) and near((w, h), (1000, 500))
    v.ratio = 1.0                       # format forcé : l'image devient carrée
    assert near(v.layout(1000, 500, 200, 100)[1:], (500, 500))
    v.ratio = 0.0
    v.turn = 90.0                       # tournée : elle tient toujours dans la fenêtre
    assert near(v.layout(1000, 500, 200, 100)[1:], (500, 250))
    v.turn = 0.0
    v.cropRatio = 1.0                   # recadrage au centre
    assert near(v.layout(1000, 500, 200, 100)[0].getRect(), (50, 0, 100, 100))
    v.cropRatio = 0.0
    v.edges = [10, 20, 30, 40]          # haut, bas, gauche, droite
    assert near(v.layout(1000, 500, 200, 100)[0].getRect(), (30, 10, 130, 70))


@pytest.mark.parametrize("flip, coin", [(0, "#ff0000"), (1, "#0000ff"), (2, "#00ff00")])
def test_symetrie(flip, coin):
    img = QImage(100, 100, QImage.Format_RGB32)
    img.fill(QColor("#ffffff"))
    p = QPainter(img)
    p.fillRect(0, 0, 50, 50, QColor("#ff0000"))
    p.fillRect(50, 0, 50, 50, QColor("#0000ff"))
    p.fillRect(0, 50, 50, 50, QColor("#00ff00"))
    p.end()
    v = VideoItem()
    v.setSize(img.size())
    v._frame = img
    v.flip = flip
    out = QImage(100, 100, QImage.Format_RGB32)
    p = QPainter(out)
    v.paint(p)
    p.end()
    assert out.pixelColor(10, 10).name() == coin


def test_vitesse_et_duree_des_sous_titres(tmp_path):
    cues = [[10, 12, "a"], [13, 14, "b\nc"]]
    assert retime(cues, 2, 0) == [[5, 6, "a"], [6.5, 7, "b\nc"]]
    assert retime(cues, 1, 3) == [[10, 13, "a"], [13, 16, "b\nc"]]        # sans recouvrir la suivante
    write_srt(tmp_path / "x.srt", cues)
    assert parse_srt(tmp_path / "x.srt") == cues


def test_reglages_venus_du_qml():
    s, js = Settings(), QJSEngine()
    s.set("eqBands", js.evaluate("[1, 2.5]"))
    s.set("fx", js.evaluate("({ sha: 1 })"))
    assert s.data["eqBands"] == [1, 2.5] and s.data["fx"] == {"sha": 1}
    assert json.loads(s._path.read_text(encoding="utf-8"))["fx"] == {"sha": 1}
    s.set("fx", {})
    s.set("eqBands", [0] * 11)


def test_file_ordre_repetition(player, clip):  # noqa: F811
    a, b, c = str(clip), str(ROOT / "test" / "tracks.mkv"), str(ROOT / "test" / "zz.mp4")
    noms = lambda: [i[1] for i in player.queueItems()]
    player.playQueue([a, b, c], 0)
    player.reverseQueue()
    assert noms() == ["zz.mp4", "tracks.mkv", "test.mp4"] and player.queueItems()[2][2]
    player.reverseQueue()
    player.toggleShuffle()
    assert noms()[0] == "test.mp4" and sorted(noms()) == ["test.mp4", "tracks.mkv", "zz.mp4"]
    player.toggleShuffle()
    assert noms() == ["test.mp4", "tracks.mkv", "zz.mp4"]
    player.removeLast()
    assert noms() == ["test.mp4", "tracks.mkv"]
    assert wait(lambda: player.queueItems()[1][3] > 0)          # durée lue sans l'ouvrir
    player.toggleRepeat()
    player.next()
    player.next()
    assert player.title == "test.mp4"


def test_noms_des_pistes(player, tmp_path):  # noqa: F811
    srt = tmp_path / "Mon film.fr.srt"
    srt.write_text("1\n00:00:00,000 --> 00:00:09,000\nBonjour\n", encoding="utf-8")
    player.open(str(ROOT / "test" / "tracks.mkv"))
    assert wait(lambda: player.playing and len(player.subtitleTracks()) >= 2)
    avant = [t["name"] for t in player.subtitleTracksNamed()]
    assert avant[0] == "None" and not any("[" in n for n in avant)
    player.addSubtitleFile(str(srt))
    assert wait(lambda: len(player.subtitleTracksNamed()) == len(avant) + 1)
    assert [t["name"] for t in player.subtitleTracksNamed() if t["external"]] == ["Mon film.fr.srt"]
    assert player.canRetime()
    player.setSubtitleTiming(2.0, 0.0)
    assert player.subtitleCues()[0][1] == 4.5
    assert wait(lambda: any(t["external"] for t in player.subtitleTracksNamed()))


def test_filtres_image_et_son(player, clip):  # noqa: F811
    d = Player.settings
    player.open(str(clip))
    assert wait(lambda: player.playing and player._item._frame is not None)

    def couleur():
        f = player._item._frame
        return f.pixelColor(40, f.height() // 2)            # bande rouge
    assert wait(lambda: couleur().red() > 200 and couleur().green() < 60)
    try:
        d.set("fx", {"sat": 0})                             # en direct
        player.applyPicture()
        assert wait(lambda: abs(couleur().red() - couleur().green()) < 12)
        d.set("fx", {"negOn": True, "cmpOn": True, "spaOn": True, "p0": 8, "widOn": True})      # au redémarrage de libVLC
        player.restyle()
        assert "--video-filter=invert" in player._args and "--spatializer-roomsize=0.8" in player._args
        assert wait(lambda: player.playing and couleur().red() < 60 and couleur().green() > 200)
        d.set("eqBands", player.eqPreset("Rock"))
        d.set("eqPreset", "Rock")
        player.applyEqualizer()
        args = player._args
        player.restyle()                                    # rien de neuf : la lecture n'est pas coupée
        assert player._args is args
    finally:
        d.set("fx", {})
        d.set("eqPreset", "None")


def test_visualiseur_seulement_pour_la_musique():
    Player.settings, avant = Settings(), Player.settings
    try:
        Player.settings.set("visualizer", "spectrum")
        assert any("effect-list=spectrum" in a for a in Player.args_for("a.mp3"))
        assert not any("effect" in a for a in Player.args_for("a.mp4"))
    finally:
        Player.settings.set("visualizer", "")
        Player.settings = avant
