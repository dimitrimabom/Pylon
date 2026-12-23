"""Réglages de Pylon : un petit fichier JSON dans le dossier de données."""
import json

from PySide6.QtCore import Property, QObject, Signal, Slot
from PySide6.QtQml import QJSValue

from library import data_dir

DEFAULTS = {
    "language": "", "accent": "#38BDF8", "theme": "dark", "uiScale": 0, "onboarded": False,
    "resume": "always", "autoplay": True, "speed": 1.0,
    "autohide": "fullscreen", "hideAfter": 2.5, "showNames": True,
    "remember": True, "profile": "Default", "libSort": "title", "libView": "grid", "bar": ["audio", "subs", "settings", "queue"], "layout": None, "profiles": {}, "resumeMode": "ask", "startVolume": 1.0, "aspect": "", "hwdec": "any", "netCache": 1000, "subColor": "#FFFFFF", "subBold": False, "subSize": 16, "subFont": "", "subOutlineColor": "#000000", "subOutline": 4, "subBg": 0, "subOffset": 0, "subPreset": "Default", "subBar": False, "subPresets": {}, "subFormat": True, "subTrack": "", "subLang": "", "audTrack": "", "audLang": "", "audioDevice": "", "stereo": 1, "eqPreset": "None", "eqBands": [0] * 11, "eq2pass": False, "visualizer": "", "showStats": False,
    "hotkeys": {}, "globalHotkeys": {}, "fx": {}, "flip": 0, "turn": 0, "zoom": 1, "crop": "", "edges": [0, 0, 0, 0], "preset": "Default Preset", "presets": None, "perfThreads": 0, "perfLoop": 0, "perfDrop": True, "perfPriority": False, "fileCache": 300, "confirm": False, "updates": False,
    # général : journal
    "log": False, "logFile": "", "logLevel": 0, "logFormat": "text", "stats": True, "cmdline": "",
    # fenêtre et commandes
    "fitWindow": "never", "rememberWindow": True, "window": [], "onTop": False, "titleFile": True, "fsScreen": "current", "compact": False, "fsControls": True,
    # vie privée
    "history": True, "neverMatch": "",
    # sauts (très court, court, moyen, long) et souris
    "skips": [3, 10, 60, 300], "clickAction": "play", "doubleAction": "fullscreen", "wheelAction": "volume", "hwheelAction": "seek", "wheelReverse": False,
    # lecture
    "maxQuality": -1, "repeatMode": "off", "shuffle": False, "stopAfter": False, "whenDone": "stop", "precise": True,
    # image
    "videoOn": True, "startFull": False, "keepAwake": True, "deint": -1, "deintMode": "auto",
    # son
    "audioOn": True, "maxVolume": 200, "volumeMode": "last", "lastVolume": None, "volumeStep": 5, "eqLast": None, "normOn": False, "normLevel": 1.6,
    "gainMode": "none", "gainPreamp": 0.0, "spatialOn": False, "spatialMode": "headphone",
    # sous-titres
    "subsOn": True, "subEncoding": "", "subAuto": True, "subFuzzy": 3, "subUnit": "rel", "subPixels": 48, "subOpacity": 100, "subShadow": True,
    # ouverture des fichiers
    "oneWindow": False, "oneExplorer": False, "oneEnqueue": False, "deepFolders": True, "showHidden": False,
    # réseau
    "cacheCustom": False, "discCache": 300, "liveCache": 300, "proxy": "", "proxyPassword": "", "systemTrust": True, "cipher": "NORMAL",
    # performances
    "postproc": 0, "procPriority": 0, "clockSync": -1, "clockJitter": 5000, "clockAverage": 40,
}


class Settings(QObject):
    changed = Signal()

    def __init__(self):
        super().__init__()
        self._path = data_dir() / "settings.json"
        self._d = dict(DEFAULTS)
        try:
            self._d.update(json.loads(self._path.read_text(encoding="utf-8")))
        except Exception:
            pass

    @Property("QVariantMap", notify=changed)
    def data(self):
        return self._d

    @Slot(result="QVariantMap")
    def defaults(self):
        return dict(DEFAULTS)

    @Slot(str, "QVariant")
    def set(self, key, value):
        if isinstance(value, QJSValue):         # liste ou objet venu du QML : ni lisible ni enregistrable tel quel
            value = value.toVariant()
        if self._d.get(key) == value:
            return
        self._d[key] = value
        try:
            self._path.write_text(json.dumps(self._d, indent=1), encoding="utf-8")
        except Exception:
            pass
        self.changed.emit()
