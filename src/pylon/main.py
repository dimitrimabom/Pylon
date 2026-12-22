"""Point d'entrée de Pylon.

Usage : python main.py [fichier_video] [--shot <fichier.png>] [--light]
  --shot  : capture la fenêtre après quelques secondes puis quitte (vérifications).
  --light : démarre en thème clair.
"""
import os
import sys
from pathlib import Path

# Version installée (PyInstaller) : libVLC et ses modules sont livrés dans le dossier de l'appli.
if getattr(sys, "frozen", False):
    _base = Path(getattr(sys, "_MEIPASS", Path(sys.executable).parent))
    os.environ.setdefault("PYTHON_VLC_LIB_PATH", str(_base / "vlc" / "libvlc.dll"))
    os.environ.setdefault("PYTHON_VLC_MODULE_PATH", str(_base / "vlc"))
    os.environ.setdefault("VLC_PLUGIN_PATH", str(_base / "vlc" / "plugins"))

from PySide6.QtCore import QObject, Slot
from PySide6.QtGui import QCursor, QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine, qmlRegisterSingletonInstance, qmlRegisterType

from library import EntryModel, Library
from settings import Settings
from video import Player, VideoItem


class PointerInfo(QObject):
    """Position réelle de la souris à l'écran (le plein écran ne reçoit pas toujours les survols)."""
    @Slot(result="QVariantList")
    def pos(self):
        p = QCursor.pos()
        return [p.x(), p.y()]


def main() -> int:
    args = sys.argv[1:]
    shot = args[args.index("--shot") + 1] if "--shot" in args else ""
    menu = args[args.index("--menu") + 1] if "--menu" in args else ""
    folder = args[args.index("--add-folder") + 1] if "--add-folder" in args else ""
    section = args[args.index("--section") + 1] if "--section" in args else "home"
    browse = args[args.index("--browse") + 1] if "--browse" in args else ""
    ob = args[args.index("--onboarding") + 1] if "--onboarding" in args else ""
    st = args[args.index("--settings") + 1] if "--settings" in args else ""
    pn = args[args.index("--panel") + 1] if "--panel" in args else ""
    skip = {pn, ob, st, shot, "--shot", "--light", "--menu", menu, "--add-folder", folder, "--section", section, "--browse", browse, "--library", "--playlist-test", "--onboarding", "--settings", "--panel", "--light"}
    media = next((a for a in args if a not in skip), "")

    app = QGuiApplication(sys.argv)
    qml_dir = (Path(sys._MEIPASS) if getattr(sys, "frozen", False) else Path(__file__).parent) / "qml"
    qmlRegisterType(VideoItem, "Pylon", 1, 0, "VideoItem")

    library = Library()
    EntryModel.library = library
    qmlRegisterType(EntryModel, "Pylon", 1, 0, "EntryModel")
    qmlRegisterSingletonInstance(Library, "Pylon", 1, 0, "Library", library)
    if folder:
        library.addFolder(folder)
    if "--playlist-test" in args:
        library.createPlaylist("Favoris", [r["path"] for r in library.rows[:3]])
    settings = Settings()
    Player.library = library
    d = settings.data
    Player.style_args = Player.style_from(d)
    Player.settings = settings
    qmlRegisterSingletonInstance(Settings, "Pylon", 1, 0, "Settings", settings)
    if "--light" in args:
        settings.set("theme", "light")
    player = Player()
    player.setVolume(float(d["startVolume"]))
    qmlRegisterSingletonInstance(Player, "Pylon", 1, 0, "Player", player)
    if "--restyle-test" in args:  # test : change le style après 1,5 s pour vérifier la relance de libVLC
        from PySide6.QtCore import QTimer
        QTimer.singleShot(1500, lambda: (settings.set("subColor", "#00FFFF"), settings.set("subSize", 12), player.restyle()))
    engine = QQmlApplicationEngine()
    engine.addImportPath(str(qml_dir))
    ctx = engine.rootContext()
    pointer_info = PointerInfo()
    ctx.setContextProperty("PointerInfo", pointer_info)
    ctx.setContextProperty("shotPath", shot)  # vide = pas de capture
    ctx.setContextProperty("openMenu", menu)  # test : ouvre un menu (audio, subs, speed)
    ctx.setContextProperty("startInPlayer", bool(media) and "--library" not in args)
    ctx.setContextProperty("startSection", section)
    ctx.setContextProperty("startPanel", pn)
    ctx.setContextProperty("forceOnboarding", int(args[args.index("--onboarding") + 1]) if "--onboarding" in args else -1)
    ctx.setContextProperty("startSettings", args[args.index("--settings") + 1] if "--settings" in args else "")
    ctx.setContextProperty("startBrowse", browse)
    ctx.setContextProperty("shotDelay", 5000 if (media or folder) else 1500)
    engine.load(str(qml_dir / "Main.qml"))
    if not engine.rootObjects():
        print("ERREUR: Main.qml n'a pas pu être chargé", file=sys.stderr)
        return 1

    window = engine.rootObjects()[0]
    player.attach(window.findChild(VideoItem, "video"))
    app.aboutToQuit.connect(player.shutdown)
    if media and pn == "queue" and not media.lower().endswith((".m3u", ".m3u8")):  # test : charge tous les fichiers du dossier dans la file
        import os
        d0 = os.path.dirname(media)
        fl = sorted(os.path.join(d0, f) for f in os.listdir(d0) if f.endswith(".mp4"))
        player.playQueue(fl, fl.index(media))
    elif media.lower().endswith((".m3u", ".m3u8")):
        print("m3u:", player.loadM3u(media))
    elif media:
        player.open(media)
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
