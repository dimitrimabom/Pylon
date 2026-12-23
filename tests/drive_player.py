"""Lance le vrai Pylon sur test/test.mp4 et s'en sert comme quelqu'un : clics, touches, menus. Appelé par test_player_ui.py."""
import faulthandler
import os
import shutil
import subprocess
import sys
import tempfile
import traceback
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
os.environ["QT_FORCE_STDERR_LOGGING"] = "1"
os.environ.setdefault("PYLON_LANG", "en")
faulthandler.dump_traceback_later(80, exit=True)      # figé (vu une fois au démarrage, jamais reproduit) : dire où, avant la limite de 90 s
BASE = tempfile.mkdtemp(prefix="pylon-tests-")         # tout ce que le parcours écrit ; effacé à la fin
tempfile.tempdir = BASE
os.environ["PYLON_DATA"] = tempfile.mkdtemp(prefix="pylon-tests-")
sys.path.insert(0, str(ROOT / "src" / "pylon"))

from PySide6.QtCore import QObject, QPoint, QPointF, Qt, Slot
from PySide6.QtGui import QGuiApplication, QWheelEvent
from PySide6.QtQml import QQmlExpression, qmlContext
from PySide6.QtTest import QTest

import main as pylon
from library import find_ffmpeg

SHOTS = os.environ.get("DRIVE_SHOTS")
MOUSE = [800, 450]          # la souris du test, à la place de celle du PC


class FakePointer(QObject):
    @Slot(result="QVariantList")
    def pos(self):
        w = QGuiApplication.topLevelWindows()
        return [w[0].x() + MOUSE[0], w[0].y() + MOUSE[1]] if w else [0, 0]


pylon.PointerInfo = FakePointer


def tools(win):
    ctx = qmlContext(win)

    def js(code):
        e = QQmlExpression(ctx, win, code)
        v = e.evaluate()
        assert not e.hasError(), e.error().toString()
        v = v[0] if isinstance(v, tuple) else v
        return v.toVariant() if hasattr(v, "toVariant") else v

    def until(code, ms=4000):
        for _ in range(ms // 40):
            if js(code):
                return True
            QTest.qWait(40)
        raise AssertionError("attendu : " + code)

    def key(k, mod=Qt.NoModifier):
        QTest.keyClick(win, k, mod)
        QTest.qWait(60)

    def move(x, y):
        MOUSE[:] = [int(x), int(y)]
        QTest.mouseMove(win, QPoint(int(x), int(y)))
        QTest.qWait(30)

    def click(x, y, b=Qt.LeftButton):
        move(x, y)
        QTest.mouseClick(win, b, Qt.NoModifier, QPoint(int(x), int(y)))
        QTest.qWait(60)

    def shot(name):
        if SHOTS:
            QTest.qWait(250)
            win.grabWindow().save(f"{SHOTS}/{name}.png")

    return js, until, key, click, move, shot


def steps(win):
    js, until, key, click, move, shot = tools(win)
    W, H = win.width(), win.height()
    until("Player.playing && Player.duration > 0")
    js("Player.setRepeat('one')")          # la vidéo ne dure que 20 s

    # barre de contrôle
    click(85, H - 27); until("!Player.playing")
    key(Qt.Key_Space); until("Player.playing")
    assert "Space" in js("win.osdLast"), js("win.osdLast")
    click(254 + (W - 682) // 2, H - 27)
    until("Math.abs(Player.position - 0.5) < 0.1")
    QTest.qWait(700)
    click(W - 292 + 44, H - 27); assert abs(js("Player.volume") - 1.0) < 0.06, js("Player.volume")
    click(W - 312, H - 27); assert js("Player.volume") == 0
    click(W - 312, H - 27); assert js("Player.volume") > 0.9

    # vignette au survol
    move(254 + (W - 682) // 4, H - 27)
    until("hoverSec > 0")
    if find_ffmpeg():
        until("hoverImage !== ''", 8000)
    shot("survol")
    move(W // 2, H // 2); QTest.qWait(50); move(W // 2, H // 2 - 5); until("hoverSec < 0")

    # menu « … » : flèches, sous-menu, retour, choix
    click(65, 20); until("mainMenu.visible")
    v = js("Player.volume")
    for _ in range(4):
        key(Qt.Key_Down)
    assert js("mainMenu.current") == 4 and js("Player.volume") == v     # les flèches ne règlent plus le volume
    key(Qt.Key_Right); until("mainMenu.child !== null && mainMenu.child.opened"); shot("menu")
    key(Qt.Key_Escape); until("!mainMenu.child.visible"); assert js("mainMenu.visible")
    key(Qt.Key_Right); until("mainMenu.child.opened")
    key(Qt.Key_Down); key(Qt.Key_Return); until("!mainMenu.visible && !mainMenu.child.visible")
    assert js("Settings.data.profile") == "Minimal", js("Settings.data.profile")
    js("profiles.apply('Default')")

    # clic dehors : tout se ferme, sans mettre en pause
    click(65, 20); until("mainMenu.opened")
    key(Qt.Key_Down); key(Qt.Key_Down); key(Qt.Key_Down); key(Qt.Key_Right); until("mainMenu.child.opened")
    click(W - 300, H - 300); until("!mainMenu.visible && !mainMenu.child.visible")
    assert js("Player.playing")

    # clic droit, sous-menu à la souris
    click(W // 2, 200, Qt.RightButton); until("contextMenu.opened")
    assert js("contextMenu.y + contextMenu.height <= height")
    x, y = js("contextMenu.x"), js("contextMenu.y")
    move(x + 100, y + 4 + 48 * 5 + 2 + 24)      # Playback
    until("contextMenu.child !== null && contextMenu.child.opened"); shot("clic_droit")
    cx, cy = js("contextMenu.child.x"), js("contextMenu.child.y")
    click(cx + 80, cy + 4 + 48 * 5 + 24)                                           # 1.5x
    until("Player.rate === 1.5 && !contextMenu.visible")
    key(Qt.Key_Equal); until("Player.rate === 1")
    click(W - 100, H - 100, Qt.RightButton); until("contextMenu.opened")            # près du bord : reste dans la fenêtre
    assert js("contextMenu.x + contextMenu.width <= width && contextMenu.y + contextMenu.height <= height")
    key(Qt.Key_Escape); until("!contextMenu.visible")

    # interface masquée : les barres reviennent au bord, ensemble, puis repartent
    key(Qt.Key_Backslash, Qt.ControlModifier); until("uiHidden && !controlBar.visible && !titleBar.visible")
    shot("masque")
    move(W // 2, H - 20); until("uiTop && uiBottom && controlBar.visible && titleBar.visible")
    move(W // 2, H // 2); until("!uiTop && !uiBottom")
    key(Qt.Key_Escape); until("!uiHidden && uiShown")

    # Continue ?
    js("resumeAt = 5"); QTest.qWait(80); shot("continue")
    click(100, win.height() - 74 - 16); until("resumeAt === 0")

    # À propos, réglages
    key(Qt.Key_F1, Qt.ShiftModifier); until("aboutDialog.opened"); shot("apropos")
    key(Qt.Key_Escape); until("!aboutDialog.visible")
    key(Qt.Key_P, Qt.ControlModifier); until("settingsDialog.opened")
    js("settingsDialog.close()")
    key(Qt.Key_S); until("!Player.hasMedia")
    shot("vide")


def steps_fullscreen(win):
    """Fenêtre normale (sans --size) : plein écran, lecture dans l'image, sous-titres sur la barre."""
    js, until, key, click, move, shot = tools(win)
    until("Player.playing && Player.duration > 0")
    key(Qt.Key_F); until("fullscreen"); QTest.qWait(200)
    W, H = win.width(), win.height()
    move(W // 2, H // 2); until("!controlBar.visible && !titleBar.visible")
    assert js("stage.x === 0 && stage.y === 0 && stage.width === width && stage.height === height")
    move(W // 2, 5); until("uiTop && uiBottom && controlBar.opacity === 1 && titleBar.opacity === 1"); shot("plein_ecran")
    move(W // 2, H // 2); until("!controlBar.visible && !titleBar.visible")
    key(Qt.Key_L); until("!fullscreen && leftShown && stage.x === leftPanel.width")          # L quitte le plein écran et ouvre la bibliothèque
    key(Qt.Key_F); until("fullscreen && !leftShown && stage.x === 0")
    key(Qt.Key_Escape); until("!fullscreen && controlBar.visible && leftShown")
    key(Qt.Key_L); until("!leftShown")
    avant = win.width()
    js("togglePip()"); until("pip && width === 480"); QTest.qWait(300); shot("pip")
    assert js("controlBar.compact")
    js("togglePip()"); until("!pip"); assert abs(win.width() - avant) <= 1
    # touche I : les barres restent, puis repartent
    if not js("fullscreen"):
        js("toggleFull()"); until("fullscreen")
    move(js("width") / 2, js("height") / 2); until("!uiTop && !uiBottom"); key(Qt.Key_I); QTest.qWait(600); assert js("uiTop && uiBottom && uiPinned")
    key(Qt.Key_I); until("!uiTop && !uiPinned"); key(Qt.Key_Escape); until("!fullscreen")


def steps_panels(win):
    """Panneaux de droite : ouverture, onglets, réglages, préréglages, file, signets, fermeture."""
    js, until, key, click, move, shot = tools(win)
    W, H = win.width(), win.height()
    until("Player.playing && Player.duration > 0")
    px = W - 420

    def at(x, y):                 # clic dans le panneau, en cotes du design
        click(px + x, js("sidePanel.y") + y)

    def drag(x1, y1, x2, y2):
        o = js("sidePanel.y")
        a, b = QPoint(px + x1, int(o + y1)), QPoint(px + x2, int(o + y2))
        QTest.mousePress(win, Qt.LeftButton, Qt.NoModifier, a)
        for i in range(1, 6):
            QTest.mouseMove(win, a + (b - a) * i / 5)
            QTest.qWait(20)
        QTest.mouseRelease(win, Qt.LeftButton, Qt.NoModifier, b)
        QTest.qWait(80)

    def typed(text):
        key(Qt.Key_A, Qt.ControlModifier)
        for c in text:
            QTest.keyClick(win, c)
        key(Qt.Key_Return)

    # pistes : la vidéo garde sa taille, le clic dehors ferme sans mettre en pause
    large = js("stage.width")
    click(W - 170, H - 27); until("panelOpen && sidePanel.group === 'tracks' && sidePanel.tab === 'audio' && panelT === 1")
    assert js("stage.width") == large and js("bars.activeItems.indexOf('audio') >= 0")
    shot("pistes")
    until("sidePanel.tracks.length >= 2")
    at(150, 128); until("sidePanel.tracks[0].current")                    # None
    at(150, 172); until("sidePanel.tracks[1].current")
    click(300, 300); until("!panelOpen"); assert js("Player.playing")
    click(W - 128, H - 27); until("panelOpen && sidePanel.tab === 'subs'")
    click(W - 128, H - 27); until("!panelOpen")                           # même icône : referme
    click(W - 128, H - 27); until("panelOpen && panelT === 1")
    at(200, 488); until("sidePanel.group === 'settings' && sidePanel.tab === 'sset'")      # Show Preferences

    # lecture
    at(60, 25); until("sidePanel.tab === 'playback'")
    at(345, 87); until("Settings.data.subBar === true && bars.syncOn")
    at(345, 87); until("Settings.data.subBar === false")
    at(345, 139); until("stats.visible"); shot("lecture")
    at(345, 139); until("!stats.visible")
    v = js("Player.position")
    at(310, 381); until("Math.abs(Player.rate - 1) > 0.2"); assert js("Player.playing")
    at(300, 333); typed("1.5"); until("Player.rate === 1.5")
    at(300, 333); QTest.keyClick(win, "9"); key(Qt.Key_Escape)
    assert js("panelOpen && Player.rate === 1.5")                         # Échap rend la valeur, sans fermer
    key(Qt.Key_Equal); until("Player.rate === 1")
    at(270, 199); QTest.qWait(200); at(230, 312); until("sidePanel.sleepLeft > 0"); js("sidePanel.sleepLeft = 0")

    # vidéo : symétrie, rotation, préréglages
    at(170, 25); until("sidePanel.tab === 'vset'")
    at(200, 175); until("video.flip === 1")
    at(300, 242); typed("90"); until("video.turn === 90"); shot("video")
    fy = js("sidePanel.height") - 83
    at(200, fy); QTest.qWait(150)
    mh = 4 * 40 + 2
    at(100, fy - 56 - mh + 20); until("Settings.data.preset === 'Custom Preset 01'")
    at(200, fy); QTest.qWait(150)
    at(100, fy - 56 - 20); until("Settings.data.preset === 'Default Preset' && video.flip === 0 && video.turn === 0")
    js("Fx.apply('Custom Preset 01')"); until("video.flip === 1 && video.turn === 90")
    js("Fx.removePreset('Custom Preset 01')"); js("Fx.apply('Default Preset')"); until("video.flip === 0")

    # filtre : libVLC est relancé une fois, la lecture reprend où elle en était
    v = js("Player.position * Player.duration")
    js("Fx.set('sha', 1, 0)"); QTest.qWait(2600)
    assert js("Player.playing") and js("Player.position * Player.duration") > v, (v, js("Player.position * Player.duration"))
    js("Fx.set('sha', 0, 0)"); QTest.qWait(1800)

    # petit menu « … » d'un préréglage
    at(200, fy); QTest.qWait(150)
    at(35, fy - 56 - 20 - 80); QTest.qWait(200); shot("prereglages")
    key(Qt.Key_Escape); key(Qt.Key_Escape)
    assert js("panelOpen && Fx.presetNames.length") == 2

    # audio : égaliseur
    at(250, 25); until("sidePanel.tab === 'aset'"); shot("audio")
    def wheel(x, y, d):
        p = QPointF(px + x, js("sidePanel.y") + y)
        QGuiApplication.sendEvent(win, QWheelEvent(p, p, QPoint(0, 0), QPoint(0, d), Qt.NoButton, Qt.NoModifier, Qt.NoScrollPhase, False))
        QTest.qWait(400)
    v = js("Player.volume")
    wheel(200, 600, -360)
    assert js("Player.volume") == v                                       # la molette fait défiler le panneau, pas le volume
    shot("audio_defile")
    js("Fx.setEq('Rock')"); assert js("Settings.data.eqBands[1]") > 0
    js("Fx.setBand(3, -5)"); assert js("Settings.data.eqPreset") == "Custom"
    js("Fx.setEq('None')")

    # file : ajout, glisser, mélange, retrait
    js("Player.addToQueue(['%s', '%s'])" % ((ROOT / "test" / "tracks.mkv").as_posix(), (ROOT / "test" / "b.mp4").as_posix()))
    key(Qt.Key_Q); until("panelOpen && sidePanel.tab === 'queue' && sidePanel.queue.length === 3"); shot("file")
    drag(34, 136, 34, 136 + 88); until("sidePanel.queue[2][1] === 'test.mp4' && sidePanel.queue[2][2]")
    at(251, 85); until("Player.repeat"); at(251, 85); until("!Player.repeat")
    at(212, 85); until("sidePanel.queue[0][1] === 'test.mp4'")
    at(292, 85); until("Player.shuffled"); at(292, 85); until("!Player.shuffled && sidePanel.queue[2][1] === 'tracks.mkv'")
    at(332, 85); until("sidePanel.queue.length === 2")
    assert js("Player.playing")

    # signets
    at(200, 25); until("sidePanel.tab === 'bookmarks'")
    at(368, 83); until("sidePanel.bookmarks.length === 1"); shot("signets")
    js("Player.seek(0.8)"); QTest.qWait(500)
    at(100, 132); until("Player.position < 0.75")
    at(332, 83); until("sidePanel.bookmarks.length === 0")
    at(330, 25); until("sidePanel.tab === 'chapters'"); shot("chapitres")
    key(Qt.Key_Escape); until("!panelOpen")


def steps_left(win):
    """Bibliothèque à côté de la vidéo : ouverture, dossiers, retour, recherche, tri, menus, glisser vers la file."""
    js, until, key, click, move, shot = tools(win)
    W, H = win.width(), win.height()
    root = Path(tempfile.mkdtemp(prefix="pylon-biblio-"))
    s01 = root / "Shows" / "The Wand" / "S01"
    s01.mkdir(parents=True)
    for n in (1, 2, 10):
        shutil.copy(ROOT / "test" / "test.mp4", s01 / f"Wand_{n}.mp4")
    until("Player.playing && Player.duration > 0")
    js(f"Library.addFolder('{(root / 'Shows').as_posix()}')")
    until("Library.mediaCount() === 3 && !Library.isScanning", 15000)

    nav, items = "leftPanel.browser", lambda: js("leftPanel.browser.files()")
    line = lambda i: 40 + 141 + 42 * i                         # milieu de la ligne i, dans la fenêtre
    # ouverture au clavier : la vidéo se rétrécit, puis au bouton
    x0 = js("stage.x")
    key(Qt.Key_L); until("leftShown && stage.x === 427 && bars.sidebarOpen"); assert js("Player.playing")
    key(Qt.Key_L); until(f"!leftShown && stage.x === {x0}")
    click(103, 20); until("leftShown"); assert js(nav + ".place") == "home"

    # dossiers : on entre, le chemin suit, retour et avance
    click(25, 111); until(nav + ".place === 'videos'"); shot("videos")
    click(200, line(1)); until(nav + ".title === 'Shows'")
    click(200, line(1)); until(nav + ".title === 'The Wand'")
    click(200, line(1)); until(nav + ".title === 'S01' && " + nav + ".count === 3"); shot("dossier")
    assert [Path(p).stem for p in items()] == ["Wand_1", "Wand_2", "Wand_10"]
    click(82, 72); until(nav + ".title === 'The Wand' && " + nav + ".canForward")
    click(118, 72); until(nav + ".title === 'S01'")
    click(145, 72); until(nav + ".title === 'Shows'")           # « ... » du chemin : le dossier d'avant
    click(82, 72); until(nav + ".title === 'S01'")

    # tri : menu, point orange, choix gardé
    click(323, 116); until("leftPanel.menu.opened"); shot("tri")
    click(200, 138 + 4 + 48 * 5 + 24); until("!leftPanel.menu.visible && Settings.data.libSort === 'title-'")
    assert Path(items()[0]).stem == "Wand_10" and js(nav + ".customSort")
    js("Settings.set('libSort', 'title')"); until("!" + nav + ".customSort")

    # recherche : les raccourcis se taisent pendant la saisie, Échap la ferme avant le panneau
    click(395, 116); until("leftPanel.searching")
    write = lambda t: [QTest.keyClick(win, c) for c in t] and QTest.qWait(60)
    write("l10")
    assert js("leftShown") and js(nav + ".filter") == "l10", js(nav + ".filter")
    for _ in range(3):
        key(Qt.Key_Backspace)
    write("10"); until(nav + ".count === 1"); shot("recherche")
    assert js("Player.playing")
    key(Qt.Key_Escape); until("!leftPanel.searching && " + nav + ".count === 3"); assert js("leftShown")

    # clic : lecture du dossier entier ; le fichier en cours est repéré
    click(200, line(1)); until("Player.title.indexOf('Wand_2') === 0 && Player.playing"); shot("lecture")
    assert js("leftShown") and js(nav + ".title") == "S01"

    # clic droit : vu / non vu, sous-menu des playlists
    click(200, line(2), Qt.RightButton); until("leftPanel.menu.opened"); shot("clic_droit_fichier")
    y = js("leftPanel.menu.y")
    click(js("leftPanel.menu.x") + 100, y + 4 + 48 + 24); until("Library.isWatched(" + nav + ".files()[2])")
    js("Library.markWatched(" + nav + ".files()[2], false)"); until("!Library.isWatched(" + nav + ".files()[2])")
    pid = js("Library.createPlaylist('Essai', [])")
    click(200, line(0), Qt.RightButton); until("leftPanel.menu.opened")
    move(js("leftPanel.menu.x") + 100, js("leftPanel.menu.y") + 4 + 48 * 3 + 24); until("leftPanel.menu.child !== null && leftPanel.menu.child.opened"); shot("sous_menu")
    click(js("leftPanel.menu.child.x") + 60, js("leftPanel.menu.child.y") + 28); until(f"Library.playlistPaths({pid}).length === 1 && !leftPanel.menu.visible")

    # glisser une ligne sur la file, puis sur la vidéo
    def drag(x1, y1, x2, y2):
        QTest.mousePress(win, Qt.LeftButton, Qt.NoModifier, QPoint(x1, y1)); QTest.qWait(30)
        for t in range(1, 9):
            QTest.mouseMove(win, QPoint(x1 + (x2 - x1) * t // 8, y1 + (y2 - y1) * t // 8)); QTest.qWait(15)
        if x2 > W // 2:
            shot("glisser")
        QTest.mouseRelease(win, Qt.LeftButton, Qt.NoModifier, QPoint(x2, y2)); QTest.qWait(60)
    key(Qt.Key_Q); until("panelOpen && sidePanel.queue.length === 3"); QTest.qWait(200)
    drag(200, line(0), W - 200, H - 300); until("sidePanel.queue.length === 4"); assert js("panelOpen")
    assert js("Player.title").startswith("Wand_2")
    key(Qt.Key_Escape); until("!panelOpen"); assert js("leftShown")
    drag(200, line(2), 900, 400); until("Player.title.indexOf('Wand_10') === 0")
    drag(200, line(0), 200, line(2)); QTest.qWait(100); assert js("Player.title").startswith("Wand_10")     # lâché dans le panneau : rien

    # playlists, menu « … », bibliothèque plein écran, plein écran
    click(25, 249); until(nav + ".place === 'playlists' && " + nav + ".count === 1"); shot("playlists")
    click(200, line(1)); until(f"{nav}.place === 'pl:{pid}' && {nav}.count === 1")
    click(359, 72); until("leftPanel.menu.opened"); shot("menu_playlist"); key(Qt.Key_Escape); until("!leftPanel.menu.visible")
    click(25, 65); until(nav + ".place === 'home'"); shot("accueil")
    click(200, 40 + 188 - 1); QTest.qWait(100); assert js("Player.playing")
    js("leftPanel.browser.go(leftPanel.browser.placeOf(Player.path))")
    key(Qt.Key_Backslash, Qt.ControlModifier); until("uiHidden && !leftShown"); key(Qt.Key_Escape); until("!uiHidden && leftShown")
    click(395, 72); until("!inPlayer && library.browser.title === 'S01'"); shot("plein_ecran")
    js("screen = 'player'"); until("leftShown")
    # retour jusqu'au bout : le panneau se ferme
    for _ in range(30):
        if not js("leftShown"):
            break
        click(82, 72)
    assert not js("leftShown")


def steps_library(win):
    """Bibliothèque plein écran : navigation, grille et liste, tri, recherche, menus, accueil, mini-lecteur."""
    js, until, key, click, move, shot = tools(win)
    W, H = win.width(), win.height()
    root = Path(tempfile.mkdtemp(prefix="pylon-biblio-"))
    s01 = root / "Shows" / "S01"
    s01.mkdir(parents=True)
    for n in range(1, 13):
        shutil.copy(ROOT / "test" / "test.mp4", s01 / f"Wand_{n}.mp4")
    shutil.copy(ROOT / "test" / "test.mp4", root / "Shows" / "Pilot.mp4")
    until("Player.playing && Player.duration > 0")
    js(f"Library.addFolder('{(root / 'Shows').as_posix()}')")
    until("Library.mediaCount() === 13 && !Library.isScanning", 20000)
    nav, nb = "library.browser", W - 32
    title = lambda t: until(f"{nav}.title === '{t}'")
    write = lambda t: [QTest.keyClick(win, c) for c in t] and QTest.qWait(80)

    # du lecteur à la bibliothèque, puis retour par le mini-lecteur
    click(165, 20); until("!inPlayer && mini.visible && video.visible"); assert js("Player.playing")
    assert js("mini.x + mini.width") == W - 6 and js("mini.y + mini.height") == H - 6
    click(W - 200, H - 230); until("inPlayer"); js("showLibrary()"); until("!inPlayer")
    click(W - 6 - 391 + 360, H - 6 - 339 + 311); until("inPlayer && panelOpen && sidePanel.tab === 'queue'"); js("showLibrary()"); until("!inPlayer")

    # glisser le mini-lecteur : coin gauche, puis droit ; il ne s'ouvre pas pour autant
    def drag(x1, x2, y):
        QTest.mousePress(win, Qt.LeftButton, Qt.NoModifier, QPoint(x1, y)); QTest.qWait(30)
        for t in range(1, 11):
            QTest.mouseMove(win, QPoint(x1 + (x2 - x1) * t // 10, y)); QTest.qWait(15)
        QTest.mouseRelease(win, Qt.LeftButton, Qt.NoModifier, QPoint(x2, y)); QTest.qWait(300)
    drag(W - 200, 250, H - 200); until("miniLeft && mini.x === 6 && !inPlayer"); shot("mini_gauche")
    drag(200, W - 250, H - 200); until(f"!miniLeft && mini.x === {W - 397} && !inPlayer")

    # clavier : le mini-lecteur n'a pas de bouton pause
    key(Qt.Key_Space); until("!Player.playing && !inPlayer"); key(Qt.Key_Space); until("Player.playing")

    # navigation : dossiers en carrés, vidéos dessous, chemin, retour, avance
    click(80, 122); until(nav + ".place === 'videos'"); shot("racine")
    click(337, 230); title("Shows"); shot("mixte")
    assert js("library.lines.map(l => l.shape).join()") == "square,wide"
    click(337, 230); title("S01"); assert not js(nav + ".canAdd")
    assert [Path(p).stem for p in js(nav + ".files()")][:3] == ["Wand_1", "Wand_2", "Wand_3"]
    click(249, 77); title("Shows"); click(285, 77); title("S01")
    key(Qt.Key_Backspace); title("Shows"); key(Qt.Key_Right, Qt.AltModifier); title("S01")
    click(330, 77); until(nav + ".place === 'videos'"); key(Qt.Key_Backspace); title("S01")

    # affichage : liste puis grille, choix gardé
    click(js("library.width") - 64 - 325 - 32, 77); until("library.menu.opened"); shot("menu_vue")
    click(js("library.menu.x") + 100, js("library.menu.y") + 4 + 48 + 24); until("Settings.data.libView === 'list' && library.lines[0].shape === 'row'"); shot("liste")
    # tri
    click(W - 64 - 325 - 76, 77); until("library.menu.opened"); shot("menu_tri")
    click(js("library.menu.x") + 100, js("library.menu.y") + 4 + 48 * 5 + 24); until(nav + ".customSort"); assert Path(js(nav + ".files()")[0]).stem == "Wand_12"
    js("Settings.set('libSort', 'title')"); until("!" + nav + ".customSort")

    # recherche : les raccourcis se taisent, Échap vide le champ
    click(W - 250, 77); until("library.typing"); write("d 1"); assert js("Player.playing && !inPlayer"); assert js(nav + ".filter") == "d 1"
    for _ in range(3):
        key(Qt.Key_Backspace)
    title("S01"); write("_12"); until(nav + ".count === 1"); shot("recherche_plein"); key(Qt.Key_Escape); until(f"!library.typing && {nav}.count === 12")
    js("Settings.set('libView', 'grid')")

    # défilement : la dernière rangée passe au-dessus du mini-lecteur
    e = QWheelEvent(QPointF(700, 400), QPointF(700, 400), QPoint(0, 0), QPoint(0, -2400), Qt.NoButton, Qt.NoModifier, Qt.NoScrollPhase, False)
    for _ in range(4):
        QGuiApplication.sendEvent(win, e); QTest.qWait(150)
    QTest.qWait(500); shot("bas")

    # clic droit, puis lecture : tout le dossier passe dans la file
    js(nav + ".go('videos')"); js(nav + ".go(" + nav + ".placeOf(" + "Library.recent(1).length ? Library.recent(1)[0][0] : ''))") if js("Library.recent(1).length") else js(nav + ".back()")
    title("S01"); QTest.qWait(300)
    click(700, 200, Qt.RightButton); until("library.menu.opened"); shot("clic_droit_plein")
    click(js("library.menu.x") + 100, js("library.menu.y") + 4 + 48 + 24); until("Library.isWatched(" + nav + ".files()[1])")
    click(700, 200); until("inPlayer && Player.title.indexOf('Wand_2') === 0 && Player.playing")
    key(Qt.Key_Q); until("sidePanel.queue.length === 12"); js("panelOpen = false")
    QTest.qWait(3300); js("showLibrary()"); until("!inPlayer")

    # accueil : reprise, dossiers fréquents, flèche d'une rubrique
    click(80, 76); until(nav + ".place === 'home'"); QTest.qWait(200); shot("accueil_plein")
    heads = js("library.lines.filter(l => l.shape === 'head').map(l => " + nav + ".at(l.at).name)"); assert "Frequently Visited Folders" in heads, heads
    click(300, 160); until(nav + ".place.indexOf('home:') === 0"); key(Qt.Key_Backspace); until(nav + ".place === 'home'")

    # playlists : créer, « + », supprimer
    pid = js("Library.createPlaylist('Essai', [Player.path])")
    click(80, 260); until(nav + ".place === 'playlists' && " + nav + ".count === 1 && " + nav + ".canAdd"); shot("playlists_plein")
    click(W - 68, 77); until("playlistDialog.visible"); js("playlistDialog.close()"); until("!playlistDialog.visible")
    click(337, 230); until(f"{nav}.place === 'pl:{pid}'")
    click(nb, 77); until("library.menu.opened"); shot("menu_playlist_plein")
    click(js("library.menu.x") + 100, js("library.menu.y") + 4 + 48 * 4 + 24); until(nav + ".place === 'playlists' && " + nav + ".count === 0")

    # réseau, arrêt de la lecture, petite fenêtre
    click(80, 214); until(nav + ".place === 'network'"); shot("reseau")
    key(Qt.Key_S); until("!Player.hasMedia && !mini.visible")
    js("Settings.set('confirm', false)")


def steps_music(win):
    """Mode musique : pochette, titre et artiste, barre avec ±15 s, panneaux, plein écran, retour à la vidéo."""
    js, until, key, click, move, shot = tools(win)
    W, H = win.width(), win.height()
    ff, d = find_ffmpeg(), Path(tempfile.mkdtemp(prefix="pylon-musique-"))
    if not ff:
        return
    img = d / "p.png"
    subprocess.run([ff, "-v", "error", "-f", "lavfi", "-i", "testsrc=s=600x600", "-frames:v", "1", str(img)], check=True)
    for name, extra in (("a.mp3", ["-i", str(img), "-map", "0", "-map", "1", "-c:v", "mjpeg", "-disposition:v", "attached_pic",
                                   "-metadata", "title=Clair de lune #1", "-metadata", "artist=Jux"]), ("b.mp3", [])):
        subprocess.run([ff, "-v", "error", "-f", "lavfi", "-i", "sine=330:d=90", *extra, str(d / name)], check=True)
    a, b = (d / "a.mp3").as_posix(), (d / "b.mp3").as_posix()
    until("Player.playing && !musicShown && video.visible")
    js(f"playMedia('{a}', ['{a}', '{b}'])")
    until("musicShown && !video.visible && Player.duration > 80 && art.cover")
    assert js("trackTitle") == "Clair de lune #1" and js("trackArtist") == "Jux"
    assert js("bars.title") == "Clair de lune #1"
    until("wave.length > 0")
    assert js("controlBar.row.items.join()") == "prev,backward15,play,forward15,next,seek,volume,audio,queue"
    shot("musique")

    # ±15 s, avec les deux boutons
    now = "Player.position * Player.duration"
    click(173, H - 27); until(now + " > 14"); click(173, H - 27); until(now + " > 29")
    click(73, H - 27); until(now + " < 22")
    click(123, H - 27); until("!Player.playing"); click(123, H - 27); until("Player.playing")
    # clic dans la forme d'onde ; le survol montre l'heure, sans image
    mid = int(js("(controlBar.row.slotOf('seek').x + 84) * Theme.s") + 400)
    click(mid, H - 27); until(now + " > 25"); assert js("hoverSec > 0 && hoverImage === ''")

    # panneaux
    click(W - 35, H - 27); until("panelOpen && sidePanel.tab === 'queue'"); click(W - 85, H - 27); until("panelIcon === 'audio'"); shot("musique_audio")
    key(Qt.Key_Escape); until("!panelOpen")
    click(103, 20); until("leftShown"); shot("musique_gauche"); click(103, 20); until("!leftShown")

    # morceau suivant, sans pochette ni étiquettes, puis retour ; le premier revient aussitôt
    click(211, H - 27); until("Player.title.indexOf('b') === 0 && art.cover === ''"); assert js("trackTitle") == "b" and js("trackArtist") == ""; shot("musique_sans")
    key(Qt.Key_P); until("trackArtist === 'Jux'")

    # mini-lecteur avec la pochette, puis un effet visuel prend sa place
    js("showLibrary()"); until("mini.visible && mini.music && mini.artist === 'Jux' && !video.visible"); shot("musique_mini"); js("screen = 'player'"); until("musicShown")
    js("Settings.set('visualizer', 'spectrum')"); until("!musicShown && video.visible"); js("Settings.set('visualizer', '')"); until("musicShown")

    move(800, 450)
    # interface masquée, puis une vidéo : tout redevient comme avant
    key(Qt.Key_Backslash, Qt.ControlModifier); until("uiHidden && !controlBar.visible && musicShown"); shot("musique_masque"); key(Qt.Key_Escape); until("!uiHidden")
    js(f"playMedia('{(ROOT / 'test' / 'test.mp4').as_posix()}')"); until("!musicShown && video.visible && controlBar.row.items.length === 9")
    key(Qt.Key_S); until("!Player.hasMedia")


def steps_dialogs(win):
    """Étape 7 : raccourcis, flux réseau, nouvelle playlist, sous-titres."""
    js, until, key, click, move, shot = tools(win)
    W, H = win.width(), win.height()

    def at(dlg, x, y):          # position dans le dialogue, en unités du design
        s = js(f"{dlg}.scale * Theme.s")
        w, h = js(f"{dlg}.width * {dlg}.scale"), js(f"{dlg}.height * {dlg}.scale")
        return (W - w) / 2 + x * s, (H - h) / 2 + y * s

    def write(t):
        for c in t:
            QTest.keyClick(win, c)
        QTest.qWait(80)

    until("Player.playing")
    # --- raccourcis : changer, doublon, effacer, rechercher, enregistrer
    js("menuAction('keys')"); until("keysDialog.opened"); D = "keysDialog"
    bottom = js("keysDialog.height / Theme.s")
    save = (978, bottom - 36)
    assert not js("keysDialog.canSave")
    click(*at(D, 534, 512)); until("keysDialog.editing === 'hot:play'"); shot("touche"); key(Qt.Key_N)
    assert js("keysDialog.keys.play") == "N" and not js("keysDialog.canSave") and js("keysDialog.clashRow.id") == "play"; shot("doublon")
    click(*at(D, *save)); assert js("keysDialog.visible")
    click(*at(D, 534, 512)); key(Qt.Key_Escape); assert js("keysDialog.visible && keysDialog.editing === ''")
    click(*at(D, 534, 512)); key(Qt.Key_W, Qt.ControlModifier); assert js("keysDialog.keys.play") == "Ctrl+W" and js("keysDialog.canSave")
    click(*at(D, 534, 245)); key(Qt.Key_Delete); assert js("keysDialog.keys.fullscreen") == ""
    click(*at(D, 893, 512)); key(Qt.Key_W); assert js("keysDialog.refused !== '' && !keysDialog.globals.play"); shot("globale")
    click(*at(D, 200, 70)); write("volume"); until("keysDialog.lines.length === 3"); shot("recherche")
    click(*at(D, *save)); until("!keysDialog.visible")
    assert js("Object.keys(Settings.data.hotkeys).sort().join()") == "fullscreen,play"
    playing = js("Player.playing"); key(Qt.Key_Space); assert js("Player.playing") == playing
    key(Qt.Key_W, Qt.ControlModifier); until("Player.playing !== " + str(playing).lower()); key(Qt.Key_W, Qt.ControlModifier)
    key(Qt.Key_F); assert not js("fullscreen")
    assert js("Hotkeys.text('play')") == "Ctrl + W"
    key(Qt.Key_Greater); key(Qt.Key_T); until("osdLast.indexOf(' / ') > 0")
    js("Settings.set('hotkeys', {})"); QTest.qWait(50); key(Qt.Key_Space); until("Player.playing !== " + str(playing).lower()); key(Qt.Key_Space); until("Player.playing")
    # Cancel ne garde rien
    js("menuAction('keys')"); until("keysDialog.opened"); click(*at(D, 534, 512)); key(Qt.Key_W); click(*at(D, 70, save[1])); until("!keysDialog.visible"); assert js("Hotkeys.keys.play") == "Space"
    # depuis les réglages : on y revient
    js("openPage('controls')"); until("settingsDialog.opened"); click(*at("settingsDialog", 864, 130)); until("keysDialog.opened"); key(Qt.Key_Escape); until("!keysDialog.visible && settingsDialog.opened"); js("settingsDialog.close()"); until("!settingsDialog.visible")

    # --- flux réseau : deux adresses, une playlist
    key(Qt.Key_N, Qt.ControlModifier); until("openDlg.opened"); assert not js("openDlg.canSave")
    path = (ROOT / "test" / "test.mp4").as_uri()
    write("http://127.0.0.1:9/a.mp4"); key(Qt.Key_Return); write("http://127.0.0.1:9/b.mp4"); assert js("openDlg.canSave"); shot("reseau_dialogue")
    click(*at("openDlg", 300, 482)); write("Ma TV"); click(*at("openDlg", 978, 595)); until("!openDlg.visible")
    until("Library.playlists().length === 1 && leftShown"); assert js("Library.playlists()[0].name") == "Ma TV"; assert js("Library.playlistPaths(Library.playlists()[0].id).length") == 2
    js("leftOpen = false")

    # --- nouvelle playlist
    js(f"libAct('newPlaylist', '', null)"); until("playlistDialog.opened"); D = "playlistDialog"
    js(f"playlistDialog.add(['{path}', '{path}'])"); assert js("playlistDialog.files.length") == 1 and not js("playlistDialog.canSave")
    write("Vacances"); assert js("playlistDialog.canSave"); shot("playlist_dialogue"); key(Qt.Key_Return); until("!playlistDialog.visible && Library.playlists().length === 2")
    js("libAct('newPlaylist', '', null)"); until("playlistDialog.opened"); assert js("playlistDialog.files.length") == 0; key(Qt.Key_Escape); until("!playlistDialog.visible")

    # --- sous-titres : une vidéo, deux fichiers, puis le dossier
    d = Path(tempfile.mkdtemp(prefix="pylon-subs-"))
    for n in ("E1", "E2"):
        shutil.copy(ROOT / "test" / "test.mp4", d / f"{n}.mp4")
    for n in ("E1_en", "E1_fr", "E2"):
        (d / f"{n}.srt").write_text("1\n00:00:01,000 --> 00:00:09,000\n" + n + "\n", encoding="utf-8")
    v = (d / "E1.mp4").as_posix()
    js(f"playMedia('{v}')"); until("Player.playing && Player.title === 'E1.mp4'")
    js("menuAction('addsub')"); until("subsDialog.opened"); D = "subsDialog"
    assert js("subsDialog.picks.map(p => p.on).join()") == "true,true,false"
    click(*at(D, 300, 176)); click(*at(D, 300, 216)); assert js("subsDialog.picks.map(p => p.on).join()") == "true,false,true"; shot("subs_fichier")
    click(*at(D, 978, js("subsDialog.height / Theme.s") - 36)); until("!subsDialog.visible")
    assert [Path(p).name for p in js(f"Library.subtitles_for('{v}')")] == ["E1_en.srt", "E2.srt"]
    until("Player.subtitleTracks().filter(t => t.id >= 0).length === 2")
    js(f"playMedia('{v}')"); until("Player.playing && Player.subtitleTracks().filter(t => t.id >= 0).length >= 2")
    js(f"libAct('editSubtitles', '{d.as_posix()}', null)"); until("subsDialog.opened")
    assert js("subsDialog.pairs.map(p => p.srtName).join()") == "E1_en.srt,E2.srt"; shot("subs_dossier")
    click(*at(D, 319, 70)); QTest.qWait(150); shot("subs_origine"); key(Qt.Key_Escape); assert js("subsDialog.visible")
    js("subsDialog.origin = 'link'; subsDialog.reload()"); shot("subs_lien"); assert not js("subsDialog.canSave")
    js("subsDialog.busy = 'http://127.0.0.1:9/x.srt'; Library.fetchSubtitle('http://127.0.0.1:9/x.srt')"); until("subsDialog.trouble !== ''", 8000)
    key(Qt.Key_Escape); until("!subsDialog.visible")
    key(Qt.Key_S); until("!Player.hasMedia")


def steps_settings(win):
    """Étape 8 : chaque réglage se change à la souris ou au clavier, et agit."""
    js, until, key, click, move, shot = tools(win)
    W, H = win.width(), win.height()
    data = lambda k: js(f"Settings.data.{k}")

    def at(x, y):
        s = js("settingsDialog.scale * Theme.s")
        return W / 2 + (x - 524) * s, H / 2 + (y - 432.5) * s

    def rows(item=None):            # lignes visibles : libellé -> ligne
        out = []
        for c in (item or js("settingsDialog.contentItem")).childItems():
            if c.isVisible():
                out += [c] if c.metaObject().className().startswith("SettingRow") else rows(c)
        return out

    def find(text):
        r = [x for x in rows() if (x.property("row").toVariant() if hasattr(x.property("row"), "toVariant") else x.property("row")).get("text") == text]
        assert len(r) == 1, (text, len(r))
        return r[0]

    def hit(text, dx=None, up=16):         # clic sur la commande d'une ligne ; dx : depuis le bord droit
        QTest.qWait(60)
        r = find(text)
        k = js("settingsDialog.scale")
        p = r.mapToScene(QPointF(r.width(), r.height()))
        over = p.y() - at(0, 850)[1]
        if over > 0 or p.y() < at(0, 90)[1]:
            js(f"settingsDialog.scroll = Math.max(0, settingsDialog.scroll + {over / k if over > 0 else (p.y() - at(0, 200)[1]) / k})")
            QTest.qWait(60)
            p = r.mapToScene(QPointF(r.width(), r.height()))
        click(p.x() - (dx if dx is not None else 34) * js("Theme.s") * k, p.y() - up * js("Theme.s") * k)
        QTest.qWait(80)

    def write(t):
        key(Qt.Key_A, Qt.ControlModifier)
        for c in t:
            QTest.keyClick(win, c)
        key(Qt.Key_Return)

    def page(p):
        js(f"settingsDialog.go('{p}')")
        QTest.qWait(80)

    until("Player.playing")
    js("Player.setRepeat('one')")       # la vidéo d'essai dure 20 s, ce parcours est plus long
    key(Qt.Key_P, Qt.ControlModifier); until("settingsDialog.opened")
    # colonne de gauche : les 11 pages, au clic ; Recording et Extensions n'y sont pas
    assert js("settingsDialog.nav.filter(n => n[0] !== '').length") == 11
    for y, p in ((173, "interface"), (221, "privacy"), (269, "controls"), (358, "playback"), (406, "video"), (454, "audio"), (502, "subtitles"), (550, "library"), (639, "network"), (687, "performance"), (125, "general")):
        click(*at(110, y)); assert js("settingsDialog.page") == p; assert rows()
    # aide du ⓘ, sur toutes les lignes qui en ont un, et aucune aide vide
    assert js("Object.keys(Prefs.real).every(p => Prefs.real[p].body.concat(Prefs.real[p].more).every(s => s.rows.every(r => r.text && r.tip !== '.' && !r.off)))")
    move(*at(420, 230)); r = find("Show confirmation and error dialogs"); p = r.mapToScene(QPointF(0, 0)); f = js("settingsDialog.scale * Theme.s"); move(p.x() + (r.childItems()[0].childItems()[1].x() + 8 * f), p.y() + 16 * f); QTest.qWait(500); shot("aide")
    # General
    hit("Theme", 160); assert data("theme") == "light"; shot("clair"); hit("Theme", 300); assert data("theme") == "dark"
    hit("Show confirmation and error dialogs"); assert data("confirm") is True
    hit("Save a log"); assert data("log") is True; QTest.qWait(1900); until("Player.playing")
    assert (Path(os.environ["PYLON_DATA"]) / "pylon.log").exists()
    hit("Save a log")
    assert not js("settingsDialog.more"); click(*at(632, 624)); until("settingsDialog.more"); shot("avance")
    hit("Additional command line options", 100); write("--no-osd"); assert data("cmdline") == "--no-osd"
    hit("Additional command line options", 100); write(" "); QTest.qWait(1900); until("Player.playing")
    # recherche : tous les mots, les options avancées aussi ; Échap vide puis ferme
    click(*at(110, 25)); [QTest.keyClick(win, c) for c in "volume"]; until("settingsDialog.searching"); QTest.qWait(150); shot("recherche")
    noms = [(x.property("row").toVariant() if hasattr(x.property("row"), "toVariant") else x.property("row"))["text"] for x in rows()]
    assert {"Maximum volume", "Startup volume", "Volume step", "Scroll wheel"} - set(noms) == {"Scroll wheel"}
    hit("Volume step", 100); write("10"); assert data("volumeStep") == 10
    js("settingsDialog.query = 'clock jitter'"); QTest.qWait(80); assert len(rows()) == 1
    js("settingsDialog.query = 'zzz'"); QTest.qWait(80); assert not rows(); shot("rien")
    click(*at(110, 25)); key(Qt.Key_Escape); assert js("settingsDialog.query === '' && settingsDialog.visible")
    # Controls
    page("controls"); hit("Short skip", 100); write("20 s"); assert js("Settings.data.skips.join()") == "3,20,60,300" and js("Hotkeys.rows.find(r => r.id === 'seek:10').text") == "Jump forward 20 seconds"
    js("Settings.set('hotkeys', { play: 'W' })"); hit("Reset all shortcuts", 100); until("confirmDialog.opened"); shot("confirmer"); key(Qt.Key_Escape); until("!confirmDialog.visible"); assert js("Hotkeys.keys.play") == "W"
    hit("Reset all shortcuts", 100); until("confirmDialog.opened"); click(W / 2 + 190 * f, H / 2 + 59 * f); until("!confirmDialog.visible"); assert js("Hotkeys.keys.play") == "Space"
    hit("Scroll wheel", 100); until("uiMenuOpen || true"); QTest.qWait(200); shot("liste"); key(Qt.Key_Escape); assert js("settingsDialog.visible")
    js("Settings.set('wheelAction', 'seek'); Settings.set('doubleAction', 'mute'); Settings.set('clickAction', 'none')")
    # Playback, Video
    page("playback"); hit("Default playback speed", 40, 41); assert data("speed") > 1.5; js("Settings.set('speed', 1)")
    hit("Default audio track", 100); write("a2"); assert data("audTrack") == "2"; js("Settings.set('audTrack', '')")
    page("video"); hit("Brightness", 60); assert js("Fx.get('bri', 1)") > 1.4; js("Settings.set('confirm', false)"); hit("Reset picture"); assert js("Fx.get('bri', 1)") == 1
    # Audio : volume, égaliseur
    page("audio"); hit("Maximum volume", 3, 41); assert data("maxVolume") == 300
    hit("Equalizer"); assert data("eqPreset") == "Flat"
    b = [x for x in rows() if x.childItems()[0].childItems()[-1].height() > 300 * js("Theme.s")][0]; js("settingsDialog.scroll = 760"); QTest.qWait(80); p = b.mapToScene(QPointF(0, 0))
    click(p.x() + (22 + 68 + 30) * f, p.y() + 120 * f); assert data("eqPreset") == "Custom" and js("Settings.data.eqBands[1]") > 8; shot("egaliseur"); mem = js("Settings.data.eqBands.join()")
    hit("Equalizer"); assert data("eqPreset") == "None"; hit("Equalizer"); assert js("Settings.data.eqBands.join()") == mem; hit("Equalizer")
    js("settingsDialog.scroll = 0"); QTest.qWait(80); hit("Startup volume", 100); QTest.qWait(50); assert data("volumeMode") == "fixed"; write("40"); assert data("startVolume") == 0.4
    # Subtitles, Library, Network
    page("subtitles"); hit("Size values", 60); assert data("subUnit") == "px"; hit("Font size", 100); write("60"); assert data("subPixels") == 60; hit("Size values", 260); assert data("subUnit") == "rel"
    hit("Text color", 200); write("ff0000"); assert data("subColor") == "#FF0000"
    page("library"); hit("Apply to files opened from the file manager"); assert data("oneExplorer") is False
    hit("Only allow one Pylon window"); hit("Apply to files opened from the file manager"); assert data("oneExplorer") is True
    page("network"); hit("Network streams", 100); assert data("netCache") == 1000
    js("Prefs.setCaching('custom')"); hit("Network streams", 100); write("2500 ms"); assert data("netCache") == 2500 and js("Prefs.caching") == "custom"
    js("Prefs.setCaching('high')"); assert js("Prefs.caching") == "high" and data("fileCache") == 1000
    click(*at(1018, 25)); until("!settingsDialog.visible"); QTest.qWait(2500); until("Player.playing")
    # la souris sur la vidéo suit les réglages
    until("Player.playing && Player.position > 0.02 && Player.position < 0.5", 15000)       # loin du moment où elle reboucle
    playing = js("Player.playing"); click(W / 2, H / 2); assert js("Player.playing") == playing
    t = js("Player.position * Player.duration")
    QGuiApplication.sendEvent(win, QWheelEvent(QPointF(W / 2, H / 2), QPointF(W / 2, H / 2), QPoint(0, 0), QPoint(0, 120), Qt.NoButton, Qt.NoModifier, Qt.NoScrollPhase, False)); until("osdLast.indexOf('+20') === 0")
    v = js("Player.volume"); key(Qt.Key_Up); assert abs(js("Player.volume") - v - 0.1) < 0.011
    js("Player.setVolume(3)"); assert js("Player.volume") == 3 and js("bars.volume") == 1
    until("Settings.data.lastVolume === 3", 3000)
    # fenêtre : au-dessus des autres, nom du fichier, interface masquée au départ, erreurs dans une fenêtre
    js("Settings.set('onTop', true)"); assert win.flags() & Qt.WindowStaysOnTopHint; js("Settings.set('onTop', false)"); assert not win.flags() & Qt.WindowStaysOnTopHint
    js("Settings.set('titleFile', false)"); assert win.title() == "Pylon" and js("bars.title") == "Pylon"; js("Settings.set('titleFile', true)")
    film = (ROOT / "test" / "test.mp4").as_posix()
    js("Settings.set('compact', true)"); js(f"playMedia('{film}')"); assert js("uiHidden"); js("uiHidden = false; Settings.set('compact', false)")
    until("Player.playing && Player.videoSize().length === 2"); w, h = js("Player.videoSize()"); js(f"fitVideo({int(w)}, {int(h)})"); QTest.qWait(80)
    assert abs((win.width() - 20 * js("Theme.s")) / (win.height() - 95 * js("Theme.s")) - w / h) < 0.02 or win.width() == 720 or win.height() == 420, (win.width(), win.height(), w, h)
    js("Settings.set('confirm', true)"); js("playMedia('C:/absent/rien.mp4')"); until("confirmDialog.opened", 6000); assert not js("confirmDialog.buttons"); shot("erreur"); key(Qt.Key_Escape)
    # un autre lancement confie un fichier : ajouté à la file, ou lu
    js(f"playMedia('{film}')"); until("Player.playing"); js("Settings.set('oneEnqueue', true)"); n = js("Player.queueItems().length"); js(f"System.opened(['{film}'])"); assert js("Player.queueItems().length") == n + 1
    js("Settings.set('whenDone', 'library')"); js("Player.finished()"); assert not js("inPlayer")
    # Customize et Profiles restent dans le menu « … »
    js("menuAction('page:customize')"); until("bars.editing && inPlayer"); key(Qt.Key_Escape); until("!bars.editing && !inPlayer")


def steps_custom(win):
    """Étape 10 : personnaliser les barres en glissant les éléments, puis les profils."""
    js, until, key, click, move, shot = tools(win)
    W, H = win.width(), win.height()
    until("Player.playing && Player.duration > 0"); js("Player.setRepeat('one')")
    order = lambda row: js(f"bars.shown.{row}.join()")
    ROW = {"top": "titleBar.row", "upper": "controlBar.upperRow", "lower": "controlBar.row"}
    CY = {"top": 20, "upper": H - 81, "lower": H - 27}

    def spot(row, i):
        o = f"{ROW[row]}.slots[{ROW[row]}.items.indexOf('{i}')]" if isinstance(i, str) else f"{ROW[row]}.slots[{i}]"
        return js(f"({o}.x + {o}.w / 2) * Theme.s"), CY[row]

    def tile(name):                 # case de la boîte
        k = js(f"bars.palette(bars.shown, false).indexOf('{name}')"); assert k >= 0, name
        n = js("bars.palette(bars.shown, false).length")
        y = 127 + sum(120 if js(f"bars.palette(bars.shown, false).slice({r * 9}, {min(n, r * 9 + 9)}).some(i => bars.small.indexOf(i) < 0)") else 116 for r in range(int(k) // 9)) + 16
        box = "customizer.children[1]"
        p = [js(f"{box}.x + {box}.width / 2 + ({77 + 110 * (int(k) % 9)} - 524) * Theme.s * {box}.scale"), js(f"{box}.y + {box}.height / 2 + ({y} - 327) * Theme.s * {box}.scale")]
        return p

    def pull(a, b, stop=None):
        a, b = QPoint(int(a[0]), int(a[1])), QPoint(int(b[0]), int(b[1]))
        QTest.mousePress(win, Qt.LeftButton, Qt.NoModifier, a)
        for i in range(1, 7):
            QTest.mouseMove(win, a + (b - a) * i / 6); QTest.qWait(15)
        if stop:
            shot(stop)
        QTest.mouseRelease(win, Qt.LeftButton, Qt.NoModifier, b); QTest.qWait(60)

    start = js("JSON.stringify(bars.standard)")
    # clic droit sur la barre : mode édition, la lecture continue, les boutons ne répondent plus
    click(300, H - 45, Qt.RightButton); until("bars.editing"); assert js("Player.playing && !keysFree && !customizer.changed")
    assert js("controlBar.height") == 108 * js("Theme.s")
    click(*spot("lower", "play")); click(W // 2, 80); assert js("Player.playing && bars.editing"); shot("perso0")
    # l'exemple du design : la barre de lecture monte, un espace la remplace
    pull(spot("lower", "seek"), (W // 2, H - 81), "perso_glisse")
    assert order("upper") == "seek" and order("lower") == "prev,play,next,spacer,volume,audio,subs,settings,queue" and js("customizer.changed")
    pull(tile("spacer"), (10, H - 27)); assert order("lower").startswith("spacer,prev,play,next,spacer"), order("lower")
    assert abs(spot("lower", "play")[0] - W / 2) < 1
    pull(spot("top", "title"), (12, H - 27)); assert order("lower").startswith("title,spacer") and "title" not in order("top")
    pull(tile("favorite"), (spot("lower", "title")[0] + 80, H - 27)); assert order("lower").startswith("title,favorite,spacer"), order("lower")
    # refus : pas de barre de lecture en haut ; lâcher sur la vidéo ne change rien
    avant = js("JSON.stringify(bars.shown)")
    pull(spot("upper", "seek"), (W // 2, 20)); pull(spot("lower", "queue"), (60, H // 2)); assert js("JSON.stringify(bars.shown)") == avant
    # dans la boîte : enlevé, et repris de la boîte
    pull(spot("lower", "audio"), (W // 2, H // 2)); assert "audio" not in order("lower") and js("bars.palette(bars.shown, false).indexOf('audio')") > 0
    pull(tile("audio"), (spot("lower", "subs")[0] - 8, H - 27)); assert "volume,audio,subs" in order("lower"), order("lower")
    shot("perso1")
    # Échap pendant un glisser l'annule ; une seconde fois, tout est rendu
    key(Qt.Key_Escape); until("!bars.editing"); assert js("JSON.stringify(bars.shown)") == start and not js("Settings.data.layout")
    # Save : gardé dans un profil à soi, les profils fournis ne changent pas
    js("menuAction('page:customize')"); until("bars.editing")
    pull(spot("lower", "seek"), (W // 2, H - 81)); pull(tile("forward10"), (spot("lower", "queue")[0] - 8, H - 27)); pull(spot("top", "menu"), (10, H - 27))
    key(Qt.Key_Return); until("!bars.editing"); assert js("Settings.data.profile") == "Custom" and js("bars.layout.upper.join()") == "seek"
    assert js("stage.height") == H - (41 + 108) * js("Theme.s"); shot("perso2")
    # la nouvelle barre marche : lecture, saut, survol, menu ouvert vers le haut
    click(W // 2, H - 81); until("Math.abs(Player.position - 0.5) < 0.12"); move(W // 3, H - 81); until("hoverSec > 0"); move(W // 2, 200)
    js("Player.seek(0.1)"); QTest.qWait(400); click(*spot("lower", "forward10")); until("Player.position > 0.45")
    click(*spot("lower", "menu")); until("mainMenu.opened"); assert js("mainMenu.y + mainMenu.height") <= H - 107; key(Qt.Key_Escape); until("!mainMenu.visible")
    # profils : créer, passer de l'un à l'autre, supprimer
    js("menuAction('newProfile')"); until("profileDialog.opened"); assert not js("profileDialog.canSave")
    for c in "Movies":
        QTest.keyClick(win, c)
    shot("profil_nouveau"); key(Qt.Key_Return); until("Settings.data.profile === 'Movies'")
    js("Settings.set('accent', '#19A234')"); js("menuAction('profile:Default')"); assert js("JSON.stringify(bars.layout)") == start and js("Settings.data.accent") == "#38BDF8"
    js("menuAction('profile:Movies')"); assert js("Settings.data.accent") == "#19A234" and js("bars.layout.upper.join()") == "seek"
    js("openMainMenu()"); until("mainMenu.opened"); js("mainMenu.openChild(4, true)"); until("mainMenu.child.opened"); shot("profils")
    row = js("mainMenu.child.items.findIndex(i => i.id === 'profile:Movies')")
    click(js("mainMenu.child.x") + 100, js("mainMenu.child.y") + (4 + 48 * row + 24) * js("Theme.s"), Qt.RightButton); until("confirmDialog.opened"); key(Qt.Key_Escape); until("!confirmDialog.visible")
    assert js("profiles.own('Movies')"); js("confirmDialog.ask('x', 'Delete', () => profiles.remove('Movies')); confirmDialog.saved()"); js("confirmDialog.close()")
    assert not js("profiles.own('Movies')") and js("Settings.data.profile") == "Default"
    # favoris, boutons sans clavier, noms trop longs, petites fenêtres
    assert not js("favorite"); js("barAction('favorite')"); until("favorite"); js("barAction('favorite')"); until("!favorite")
    for a in ("shuffle", "repeat", "shuffle", "repeat", "zoom", "bookmarks", "chapters", "rightbar", "speed", "replay", "backward10"):
        js(f"barAction('{a}')"); QTest.qWait(40)
    js("panelOpen = false")
    every = js("bars.catalog.filter(i => i !== 'seek').concat(['title', 'folder'])")
    js(f"bars.draft = null; Settings.set('layout', {{ top: bars.standard.top, upper: {[str(i) for i in every]}, lower: ['play', 'seek', 'volume'] }})"); QTest.qWait(100); shot("perso_plein")
    for r in ROW.values():
        assert js(f"{r}.slots.every((p, i) => p.x + p.w <= {r}.unit - {r}.tail + 1 && (i === 0 || p.w === 0 || p.x >= {r}.slots[i - 1].x + {r}.slots[i - 1].w - 0.01))"), r


def steps_welcome(win):
    """Étape 9 : le premier lancement, à la souris puis au clavier."""
    js, until, key, click, move, shot = tools(win)
    W, H = win.width(), win.height()
    f = js("Theme.s") * min(1, W / js("1090 * Theme.s"), H / js("759 * Theme.s"))
    at = lambda x, y: (W / 2 + (x - 545) * f, H / 2 + (y - 379.5) * f)
    step = lambda: js("onboarding.step")
    media = Path(os.environ["PYLON_DATA"]) / "Mes films"
    media.mkdir()
    shutil.copy(ROOT / "test" / "test.mp4", media / "Film.mp4")

    def folder(text):
        click(*at(480, 551)); key(Qt.Key_A, Qt.ControlModifier); key(Qt.Key_Delete)
        for c in text:
            QTest.keyClick(win, c)

    assert js("showOnboarding") and step() == 0 and not js("Settings.data.onboarded")
    shot("accueil0")
    # ce qui est dessous ne répond pas : ni raccourcis, ni menu, ni bibliothèque
    key(Qt.Key_P, Qt.ControlModifier); assert not js("settingsDialog.visible")
    click(65 * js("Theme.s"), 20 * js("Theme.s")); assert not js("uiMenuOpen")
    key(Qt.Key_Escape); assert js("showOnboarding")
    # un dossier qui n'existe pas retient sur l'écran ; un bon dossier passe
    folder("C:/absent/rien"); click(*at(978, 687)); assert step() == 0 and js("osdLast") == "This folder does not exist"
    folder(media.as_posix()); click(*at(978, 687)); assert step() == 1
    # thème et couleur : visibles tout de suite, gardés
    for x, n, clair in ((389, "light", True), (545, "dark", False)):
        click(*at(x, 344)); assert js("Settings.data.theme") == n and js("Theme.light") is clair
        if clair:
            shot("accueil1")
    n = js("Theme.accents.length")
    ordre = [9, 1, 2, 3, 4, 5, 6, 7, 8, 0]      # bleu en premier, orange en dernier
    for i in range(n):
        click(*at(73 + 640 / (n - 1) * i, 687)); assert js(f"Qt.colorEqual(Theme.accent, Theme.accents[{ordre[i]}].value)"), i
    # l'aperçu n'est qu'une image : ses boutons ne font rien
    vis = win.visibility(); click(*at(1060, 30)); click(*at(64, 598)); assert win.visibility() == vis and win.isVisible() and step() == 1
    click(*at(870, 687)); assert step() == 0
    key(Qt.Key_Return); key(Qt.Key_Return); assert step() == 2; shot("accueil2")
    assert js("Library.folders().length") == 0      # rien n'est ajouté avant la fin
    click(*at(870, 687)); assert step() == 1
    click(*at(978, 687)); click(*at(978, 687)); assert not js("showOnboarding") and js("Settings.data.onboarded") is True
    assert [Path(p) for p in js("Library.folders()")] == [media]
    key(Qt.Key_P, Qt.ControlModifier); until("settingsDialog.opened"); js("settingsDialog.close()")      # les raccourcis reviennent
    # chaque touche annoncée existe vraiment
    assert js("""['Space', 'F', 'Left', 'Right', 'Up', 'Down', '<', '>', 'Q', ',', '.', 'L', 'V', 'B'].every(k => Hotkeys.rows.some(r => r.key === k || (r.also || []).indexOf(k) >= 0))""")


def steps_keys(win):
    """Sans la souris : Tab, flèches, Espace, Entrée, touche Menu. Le cadre suit et la souris l'efface."""
    js, until, key, click, move, shot = tools(win)
    from PySide6.QtGui import QAccessible

    def name():
        i = win.activeFocusItem()
        a = QAccessible.queryAccessibleInterface(i) if i else None
        return a.text(QAccessible.Text.Name) if a else ""

    def tab(back=False):
        key(Qt.Key_Tab, Qt.ShiftModifier if back else Qt.NoModifier)

    def to(what, back=False, most=70):
        seen = []
        for _ in range(most):
            tab(back)
            assert js("Focus.shown"), f"rien d'encadré après {seen[-3:]}"
            seen.append(name())
            if what in seen[-1]:
                return
        raise AssertionError(f"« {what} » hors d'atteinte : {seen}")

    until("Player.playing && Player.duration > 0"); js("Player.setRepeat('one')")
    move(800, 450)
    assert not js("Focus.shown")
    # barre : bouton lecture, volume aux flèches ; ailleurs Espace garde son rôle
    to("Pause"); shot("k_lecture"); key(Qt.Key_Space); until("!Player.playing"); assert name() == "Play"
    key(Qt.Key_Return); until("Player.playing")
    to("Volume"); v = js("Player.volume"); key(Qt.Key_Up); until(f"Player.volume > {v}"); key(Qt.Key_Down)
    move(810, 455); until("!Focus.on"); assert not js("Focus.shown")
    key(Qt.Key_Space); until("!Player.playing"); key(Qt.Key_Space); until("Player.playing")
    # Maj+Tab revient en arrière
    to("Volume"); tab(); after = name(); tab(True); assert name() == "Volume" and after != "Volume"
    # menu principal : ouvert au clavier, Tab y descend, Échap rend la main
    js("openMainMenu()"); QTest.qWait(150); c = js("mainMenu.current"); tab(); assert js("mainMenu.current") != c and js("mainMenu.opened")
    key(Qt.Key_Escape); until("!mainMenu.visible")
    # file : flèches, déplacement, retrait, touche Menu
    two = [Path(tempfile.gettempdir()) / f"piste {n}.mp4" for n in "XY"]
    for f in two:
        shutil.copy(ROOT / "test" / "test.mp4", f)
    js("openPanel('queue')"); QTest.qWait(350)
    js(f"Player.addToQueue(['{two[0].as_uri()}', '{two[1].as_uri()}'])"); until("sidePanel.queue.length === 3")
    to("test.mp4"); key(Qt.Key_Down); assert name().startswith("piste X"), name(); shot("k_file")
    key(Qt.Key_Down, Qt.AltModifier); QTest.qWait(150); assert name().startswith("piste X") and js("sidePanel.queue[2][1]").startswith("piste X")
    key(Qt.Key_Delete); until("sidePanel.queue.length === 2"); QTest.qWait(150); assert js("Focus.shown"), "le cadre est perdu après un retrait"
    js("panelOpen = false"); QTest.qWait(350)
    # réglages : la boîte retient Tab, les pages se parcourent aux flèches
    js("settingsDialog.open()"); QTest.qWait(300)
    seen = []
    for _ in range(60):
        tab(); assert js("Focus.shown")
        seen.append(name())
        assert js("Focus.within(Focus.item, settingsDialog.contentItem.parent)"), "Tab sort des réglages : " + name()
        if name() == js("settingsDialog.nav.find(n => n[0] === settingsDialog.page)[1]"):
            break
    else:
        raise AssertionError(f"pages des réglages hors d'atteinte : {seen}")
    shot("k_reglages"); p = js("settingsDialog.page"); key(Qt.Key_Down); key(Qt.Key_Space); until(f"settingsDialog.page !== '{p}'")
    key(Qt.Key_Escape); until("!settingsDialog.visible")
    # raccourcis : une case se règle au clavier
    js("keysDialog.open()"); QTest.qWait(300); tab(); tab(); tab(); assert js("Focus.shown"); shot("k_raccourcis"); js("keysDialog.close()"); QTest.qWait(250)
    # plein écran : Tab ramène les barres et elles restent
    js("uiHidden = true"); until("edgeMode"); js("(uiTop = false, uiBottom = false, uiShown = false)"); QTest.qWait(200)
    tab(); QTest.qWait(300); assert js("uiShown && Focus.shown && keyOnBars"), (name(), js("[edgeMode, uiShown, Focus.on, Focus.shown, keyOnBars, inPlayer, panelOpen, leftOpen, keyReveal].join()")); QTest.qWait(3500); assert js("uiShown")
    move(700, 400); js("uiHidden = false"); QTest.qWait(300)
    # personnaliser : déplacer, changer de rangée, ranger
    js("startCustomize()"); QTest.qWait(300); d = js("JSON.stringify(bars.draft)")
    for _ in range(30):
        tab()
        if js("Focus.item && Focus.item.fixed === false"):
            break
    assert js("Focus.item.fixed === false"); shot("k_personnaliser")
    key(Qt.Key_Right); QTest.qWait(100); assert js("Focus.shown") and js("JSON.stringify(bars.draft)") != d
    d = js("JSON.stringify(bars.draft)"); key(Qt.Key_Delete); QTest.qWait(100); assert js("JSON.stringify(bars.draft)") != d
    js("customizer.cancelAll()"); QTest.qWait(200)
    # bibliothèque : menu de côté, dossier, menu d'un élément
    root = Path(tempfile.mkdtemp(prefix="pylon-biblio-")) / "Shows"; root.mkdir()
    for n in ("A", "B", "C"):
        shutil.copy(ROOT / "test" / "test.mp4", root / f"{n}.mp4")
    js(f"Library.addFolder('{root.as_posix()}')"); until("Library.mediaCount() === 3 && !Library.isScanning", 15000)
    js("showLibrary()"); QTest.qWait(300)
    js("library.open('home')"); QTest.qWait(200); to("Home"); key(Qt.Key_Down); assert name() == "Videos", name(); key(Qt.Key_Return); until("library.browser.place === 'videos'")
    to("Shows"); key(Qt.Key_Return); until("library.browser.title === 'Shows'"); QTest.qWait(200)
    to("A.mp4"); shot("k_biblio"); key(Qt.Key_Right); assert name() == "B.mp4", name(); key(Qt.Key_Menu); QTest.qWait(200); shot("k_menu"); key(Qt.Key_Escape); QTest.qWait(150)
    key(Qt.Key_Return); until("inPlayer && Player.title.startsWith('B')")
    # accueil : Tab n'atteint pas ce qui est derrière
    js("(onboarding.step = 1, showOnboarding = true)"); QTest.qWait(300)
    for _ in range(12):
        tab(); assert js("Focus.shown && Focus.within(Focus.item, onboarding)"), name()
    shot("k_accueil")


def steps_check(win):
    """Tous les écrans l'un après l'autre : textes coupés ou superposés, zones cliquables sans clavier, éléments sans nom.
    À lancer aussi en français : PYLON_LANG=fr python tests/drive_player.py controle"""
    js, until, key, click, move, shot = tools(win)
    from PySide6.QtCore import QRectF
    from PySide6.QtGui import QAccessible
    from PySide6.QtQuick import QQuickItem
    found, seen = [], [0]

    def kind(i):
        return i.metaObject().className().split("_QML")[0].split("QQuick")[-1]

    def where(i):
        out = []
        while i is not None and len(out) < 5:
            if "_QML" in i.metaObject().className() or i.objectName():
                out.append(kind(i))
            i = i.parentItem()
        return "<".join(out)

    def look(name):
        QTest.qWait(350)
        texts, areas, stops, plates = [], [], [], []
        layers = [i for i in win.contentItem().childItems() if i.isVisible() and i.opacity() > 0]
        pops = [i for i in layers if kind(i) == "Overlay"]
        tops = [p for o in pops for p in o.childItems() if p.isVisible() and kind(p) == "PopupItem"]
        page = QRectF(0, 0, win.width(), win.height())

        def walk(i, clip, layer):
            if not i.isVisible() or i.opacity() < 0.05:
                return
            r = i.mapRectToScene(QRectF(0, 0, i.width(), i.height()))
            if i.clip():
                clip = clip.intersected(r)
            t = i.property("text")
            if i.inherits("QQuickText") and t and clip.contains(r.center()):
                w, h = i.property("contentWidth"), i.property("contentHeight")
                texts.append((i, i.mapRectToScene(QRectF(0, (i.height() - h) / 2, w, h)), layer, t))
            if i.inherits("QQuickRectangle") and i.property("color").alpha() > 40 and clip.contains(r.center()):
                plates.append((i, r, layer))
            if i.inherits("QQuickMouseArea") and i.isEnabled() and i.property("enabled") and kind(i.parentItem()) not in ("PTextField", "ValueField") and clip.contains(r.center()):
                areas.append((i, r))
            if i.activeFocusOnTab() and i.isEnabled() and i.property("enabled") and clip.contains(r.center()):
                stops.append(i)
            for c in i.childItems():
                walk(c, clip, layer)
        for i in (tops[-1:] or [l for l in layers if kind(l) != "Overlay"]):
            walk(i, page, i)
        seen[0] += len(texts)
        for i, r, layer, t in texts:
            if i.property("truncated"):
                found.append(f"{name} : coupé « {t[:70]} » ({where(i)})")
            box = i.parentItem()                      # le fond le plus proche
            for _ in range(3):
                if box is not None and not box.inherits("QQuickRectangle"):
                    box = box.parentItem()
            if box is not None and box.inherits("QQuickRectangle") and box.width() > 0:
                b = box.mapRectToScene(QRectF(0, 0, box.width(), box.height()))
                if b.contains(r.center()) and (r.right() > b.right() - 2 or r.left() < b.left() + 2):
                    found.append(f"{name} : déborde « {t[:70]} » ({where(i)})")
        for k, (i, r, layer, t) in enumerate(texts):
            for j, q, other, u in texts[k + 1:]:
                o = r.intersected(q)
                if layer == other and o.width() > 2 and o.height() > 5:
                    found.append(f"{name} : superposés « {t[:40]} » / « {u[:40]} » ({where(i)})")
        for i, r, layer, t in texts:                  # un texte qui passe sous un bouton ou un cadre voisin
            for b, q, other in plates:
                if layer == other and q.width() > 8 and r.left() < q.left() - 8 and r.right() > q.left() + 1 and r.center().y() > q.top() and r.center().y() < q.bottom() and not b.isAncestorOf(i):
                    found.append(f"{name} : touche un cadre « {t[:60]} » ({where(i)} / {where(b)})")
                    break
        for i, r in areas:
            if name == "personnaliser" and kind(i) == "MouseArea" and i.height() == 40 or r.width() == 400 and r.height() > 500:
                continue                              # case vide qui ne bouge pas ; fond du panneau qui arrête les clics
            if r.width() > win.width() * 0.6 or r.height() > win.height() * 0.6 or r.width() < 7 or r.height() < 7 or i.activeFocusOnTab():
                continue
            up, ok = i.parentItem(), False
            for _ in range(4):
                if up is None:
                    break
                ok = ok or up.activeFocusOnTab() or any(c.activeFocusOnTab() for c in up.childItems() if c is not i and c.inherits("QQuickMouseArea")) or kind(up) == "ListView" and kind(up.parentItem()) == "PopupItem"
                up = up.parentItem()
            if not ok:
                found.append(f"{name} : souris seulement, {round(r.width())}x{round(r.height())} à {round(r.x())},{round(r.y())} ({where(i)})")
        for i in stops:
            a = QAccessible.queryAccessibleInterface(i)
            if i.property("text") is not None and a is not None and a.state().passwordEdit:
                continue
            if a is None or not a.text(QAccessible.Text.Name).strip(" ,"):
                found.append(f"{name} : sans nom ({where(i)})")
        shot("c_" + name)

    def player_screens():
        look("lecteur")
        for tab in ["playback", "vset", "aset", "sset", "video", "audio", "subs", "queue", "bookmarks", "chapters"]:
            js(f"openPanel('{tab}')"); look("panneau_" + tab)
        js("panelOpen = false")
        js("openLeft('home')"); look("gauche"); js("leftOpen = false")
        js("openMainMenu()"); look("menu")
        n = js("mainMenu.items.length")
        for i in range(n):
            if js(f"!!mainMenu.items[{i}].items"):
                js(f"mainMenu.openChild({i}, false)"); look(f"menu_{i}")
        js("mainMenu.close()"); QTest.qWait(200)

    def other_screens():
        js("settingsDialog.open()")
        for p in js("settingsDialog.nav.map(n => n[0]).filter(n => n !== '')"):
            for more in ("false", "true"):
                js(f"(settingsDialog.go('{p}'), settingsDialog.more = {more})"); look(f"reglages_{p}_{more}")
        js("settingsDialog.close()"); QTest.qWait(200)
        for d, name in (("keysDialog.open()", "raccourcis"), ("openDialog()", "flux"), ("playlistDialog.open()", "playlist"), ("subsDialog.forFile(Player.path)", "sous_titres"),
                        ("aboutDialog.open()", "a_propos"), ("profileDialog.start(profiles.names())", "profil"), ("confirmDialog.ask('?', 'OK', () => {})", "confirmation")):
            js(d); look(name); key(Qt.Key_Escape); QTest.qWait(200)
        js("startCustomize()"); look("personnaliser"); js("customizer.cancelAll()")
        js("showLibrary()"); look("bibliotheque")
        for p in ("videos", "music", "network", "playlists", "recent"):
            js(f"library.open('{p}')"); look("biblio_" + p)
        for step in range(3):
            js(f"(onboarding.step = {step}, showOnboarding = true)"); look(f"accueil_{step}")

    until("Player.playing && Player.duration > 0"); js("Player.setRepeat('one')")
    move(800, 450)
    if "2" not in PART:
        player_screens()
    if "1" not in PART:
        other_screens()
    for f in dict.fromkeys(found):
        print("-", f)
    print(len(set(found)), "à regarder,", seen[0], "textes vus")
    if "strict" in PART:
        assert not found


def run():
    code = 1
    try:
        win = QGuiApplication.topLevelWindows()[0]
        win.requestActivate()
        QTest.qWait(300)
        (steps_keys if CLAVIER else steps_check if CONTROLE else steps_welcome if ACCUEIL else steps_custom if PERSO else steps_settings if REGLAGES else steps_fullscreen if ECRAN else steps_dialogs if DIALOGUES else steps_library if BIBLIO else steps_music if MUSIQUE else steps_left if GAUCHE else steps_panels if PANNEAUX else steps)(win)
        print("PARCOURS OK")
        code = 0
    except Exception:
        traceback.print_exc()
    QGuiApplication.instance().aboutToQuit.emit()
    sys.stdout.flush(); sys.stderr.flush()
    # Pylon tient encore ses fichiers ouverts : un petit programme efface le dossier une fois celui-ci fermé
    subprocess.Popen([sys.executable, "-c", "import shutil, sys, time\nfor _ in range(20):\n    time.sleep(0.5); shutil.rmtree(sys.argv[1], ignore_errors=True)", BASE],
                     cwd=ROOT, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, creationflags=0x08000000)
    os._exit(code)


QGuiApplication.exec = staticmethod(run)
ECRAN = "ecran" in sys.argv
PANNEAUX = "panneaux" in sys.argv
GAUCHE = "gauche" in sys.argv
BIBLIO = "biblio" in sys.argv
MUSIQUE = "musique" in sys.argv
DIALOGUES = "dialogues" in sys.argv
REGLAGES = "reglages" in sys.argv
ACCUEIL = "accueil" in sys.argv
PERSO = "perso" in sys.argv
CONTROLE = "controle" in sys.argv
CLAVIER = "clavier" in sys.argv
PART = sys.argv[2:]          # controle [1|2] [strict] : une moitié des écrans ; échec s'il reste quelque chose
sys.argv = ["pylon"] + ([] if ACCUEIL else [str(ROOT / "test" / "test.mp4")]) + ([] if ECRAN else ["--size", "1600x900"])
pylon.main()
