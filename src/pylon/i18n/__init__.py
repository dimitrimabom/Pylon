"""Langue de l'interface : anglais dans le code, traductions dans pylon_<langue>.ts (compilées par packaging/translate.py)."""
from pathlib import Path

from PySide6.QtCore import QCoreApplication, QLocale, QTranslator

FOLDER = Path(__file__).parent
_now = {"lang": "en", "translator": None}


def tr(context, text):
    return QCoreApplication.translate(context, text)


def available():
    return ["en"] + sorted(f.stem.partition("_")[2] for f in FOLDER.glob("pylon_*.qm"))


def resolve(choice):
    """Réglage -> langue ; vide : la première langue du système que Pylon connaît, sinon l'anglais."""
    known = available()
    wanted = [choice] if choice else [name.replace("_", "-").split("-")[0].lower() for name in QLocale.system().uiLanguages()]
    return next((w for w in wanted if w in known), "en")


def install(app, choice):
    """Pose la langue ; renvoie vrai si elle a changé (il reste alors à redessiner les textes)."""
    lang = resolve(choice)
    if lang == _now["lang"]:
        return False
    if _now["translator"]:
        app.removeTranslator(_now["translator"])
        _now["translator"] = None
    if lang != "en":
        t = QTranslator(app)
        if not t.load(str(FOLDER / f"pylon_{lang}.qm")):
            return False
        app.installTranslator(t)
        _now["translator"] = t
    _now["lang"] = lang
    return True
