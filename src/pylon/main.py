"""Point d'entrée de Pylon.

Usage : python main.py [fichier_video] [--shot <fichier.png>] [--light] [--size 1920x1080] [--accent "#D37918"]
        python main.py --demo <planche> : composants du design (voir qml/Demo.qml)
  --shot  : capture la fenêtre après quelques secondes puis quitte (vérifications).
  --light : démarre en thème clair.
  --size  : fenêtre de cette taille exacte en pixels, échelle 1 (comparaison avec le design).
  --lang  : langue de cet essai (anglais d'office avec --size et --demo, comme le design).
  --accent : couleur d'accent de cet essai seulement (n'est pas enregistrée).
"""
import gc
import os
import sys
from pathlib import Path

VERSION = "0.2.1"

# Version installée (PyInstaller) : libVLC et ses modules sont livrés dans le dossier de l'appli.
if getattr(sys, "frozen", False):
    _base = Path(getattr(sys, "_MEIPASS", Path(sys.executable).parent))
    os.environ.setdefault("PYTHON_VLC_LIB_PATH", str(_base / "vlc" / "libvlc.dll"))
    os.environ.setdefault("PYTHON_VLC_MODULE_PATH", str(_base / "vlc"))
    os.environ.setdefault("VLC_PLUGIN_PATH", str(_base / "vlc" / "plugins"))

from PySide6.QtCore import QObject, QTimer, Slot
from PySide6.QtGui import QCursor, QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine, qmlRegisterSingletonInstance, qmlRegisterType

from assets_loader import IconProvider, load_fonts
from browse import Browser
from globalkeys import GlobalKeys
from i18n import install
from library import AUDIO_EXT, VIDEO_EXT, Library, data_dir
from preview import Preview
from settings import Settings
from system import System, hand_over
from video import Player, VideoItem


class PointerInfo(QObject):
    """Position réelle de la souris à l'écran (le plein écran ne reçoit pas toujours les survols)."""
    @Slot(result="QVariantList")
    def pos(self):
        p = QCursor.pos()
        return [p.x(), p.y()]


def main() -> int:
    gc.disable()
    args = sys.argv[1:]

    def opt(name):
        return args[args.index(name) + 1] if name in args and args.index(name) + 1 < len(args) else ""

    shot = args[args.index("--shot") + 1] if "--shot" in args else ""
    menu = args[args.index("--menu") + 1] if "--menu" in args else ""
    folder = args[args.index("--add-folder") + 1] if "--add-folder" in args else ""
    section = args[args.index("--section") + 1] if "--section" in args else ""
    ob = args[args.index("--onboarding") + 1] if "--onboarding" in args else ""
    st = args[args.index("--settings") + 1] if "--settings" in args else ""
    pn = args[args.index("--panel") + 1] if "--panel" in args else ""
    size = opt("--size")
    demo = opt("--demo")
    left = opt("--left")
    accent = opt("--accent")
    lang = opt("--lang") or os.environ.get("PYLON_LANG", "") or ("en" if size or demo else "")
    if size or (demo and shot):       # 1 pixel du design = 1 pixel de l'image, quel que soit le zoom de Windows
        os.environ["QT_ENABLE_HIGHDPI_SCALING"] = "0"
    skip = {size, demo, lang, "--lang", accent, left, "--left", "--size", "--demo", "--accent", pn, ob, st, shot, "--shot", "--light", "--menu", menu, "--add-folder", folder, "--section", section, "--library", "--playlist-test", "--onboarding", "--settings", "--panel", "--light"}
    media = next((a for a in args if a not in skip), "")

    app = QGuiApplication(sys.argv)
    if not load_fonts(app):
        print("police Inter introuvable", file=sys.stderr)
    qml_dir = (Path(sys._MEIPASS) if getattr(sys, "frozen", False) else Path(__file__).parent) / "qml"
    qmlRegisterType(VideoItem, "Pylon", 1, 0, "VideoItem")
    if "--demo" in args:
        install(app, lang)
        settings, player = Settings(), Player()
        qmlRegisterSingletonInstance(Settings, "Pylon", 1, 0, "Settings", settings)
        qmlRegisterSingletonInstance(Player, "Pylon", 1, 0, "Player", player)
        qmlRegisterSingletonInstance(Library, "Pylon", 1, 0, "Library", Library())
        qmlRegisterSingletonInstance(System, "Pylon", 1, 0, "System", System(VERSION))
        app.aboutToQuit.connect(player.shutdown)
        engine = QQmlApplicationEngine()
        engine.addImportPath(str(qml_dir))
        engine.addImageProvider("icon", IconProvider())
        for k, v in {"shotPath": shot, "demoBoard": demo or "all", "demoAccent": accent or "#D37918", "demoLight": "--light" in args}.items():
            engine.rootContext().setContextProperty(k, v)
        engine.load(str(qml_dir / "Demo.qml"))
        return app.exec() if engine.rootObjects() else 1

    settings = Settings()
    if not shot and hand_over([media] if media else [], settings.data):
        return 0
    install(app, lang or settings.data["language"])
    Library.settings = settings
    library = Library()
    Browser.library = library
    qmlRegisterType(Browser, "Pylon", 1, 0, "Browser")
    qmlRegisterSingletonInstance(Library, "Pylon", 1, 0, "Library", library)
    if folder:
        library.addFolder(folder)
    if "--playlist-test" in args:
        library.createPlaylist("Favoris", [r["path"] for r in library.rows[:3]])
    Player.library = library
    d = settings.data
    Player.style_args = Player.style_from(d)
    Player.settings = settings
    qmlRegisterSingletonInstance(Settings, "Pylon", 1, 0, "Settings", settings)
    if "--light" in args:
        settings.set("theme", "light")
    player = Player()
    last = d.get("lastVolume")
    player.setVolume(float(last if d["volumeMode"] == "last" and last is not None else d["startVolume"]))
    player.setRepeat(d["repeatMode"])
    system = System(VERSION)
    system.setPriority(int(d["procPriority"]) + (1 if d["perfPriority"] else 0))
    if not shot:
        system.listen()
    qmlRegisterSingletonInstance(System, "Pylon", 1, 0, "System", system)
    qmlRegisterSingletonInstance(Player, "Pylon", 1, 0, "Player", player)
    if "--restyle-test" in args:  # test : change le style après 1,5 s pour vérifier la relance de libVLC
        QTimer.singleShot(1500, lambda: (settings.set("subColor", "#00FFFF"), settings.set("subSize", 12), player.restyle()))
    global_keys = GlobalKeys()
    qmlRegisterSingletonInstance(GlobalKeys, "Pylon", 1, 0, "GlobalKeys", global_keys)
    engine = QQmlApplicationEngine()
    engine.addImportPath(str(qml_dir))
    engine.addImageProvider("icon", IconProvider())
    spoken = [settings.data["language"]]

    def relang():                          # langue changée dans les réglages : tout est redessiné sans relancer
        if settings.data["language"] != spoken[0]:
            spoken[0] = settings.data["language"]
            if install(app, spoken[0]):
                engine.retranslate()
                library.changed.emit()     # les lignes de la bibliothèque viennent de Python
    settings.changed.connect(relang)
    ctx = engine.rootContext()
    w, h = (int(v) for v in size.lower().split("x")) if size else (0, 0)
    ctx.setContextProperty("forceWidth", w)
    ctx.setContextProperty("forceHeight", h)
    ctx.setContextProperty("forceAccent", accent)
    preview = Preview(data_dir() / "previews", library._ffmpeg)
    ctx.setContextProperty("Preview", preview)
    ctx.setContextProperty("mediaGlobs", " ".join("*" + e for e in sorted(VIDEO_EXT | AUDIO_EXT)))
    ctx.setContextProperty("audioExt", sorted(AUDIO_EXT))
    ctx.setContextProperty("appVersion", VERSION)
    ctx.setContextProperty("engineVersion", player.engineVersion())
    pointer_info = PointerInfo()
    ctx.setContextProperty("PointerInfo", pointer_info)
    ctx.setContextProperty("shotPath", shot)  # vide = pas de capture
    ctx.setContextProperty("openMenu", menu)  # test : ouvre un menu (audio, subs, speed)
    ctx.setContextProperty("startInPlayer", (bool(media) or bool(left)) and "--library" not in args)
    ctx.setContextProperty("startSection", section)    # test : ouvre la bibliothèque sur ce lieu
    ctx.setContextProperty("startPanel", pn)
    ctx.setContextProperty("startLeft", left)    # test : ouvre le panneau de gauche sur ce lieu
    ctx.setContextProperty("forceOnboarding", int(args[args.index("--onboarding") + 1]) if "--onboarding" in args else -1)
    ctx.setContextProperty("startSettings", args[args.index("--settings") + 1] if "--settings" in args else "")
    ctx.setContextProperty("shotDelay", 5000 if (media or folder) else 1500)
    engine.load(str(qml_dir / "Main.qml"))
    if not engine.rootObjects():
        print("ERREUR: Main.qml n'a pas pu être chargé", file=sys.stderr)
        return 1

    window = engine.rootObjects()[0]
    player.attach(window.findChild(VideoItem, "video"))
    app.aboutToQuit.connect(global_keys.stop)
    app.aboutToQuit.connect(preview.shutdown)
    app.aboutToQuit.connect(player.shutdown)
    if media and pn == "queue" and not media.lower().endswith((".m3u", ".m3u8")):  # test : charge tous les fichiers du dossier dans la file
        d0 = os.path.dirname(media)
        fl = sorted(os.path.join(d0, f) for f in os.listdir(d0) if f.endswith(".mp4") or f == os.path.basename(media))
        player.playQueue(fl, [os.path.basename(f) for f in fl].index(os.path.basename(media)))
    elif media.lower().endswith((".m3u", ".m3u8")):
        print("m3u:", player.loadM3u(media))
    elif media:
        player.open(media)
    # Le ramasse-miettes de Python peut se déclencher dans un fil de libVLC et y détruire des objets Qt (plantage) :
    # il ne tourne donc que d'ici, toutes les 20 s, dans le fil de l'interface.
    gc.collect()
    gc.freeze()
    cleaner = QTimer(interval=20000)
    cleaner.timeout.connect(gc.collect)
    cleaner.start()
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
