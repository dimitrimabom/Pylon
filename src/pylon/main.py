"""Point d'entrée de Pylon.

Usage : python main.py [fichier_video] [--shot <fichier.png>] [--light]
  --shot  : capture la fenêtre après quelques secondes puis quitte (vérifications).
  --light : démarre en thème clair.
"""
import sys
from pathlib import Path

from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine, qmlRegisterSingletonInstance, qmlRegisterType

from video import Player, VideoItem


def main() -> int:
    args = sys.argv[1:]
    shot = args[args.index("--shot") + 1] if "--shot" in args else ""
    menu = args[args.index("--menu") + 1] if "--menu" in args else ""
    skip = {shot, "--shot", "--light", "--menu", menu}
    media = next((a for a in args if a not in skip), "")

    app = QGuiApplication(sys.argv)
    qml_dir = Path(__file__).parent / "qml"
    qmlRegisterType(VideoItem, "Pylon", 1, 0, "VideoItem")

    player = Player()
    qmlRegisterSingletonInstance(Player, "Pylon", 1, 0, "Player", player)
    engine = QQmlApplicationEngine()
    engine.addImportPath(str(qml_dir))
    ctx = engine.rootContext()
    ctx.setContextProperty("shotPath", shot)  # vide = pas de capture
    ctx.setContextProperty("openMenu", menu)  # test : ouvre un menu (audio, subs, speed)
    ctx.setContextProperty("shotDelay", 5000 if media else 1500)
    engine.load(str(qml_dir / "Main.qml"))
    if not engine.rootObjects():
        print("ERREUR: Main.qml n'a pas pu être chargé", file=sys.stderr)
        return 1

    window = engine.rootObjects()[0]
    player.attach(window.findChild(VideoItem, "video"))
    app.aboutToQuit.connect(player.shutdown)
    if "--light" in args:
        engine.singletonInstance("PylonUI", "Theme").setProperty("light", True)
    if media:
        player.open(media)
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
