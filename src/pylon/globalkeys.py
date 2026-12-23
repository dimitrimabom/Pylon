"""Raccourcis : nom d'une touche pressée, et touches globales (actives quand Pylon n'a pas le clavier)."""
import ctypes
import sys
import threading

from PySide6.QtCore import QObject, Qt, Signal, Slot
from PySide6.QtGui import QKeySequence

ALT, CTRL, SHIFT, WIN, NOREPEAT = 1, 2, 4, 8, 0x4000
WM_HOTKEY, WM_QUIT = 0x0312, 0x0012
NAMED = {
    Qt.Key_Space: 0x20, Qt.Key_Tab: 0x09, Qt.Key_Backspace: 0x08, Qt.Key_Return: 0x0D, Qt.Key_Enter: 0x0D, Qt.Key_Escape: 0x1B,
    Qt.Key_Left: 0x25, Qt.Key_Up: 0x26, Qt.Key_Right: 0x27, Qt.Key_Down: 0x28, Qt.Key_PageUp: 0x21, Qt.Key_PageDown: 0x22,
    Qt.Key_End: 0x23, Qt.Key_Home: 0x24, Qt.Key_Insert: 0x2D, Qt.Key_Delete: 0x2E, Qt.Key_Pause: 0x13,
}
MEDIA = {
    Qt.Key_MediaPlay: 0xB3, Qt.Key_MediaTogglePlayPause: 0xB3, Qt.Key_MediaPause: 0xB3, Qt.Key_MediaStop: 0xB2, Qt.Key_MediaNext: 0xB0,
    Qt.Key_MediaPrevious: 0xB1, Qt.Key_VolumeMute: 0xAD, Qt.Key_VolumeDown: 0xAE, Qt.Key_VolumeUp: 0xAF,
}
ONLY_MODS = {Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Meta, Qt.Key_AltGr, Qt.Key_CapsLock, Qt.Key_NumLock, Qt.Key_ScrollLock,
             Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_unknown, 0}


def printable(key):
    return 0x20 < key < 0x1000000 and not Qt.Key_A <= key <= Qt.Key_Z


def split(text):
    """« Ctrl+F5 » -> (touche Qt, modificateurs), ou None."""
    seq = QKeySequence(text, QKeySequence.PortableText)
    return (int(seq[0].key()), seq[0].keyboardModifiers()) if seq.count() == 1 else None


def to_windows(text):
    """« Ctrl+F5 » -> (modificateurs, code) pour RegisterHotKey ; None si la touche ne peut pas être globale.

    Une lettre seule serait confisquée à tous les autres programmes : il faut Ctrl, Alt ou Windows, sauf pour F1 à F24 et les touches multimédia.
    """
    got = split(text)
    if not got:
        return None
    key, m = got
    mods = (CTRL if m & Qt.ControlModifier else 0) | (ALT if m & Qt.AltModifier else 0) | (SHIFT if m & Qt.ShiftModifier else 0) | (WIN if m & Qt.MetaModifier else 0)
    if Qt.Key_F1 <= key <= Qt.Key_F24:
        return mods, 0x70 + key - Qt.Key_F1
    if key in MEDIA:
        return mods, MEDIA[key]
    if not mods & (CTRL | ALT | WIN):
        return None
    if key in NAMED:
        return mods, NAMED[key]
    if Qt.Key_A <= key <= Qt.Key_Z:
        return mods, key
    if sys.platform == "win32" and 0x20 < key < 0x10000:
        r = ctypes.windll.user32.VkKeyScanW(ctypes.c_wchar(chr(key)))
        if r & 0xFFFF != 0xFFFF:
            return mods | (SHIFT if r & 0x100 else 0), r & 0xFF
    return None


class GlobalKeys(QObject):
    pressed = Signal(str)
    refused = Signal("QVariantList")      # touches déjà prises par un autre programme

    def __init__(self):
        super().__init__()
        self._thread = None
        self._tid = 0
        self._now = {}

    @Slot(int, int, result=str)
    def sequence(self, key, mods):
        """Touche pressée -> « Ctrl+B ». Vide tant qu'il n'y a que Maj, Ctrl ou Alt."""
        if key in ONLY_MODS:
            return ""
        mods &= ~int(Qt.KeypadModifier.value)
        if key == Qt.Key_Backtab:
            key = int(Qt.Key_Tab)
        if printable(key) and key < 0x10000:                  # « > » : Maj (ou AltGr) a déjà servi à écrire le signe
            mods &= ~int(Qt.ShiftModifier.value)
            both = int(Qt.ControlModifier.value) | int(Qt.AltModifier.value)
            if mods & both == both:
                mods &= ~both
        return QKeySequence(key | mods).toString(QKeySequence.PortableText)

    @Slot(str, result=bool)
    def usable(self, text):
        return to_windows(text) is not None

    @Slot("QVariantMap")
    def apply(self, keys):
        keys = {k: v for k, v in keys.items() if v and to_windows(v)}
        if keys == self._now:
            return
        self.stop()
        self._now = keys
        if keys and sys.platform == "win32":
            ready = threading.Event()
            self._thread = threading.Thread(target=self._listen, args=(dict(keys), ready), daemon=True)
            self._thread.start()
            ready.wait(2)

    def _listen(self, keys, ready):
        from ctypes import wintypes
        user = ctypes.windll.user32
        msg = wintypes.MSG()
        user.PeekMessageW(ctypes.byref(msg), None, 0, 0, 0)    # crée la file de messages de ce fil
        self._tid = ctypes.windll.kernel32.GetCurrentThreadId()
        ids, lost = {}, []
        for n, (action, text) in enumerate(keys.items(), 1):
            mods, vk = to_windows(text)
            if user.RegisterHotKey(None, n, mods | NOREPEAT, vk):
                ids[n] = action
            else:
                lost.append(text)
        ready.set()
        if lost:
            self.refused.emit(lost)
        while user.GetMessageW(ctypes.byref(msg), None, 0, 0) > 0:
            if msg.message == WM_HOTKEY and msg.wParam in ids:
                self.pressed.emit(ids[msg.wParam])
        for n in ids:
            user.UnregisterHotKey(None, n)

    @Slot()
    def stop(self):
        if self._thread and self._thread.is_alive():
            ctypes.windll.user32.PostThreadMessageW(self._tid, WM_QUIT, 0, 0)
            self._thread.join(2)
        self._thread = None
        self._now = {}
