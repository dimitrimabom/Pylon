"""Test de faisabilité : libVLC -> image -> QML, avec des contrôles superposés.

Usage : python spike_video.py <fichier_video> [--autotest <dossier_sortie>]
"""
import ctypes
import sys
from pathlib import Path

import vlc
from PySide6.QtCore import QObject, QTimer, Qt, Signal, Slot
from PySide6.QtGui import QColor, QGuiApplication, QImage
from PySide6.QtQml import QQmlApplicationEngine, qmlRegisterType
from PySide6.QtQuick import QQuickPaintedItem

W, H = 1280, 720  # taille fixe pour ce test (libVLC met la vidéo à l'échelle)


class VideoItem(QQuickPaintedItem):
    """Élément QML qui affiche les images décodées par libVLC."""

    frameReady = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self._buf = (ctypes.c_ubyte * (W * H * 4))()
        self._frame = None
        self.frames = 0
        self.frameReady.connect(self.update)

    # --- appelé depuis le fil de libVLC ---
    def lock(self, opaque, planes):
        planes[0] = ctypes.cast(self._buf, ctypes.c_void_p)

    def display(self, opaque, picture):
        # RV32 = octets B,G,R,A -> QImage.Format_RGB32 en little-endian
        self._frame = QImage(bytes(self._buf), W, H, W * 4, QImage.Format_RGB32).copy()
        self.frames += 1
        self.frameReady.emit()

    def paint(self, painter):
        painter.fillRect(0, 0, int(self.width()), int(self.height()), QColor("#000000"))
        if self._frame is None:
            return
        # on garde le rapport d'image, centré
        w, h = self.width(), self.height()
        s = min(w / W, h / H)
        tw, th = W * s, H * s
        painter.drawImage(int((w - tw) / 2), int((h - th) / 2), self._frame.scaled(int(tw), int(th), Qt.IgnoreAspectRatio, Qt.SmoothTransformation))


class Player(QObject):
    def __init__(self):
        super().__init__()
        self._instance = vlc.Instance("--no-xlib", "--quiet")
        self._mp = self._instance.media_player_new()
        # les rappels doivent rester référencés, sinon ils sont détruits
        self._lock_cb = None
        self._unlock_cb = None
        self._display_cb = None

    def attach(self, item: VideoItem):
        self._lock_cb = vlc.CallbackDecorators.VideoLockCb(item.lock)
        self._unlock_cb = vlc.CallbackDecorators.VideoUnlockCb(lambda o, p, pl: None)
        self._display_cb = vlc.CallbackDecorators.VideoDisplayCb(item.display)
        self._mp.video_set_callbacks(self._lock_cb, self._unlock_cb, self._display_cb, None)
        self._mp.video_set_format("RV32", W, H, W * 4)

    @Slot(str)
    def open(self, path):
        self._mp.set_media(self._instance.media_new(path))
        self._mp.play()

    @Slot()
    def toggle(self):
        self._mp.pause()

    def shutdown(self):
        """Arrête libVLC avant la fermeture de Python (sinon plantage à la sortie)."""
        self._mp.stop()
        self._mp.video_set_callbacks(None, None, None, None)
        self._mp.release()
        self._instance.release()

    def state(self):
        return str(self._mp.get_state())

    def time_ms(self):
        return self._mp.get_time()


def main():
    args = sys.argv[1:]
    video = args[0]
    out = Path(args[args.index("--autotest") + 1]) if "--autotest" in args else None

    app = QGuiApplication(sys.argv)
    qmlRegisterType(VideoItem, "Pylon", 1, 0, "VideoItem")
    player = Player()
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("player", player)
    engine.load(str(Path(__file__).with_name("spike.qml")))
    if not engine.rootObjects():
        print("ERREUR: QML non chargé")
        return 1
    window = engine.rootObjects()[0]
    item = window.findChild(VideoItem)
    player.attach(item)
    player.open(video)
    app.aboutToQuit.connect(player.shutdown)

    if out:
        out.mkdir(parents=True, exist_ok=True)

        def check():
            img = window.grabWindow()
            img.save(str(out / "spike_window.png"))
            # luminance moyenne de la zone vidéo (centre) : 0 = noir
            cx, cy = img.width() // 2, img.height() // 2
            vals = [QColor(img.pixel(cx + dx, cy + dy)).lightness() for dx in range(-60, 61, 20) for dy in range(-60, 61, 20)]
            print(f"etat={player.state()} temps_ms={player.time_ms()} images={item.frames}")
            print(f"luminance_centre={sum(vals)/len(vals):.0f} (0=noir)")
            c = QColor(img.pixel(cx, cy - 100))
            print(f"pixel_centre_rgb={c.red()},{c.green()},{c.blue()}")
            app.quit()

        QTimer.singleShot(4000, check)
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
