"""Vignettes et forme d'onde (ffmpeg en tâche de fond), dossiers et fichiers récents."""
import subprocess

import pytest
from PySide6.QtTest import QTest

from library import Library, find_ffmpeg, natural
from preview import Preview

FF = find_ffmpeg()
besoin_ffmpeg = pytest.mark.skipif(not FF, reason="ffmpeg absent")


def attendre(ok, ms=8000):
    for _ in range(ms // 20):
        if ok():
            return True
        QTest.qWait(20)
    return False


@besoin_ffmpeg
def test_vignette_et_cache(tmp_path, clip):
    p, recu = Preview(tmp_path, FF), []
    p.thumbReady.connect(lambda *a: recu.append(a))
    assert p.thumb(str(clip), 4, 20) == ""
    assert attendre(lambda: recu)
    assert p.thumb(str(clip), 4, 20) == recu[0][2]      # la deuxième fois, elle est déjà là
    p.shutdown()


@besoin_ffmpeg
def test_forme_d_onde(tmp_path):
    son = tmp_path / "son.wav"
    # une seconde de silence, puis une seconde de son
    subprocess.run([str(FF), "-v", "error", "-f", "lavfi", "-i", "sine=440:d=2", "-af", "volume=0:enable='lt(t,1)'", str(son)], check=True)
    p, recu = Preview(tmp_path / "c", FF), []
    p.waveReady.connect(lambda *a: recu.append(a))
    p.wave(str(son))
    assert attendre(lambda: recu)
    v = list(recu[0][1])
    assert max(v[:len(v) // 3]) < 0.1 < min(v[len(v) * 2 // 3:-2])
    p.shutdown()


def test_sans_ffmpeg_ni_fichier(tmp_path, clip):
    p = Preview(tmp_path, None)
    assert p.thumb(str(clip), 1, 20) == "" and not list(p.wave(str(clip)) or [])
    p.shutdown()


def test_dossier_et_recents(tmp_path):
    for n in ("ep10.mkv", "ep2.mkv", "note.txt"):
        (tmp_path / n).write_bytes(b"x")
    lib = Library()
    assert [f[-8:].lstrip("\\/") for f in lib.mediaIn(tmp_path.as_uri())] == ["ep2.mkv", "ep10.mkv"]
    assert natural("ep2") < natural("ep10")
    assert isinstance(lib.recent(5), list)


@besoin_ffmpeg
def test_pochette_et_etiquettes(tmp_path):
    def son(nom, couleur=None):
        f = tmp_path / nom
        art = ["-f", "lavfi", "-i", f"color={couleur}:s=600x400:d=1", "-map", "0", "-map", "1", "-c:v", "mjpeg", "-frames:v", "1", "-disposition:v", "attached_pic",
               "-metadata", "title=A = B; #1", "-metadata", "artist=Été"] if couleur else []
        subprocess.run([str(FF), "-v", "error", "-f", "lavfi", "-i", "sine=440:d=1", *art, str(f)], check=True)
        return str(f)
    clair, sombre, nu = son("clair.mp3", "white"), son("sombre.mp3", "0x101010"), son("nu.mp3")
    p, recu = Preview(tmp_path / "c", FF), {}
    p.coverReady.connect(lambda f, r: recu.update({f: r}))
    assert p.cover(clair) == {}
    p.cover(sombre), p.cover(nu)
    assert attendre(lambda: len(recu) == 3)
    assert (recu[clair]["title"], recu[clair]["artist"]) == ("A = B; #1", "Été")
    assert recu[clair]["cover"] and 0.75 < recu[clair]["shade"] < 0.9     # fond clair : assombri pour que le titre se lise
    assert recu[sombre]["shade"] == 0                                    # fond sombre : laissé tel quel, comme le design
    assert recu[nu]["cover"] == "" and recu[nu]["title"] == ""
    assert p.cover(clair) == recu[clair]                                 # déjà prête la deuxième fois
    assert p.cover("http://exemple.test/son.mp3")["cover"] == ""
    p.shutdown()
