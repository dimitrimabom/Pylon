# PyInstaller : dossier « dist/Pylon » (python packaging/build.py pour tout enchaîner)
import os
from pathlib import Path
root = Path(SPECPATH).parent
vlc = Path(os.environ.get("VLC_DIR", r"C:\Program Files\VideoLAN\VLC"))

datas = [(str(root / "src" / "pylon" / "qml"), "qml")]
binaries = [(str(vlc / "libvlc.dll"), "vlc"), (str(vlc / "libvlccore.dll"), "vlc")]
# modules libVLC (sans les extensions Lua / skins, inutiles ici)
for f in (vlc / "plugins").rglob("*"):
    if f.is_file():
        binaries.append((str(f), str(Path("vlc") / "plugins" / f.parent.relative_to(vlc / "plugins"))))

a = Analysis([str(root / "src" / "pylon" / "main.py")], pathex=[str(root / "src" / "pylon")],
             datas=datas, binaries=binaries, hiddenimports=["vlc"],
             excludes=["tkinter", "PySide6.QtWebEngineCore", "PySide6.QtPdf", "PySide6.Qt3DCore"], noarchive=False)
pyz = PYZ(a.pure)
exe = EXE(pyz, a.scripts, [], exclude_binaries=True, name="Pylon", console=False,
          icon=str(root / "packaging" / "pylon.ico"))
coll = COLLECT(exe, a.binaries, a.datas, name="Pylon")
