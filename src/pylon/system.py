"""Ce que les réglages demandent à l'ordinateur : une seule fenêtre, pas de mise en veille, priorité, nouvelle version."""
import ctypes
import hashlib
import json
import os
import re
import sys
import threading

from PySide6.QtCore import Property, QObject, Signal, Slot
from PySide6.QtNetwork import QLocalServer, QLocalSocket

from net import fetch
from settings import data_dir

RELEASES = "https://api.github.com/repos/dimitrimabom/Pylon/releases/latest"
CLASSES = {-2: 0x40, -1: 0x4000, 0: 0x20, 1: 0x8000, 2: 0x80}     # basse, sous la normale, normale, au-dessus, haute


def server_name():
    return "pylon-" + hashlib.sha1(str(data_dir()).lower().encode()).hexdigest()[:12]


def hand_over(paths, settings):
    """Un Pylon est déjà ouvert et les réglages demandent une seule fenêtre : on lui confie les fichiers. True = rien à ouvrir ici."""
    if not settings.get("oneWindow") or (paths and not settings.get("oneExplorer")):
        return False
    s = QLocalSocket()
    s.connectToServer(server_name())
    if not s.waitForConnected(400):
        return False
    if sys.platform == "win32":
        ctypes.windll.user32.AllowSetForegroundWindow(-1)      # sinon Windows refuse à l'autre fenêtre de passer devant
    s.write(json.dumps([p if "://" in p else os.path.abspath(p) for p in paths]).encode() + b"\n")
    s.waitForBytesWritten(1000)             # False aussi quand tout est déjà parti : seule la réponse compte
    done = s.bytesAvailable() > 0 or s.waitForReadyRead(2000)
    s.disconnectFromServer()
    return bool(done)


def newer(tag, version):
    """« v0.10.0 » est plus récent que « 0.9.1 »."""
    def parts(v):
        n = [int(x) for x in re.findall(r"\d+", v)[:3]]
        return n + [0] * (3 - len(n))
    return bool(re.search(r"\d", tag)) and parts(tag) > parts(version)


def default_page():
    """La page de Windows où choisir Pylon par défaut. Vide si Pylon n'y figure pas (pas installé, autre système)."""
    if sys.platform != "win32":
        return ""
    import winreg
    for hive, who in ((winreg.HKEY_CURRENT_USER, "User"), (winreg.HKEY_LOCAL_MACHINE, "Machine")):
        try:
            with winreg.OpenKey(hive, r"Software\RegisteredApplications") as k:
                winreg.QueryValueEx(k, "Pylon")
            return f"ms-settings:defaultapps?registeredApp{who}=Pylon"
        except OSError:
            pass
    return ""


class System(QObject):
    opened = Signal("QVariantList")     # fichiers confiés par un autre lancement de Pylon
    update = Signal(str)                # numéro de la nouvelle version

    def __init__(self, version, parent=None):
        super().__init__(parent)
        self._version = version
        self._awake = False
        self._server = None

    def listen(self):
        self._server = QLocalServer(self)
        self._server.setSocketOptions(QLocalServer.UserAccessOption)
        self._server.newConnection.connect(self._incoming)
        return self._server.listen(server_name())      # déjà pris par un autre Pylon : c'est lui qui recevra les fichiers

    def _incoming(self):
        s = self._server.nextPendingConnection()

        def read():
            if not s.canReadLine():
                return
            try:
                paths = [str(p) for p in json.loads(bytes(s.readLine()).decode())]
            except (ValueError, TypeError):
                return
            s.write(b"ok\n")
            s.flush()
            self.opened.emit(paths)
        s.readyRead.connect(read)
        s.disconnected.connect(s.deleteLater)
        read()

    @Property(bool, constant=True)
    def canBeDefault(self):
        return default_page() != ""

    @Slot()
    def chooseDefault(self):
        """Windows ne laisse aucun programme se mettre par défaut tout seul : on ouvre sa page, le choix se fait là."""
        page = default_page()
        if page:
            os.startfile(page)

    @Slot(bool)
    def keepAwake(self, on):
        """Pas d'économiseur ni de veille de l'écran tant qu'une vidéo joue."""
        if on != self._awake and sys.platform == "win32":
            ctypes.windll.kernel32.SetThreadExecutionState(0x80000003 if on else 0x80000000)
        self._awake = on

    @Slot(int)
    def setPriority(self, level):
        if sys.platform == "win32":
            k = ctypes.windll.kernel32
            k.GetCurrentProcess.restype = ctypes.c_void_p
            k.SetPriorityClass.argtypes = [ctypes.c_void_p, ctypes.c_uint32]
            k.SetPriorityClass(k.GetCurrentProcess(), CLASSES[max(-2, min(2, level))])

    @Slot()
    def checkUpdate(self):
        def work():
            try:
                tag = str(json.loads(fetch(RELEASES, 1_000_000)).get("tag_name", ""))
            except Exception:
                return          # pas de réseau : on réessaiera au prochain lancement
            if newer(tag, self._version):
                self.update.emit(tag.lstrip("v"))
        threading.Thread(target=work, daemon=True).start()
