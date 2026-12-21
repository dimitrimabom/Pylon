"""Point d'entrée de Pylon.

Usage : python main.py [--shot <fichier.png>]
  --shot : prend une capture de la fenêtre après 1,5 s puis quitte (pour les vérifications).
"""
import sys
from pathlib import Path

from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine


def main() -> int:
    app = QGuiApplication(sys.argv)
    qml_dir = Path(__file__).parent / "qml"

    shot = sys.argv[sys.argv.index("--shot") + 1] if "--shot" in sys.argv else ""

    engine = QQmlApplicationEngine()
    engine.addImportPath(str(qml_dir))
    engine.rootContext().setContextProperty("shotPath", shot)  # vide = pas de capture
    engine.load(str(qml_dir / "Main.qml"))
    if not engine.rootObjects():
        print("ERREUR: Main.qml n'a pas pu être chargé", file=sys.stderr)
        return 1

    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
