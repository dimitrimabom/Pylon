"""Réglages de Pylon : un petit fichier JSON dans le dossier de données."""
import json

from PySide6.QtCore import Property, QObject, Signal, Slot

from library import data_dir

DEFAULTS = {
    "accent": "#38BDF8", "theme": "dark", "onboarded": False,
    "resume": "always", "autoplay": True, "speed": 1.0,
    "autohide": "fullscreen", "hideAfter": 2.5, "showNames": True,
    "remember": True, "bar": ["audio", "subs", "settings", "queue"], "profiles": {}, "resumeMode": "ask", "startVolume": 1.0, "aspect": "", "hwdec": "any", "netCache": 1000, "subColor": "#FFFFFF", "subBold": False, "subSize": 16, "subFont": "", "subOutlineColor": "#000000", "subOutline": 4, "subBg": 0, "subOffset": 0, "subPreset": "Default", "subBar": False, "subPresets": {}, "perfThreads": 0, "perfLoop": 0, "perfDrop": True, "perfPriority": False, "fileCache": 300, "confirm": False, "updates": False,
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

    @Slot(str, "QVariant")
    def set(self, key, value):
        if self._d.get(key) == value:
            return
        self._d[key] = value
        try:
            self._path.write_text(json.dumps(self._d, indent=1), encoding="utf-8")
        except Exception:
            pass
        self.changed.emit()
