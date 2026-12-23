"""Étape 8 : les réglages agissent sur libVLC, la bibliothèque et l'ordinateur."""
import json
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, HTTPServer

import pytest
import vlc
from conftest import ROOT
from PySide6.QtTest import QTest

import system
from library import Library
from settings import DEFAULTS
from video import Player


class Fake:
    def __init__(self, **k):
        self.data = {**DEFAULTS, **k}

    def set(self, k, v):
        self.data[k] = v


@pytest.fixture
def use():
    """Pose des réglages pour la durée du test."""
    def put(**k):
        Player.settings = Library.settings = Fake(**k)
        return Player.settings
    yield put
    Player.settings = Library.settings = None


CHANGED = dict(discCache=100, liveCache=100, proxy="http://127.0.0.1:9", proxyPassword="x y", systemTrust=False, cipher="SECURE256", maxQuality=720, precise=False, deint=1,
               deintMode="yadif", gainMode="track", gainPreamp=1.5, subEncoding="Windows-1252", subFuzzy=4, clockSync=1, clockJitter=100, clockAverage=10, stats=False, hwdec="d3d11va",
               normOn=True, normLevel=2.0, spatialOn=True, postproc=4, subUnit="px", subPixels=40, subOpacity=50, subShadow=False, cmdline='--no-osd --sub-margin=12', log=True, logLevel=2)


def test_options_par_defaut_inchangees():
    a = " ".join(Player.style_from(DEFAULTS))
    for mot in ("proxy", "deinterlace", "gain", "log", "stats", "audio-filter", "video-filter", "gnutls", "synchro", "no-audio"):
        assert mot not in a, mot


def test_libvlc_accepte_toutes_les_options(tmp_path):
    args = Player.style_from({**DEFAULTS, **CHANGED, "logFile": str(tmp_path / "un journal.log")})
    assert "--http-proxy-pwd=x y" in args and "--freetype-fontsize=40" in args and "--sub-margin=12" in args and "--audio-filter=normvol:headphone" in args and "--video-filter=postproc" in args
    i = vlc.Instance("--quiet", *args)
    assert i is not None
    i.release()
    assert (tmp_path / "un journal.log").exists()


@pytest.mark.parametrize("k,v", [("videoOn", False), ("audioOn", False), ("spatialMode", "room"), ("logFormat", "html")])
def test_autres_valeurs(k, v, tmp_path):
    i = vlc.Instance("--quiet", *Player.style_from({**DEFAULTS, "spatialOn": True, "log": True, "logFile": str(tmp_path / "j.log"), k: v}))
    assert i is not None
    i.release()


def test_option_inconnue_ignoree(use):
    s = use(cmdline="--cette-option-n-existe-pas --no-osd")
    Player.style_args = Player.style_from(s.data)
    dit = []
    p = Player()
    try:
        p.message.connect(dit.append)
        assert p._instance is not None
        QTest.qWait(50)
        assert dit
    finally:
        p.shutdown()
        Player.style_args = Player.style_from(DEFAULTS)


def test_chemins_windows_dans_la_ligne_de_commande():
    assert Player.split_line(r'--logfile="C:\Mes docs\a.log" --no-osd') == [r"--logfile=C:\Mes docs\a.log", "--no-osd"]
    assert Player.split_line('--a "pas fermé') == ["--a", '"pas', "fermé"]


def lire(p, clip, n=1):
    p.playQueue([str(clip)] * n, 0)
    for _ in range(80):
        QTest.qWait(50)
        if p._was_read:
            return
    raise AssertionError("pas de lecture")


def au_bout(p):
    """Va à la fin du fichier et laisse le lecteur réagir."""
    p._mp.stop()
    p._mp.get_state = lambda: vlc.State.Ended
    p._was_read, p._ended_handled = True, False
    p._tick()
    if "get_state" in p._mp.__dict__:
        del p._mp.get_state


def test_fin_de_lecture(use, clip):
    s = use()
    p = Player()
    fini = []
    p.finished.connect(lambda: fini.append(1))
    try:
        lire(p, clip, 3)
        au_bout(p)
        assert p._qi == 1 and not fini
        s.data["stopAfter"] = True
        au_bout(p)
        assert p._qi == 1 and not fini
        s.data["stopAfter"] = False
        p.setRepeat("one")
        assert p.repeat
        au_bout(p)
        assert p._qi == 1
        p.toggleRepeat()
        assert not p.repeat and not p._one
        p._qi = 2
        au_bout(p)
        assert fini == [1]
        p.setRepeat("all")
        au_bout(p)
        assert p._qi == 0 and fini == [1]
    finally:
        p.shutdown()


def test_volume_melange_et_sous_titres(use, clip):
    s = use(maxVolume=300, shuffle=True)
    p = Player()
    try:
        p.setVolume(5)
        assert p.volume == 3.0
        s.data["maxVolume"] = 100
        p.setVolume(5)
        assert p.volume == 1.0
        noms = [f"{i}.mp4" for i in range(30)]
        p._open_file = lambda path, *a, **k: None
        p.playQueue(noms, 4)
        q = [x[0] if isinstance(x, (list, tuple)) else x for x in p._queue]
        assert p.shuffled and q[0].endswith("4.mp4") and p._qi == 0 and sorted(q) == sorted(p._order) and q[1:] != [n for n in p._order if n != q[0]]
        p.toggleShuffle()
        assert [x.rsplit("\\", 1)[-1] for x in p._queue] == noms
    finally:
        p.shutdown()


# --- bibliothèque ---
@pytest.fixture
def lib(tmp_path, clip, use):
    for n in ("Film.mp4", ".cache.mp4", "prive.mp4"):
        (tmp_path / n).write_bytes(b"x")
    (tmp_path / "Sous").mkdir()
    (tmp_path / "Sous" / "B.mp4").write_bytes(b"x")
    s = use()
    lb = Library()
    lb.addFolder(str(tmp_path))
    for _ in range(100):
        QTest.qWait(50)
        if not lb.scanning() and str(tmp_path / "Film.mp4") in lb.by_path:
            break
    yield lb, s, tmp_path
    lb.removeFolder(str(tmp_path))


def attendre(lb):
    lb.rescan()
    for _ in range(100):
        QTest.qWait(50)
        if not lb.scanning():
            return


def test_fichiers_caches_et_sous_dossiers(lib):
    lb, s, d = lib
    nom = lambda: [p.rsplit("\\", 1)[-1] for p in lb.mediaIn(str(d))]
    assert str(d / ".cache.mp4") not in lb.by_path and nom() == ["Film.mp4", "prive.mp4", "B.mp4"]
    s.data["deepFolders"] = False
    assert nom() == ["Film.mp4", "prive.mp4"]
    s.data["showHidden"] = True
    attendre(lb)
    assert str(d / ".cache.mp4") in lb.by_path and ".cache.mp4" in nom()


def test_historique(lib):
    lb, s, d = lib
    film, prive = str(d / "Film.mp4"), str(d / "prive.mp4")
    s.data["neverMatch"] = "PRIVE, *.tmp"
    lb.saveProgress(prive, 60, 100)
    lb.saveProgress(film, 60, 100)
    assert lb.savedPosition(prive) == 0 and lb.savedPosition(film) == 60 and [r[0] for r in lb.recent(5) if str(d) in r[0]] == [film]
    s.data["history"] = False
    lb.clearHistory()
    lb.saveProgress(film, 50, 100)
    assert lb.savedPosition(film) == 50 and not [r for r in lb.recent(5) if str(d) in r[0]]
    s.data.update(history=True, remember=False)
    lb.saveProgress(film, 80, 100)
    assert lb.savedPosition(film) == 50 and [r for r in lb.recent(5) if str(d) in r[0]]


# --- ordinateur ---
def test_une_seule_fenetre(tmp_path):
    s = system.System("0.1.0")
    recus = []
    s.opened.connect(recus.append)
    assert s.listen()
    rep = {}
    code = "import sys, json; sys.path.insert(0, 'src/pylon'); import system; from PySide6.QtCore import QCoreApplication; a = QCoreApplication([]); print(system.hand_over(*json.loads(sys.argv[1])))"

    def lancer(cle, chemins, **k):         # un autre processus, comme un vrai deuxième lancement
        r = subprocess.Popen([sys.executable, "-c", code, json.dumps([chemins, k])], cwd=ROOT, stdout=subprocess.PIPE, text=True)
        while r.poll() is None:
            QTest.qWait(20)
        rep[cle] = r.stdout.read().strip() == "True"
    lancer("non", [], oneWindow=False)
    lancer("fenetre", [], oneWindow=True)
    lancer("seule", ["a.mp4"], oneWindow=True, oneExplorer=False)
    lancer("fichier", ["http://x/y.mp4"], oneWindow=True, oneExplorer=True)
    s._server.close()
    lancer("personne", [], oneWindow=True)
    assert rep == {"non": False, "fenetre": True, "seule": False, "fichier": True, "personne": False}
    assert recus == [[], ["http://x/y.mp4"]]


@pytest.mark.parametrize("tag,oui", [("v0.2.0", True), ("0.1.1", True), ("v0.1.0", False), ("v0.0.9", False), ("v0.10", True), ("beta", False), ("", False)])
def test_numero_de_version(tag, oui):
    assert system.newer(tag, "0.1.0") is oui


def test_mise_a_jour(monkeypatch):
    class H(BaseHTTPRequestHandler):
        def do_GET(self):
            self.send_response(200)
            self.end_headers()
            self.wfile.write(json.dumps({"tag_name": "v9.1"}).encode())

        def log_message(self, *a):
            pass
    srv = HTTPServer(("127.0.0.1", 0), H)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    monkeypatch.setattr(system, "RELEASES", f"http://127.0.0.1:{srv.server_port}/")
    s, vu = system.System("0.1.0"), []
    s.update.connect(vu.append)
    s.checkUpdate()
    fin = time.time() + 5
    while not vu and time.time() < fin:
        QTest.qWait(30)
    srv.shutdown()
    assert vu == ["9.1"]


def test_veille_et_priorite():
    s = system.System("0.1.0")
    s.keepAwake(True)
    s.keepAwake(False)
    import ctypes
    k = ctypes.windll.kernel32
    k.GetPriorityClass.argtypes, k.GetCurrentProcess.restype = [ctypes.c_void_p], ctypes.c_void_p
    s.setPriority(-1)
    bas = k.GetPriorityClass(k.GetCurrentProcess())
    s.setPriority(0)
    assert (bas, k.GetPriorityClass(k.GetCurrentProcess())) == (0x4000, 0x20)


def test_formats_de_l_installateur():
    """« Ouvrir avec » et les applications par défaut proposent les formats que la bibliothèque connaît."""
    import re

    from library import AUDIO_EXT, VIDEO_EXT
    iss = (ROOT / "packaging" / "pylon.iss").read_text(encoding="utf-8-sig")
    for nom, attendu in (("VideoExt", VIDEO_EXT), ("AudioExt", AUDIO_EXT)):
        assert set(re.search(rf'#define {nom} "(.*)"', iss)[1].split()) == attendu


def test_page_par_defaut(monkeypatch):
    import winreg
    ouvert = []
    monkeypatch.setattr(system.os, "startfile", ouvert.append, raising=False)

    def cle(present):
        def open_key(hive, _):
            if hive != present:
                raise OSError
            return winreg.CreateKey(winreg.HKEY_CURRENT_USER, "Software")
        monkeypatch.setattr(winreg, "OpenKey", open_key)
    monkeypatch.setattr(winreg, "QueryValueEx", lambda *_: ("", 1))
    s = system.System("0")
    for present, page in ((None, None), (winreg.HKEY_CURRENT_USER, "User"), (winreg.HKEY_LOCAL_MACHINE, "Machine")):
        cle(present)
        ouvert.clear()
        assert s.canBeDefault is (page is not None)
        s.chooseDefault()
        assert ouvert == ([f"ms-settings:defaultapps?registeredApp{page}=Pylon"] if page else [])
