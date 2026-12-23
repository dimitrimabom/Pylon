# PyInstaller : dossier « dist/Pylon » (python packaging/build.py pour tout enchaîner)
import os
from pathlib import Path
root = Path(SPECPATH).parent
vlc = Path(os.environ.get("VLC_DIR", r"C:\Program Files\VideoLAN\VLC"))

datas = [(str(root / "src" / "pylon" / "qml"), "qml"),
         (str(root / "src" / "pylon" / "assets"), "assets")]     # police Inter et icônes SVG
datas += [(str(f), "i18n") for f in (root / "src" / "pylon" / "i18n").glob("*.qm")]     # traductions
binaries = [(str(vlc / "libvlc.dll"), "vlc"), (str(vlc / "libvlccore.dll"), "vlc")]
# modules libVLC, sans ceux dont Pylon ne se sert jamais (la plupart sont sous GPL, voir LICENSES.txt)
SKIP_DIRS = {"gui", "lua", "control"}                          # interface de VLC, extensions, télécommandes
SKIP = {"x264", "x26410b", "x265", "t140", "stats", "logger", "audioscrobbler", "export", "vod_rtsp", "podcast", "sap", "mediadirs",
        "access_output_livehttp", "dshow", "vnc", "dcp"}       # encodeurs, diffusion, capture, services de VLC
for f in (vlc / "plugins").rglob("*.dll"):
    if f.parent.name not in SKIP_DIRS and f.name[3:].removesuffix("_plugin.dll") not in SKIP:
        binaries.append((str(f), str(Path("vlc") / "plugins" / f.parent.relative_to(vlc / "plugins"))))
# ffmpeg (miniatures, tags, forme d'onde) : livré s'il est posé dans packaging/ffmpeg, avec sa licence
datas += [(str(f), "ffmpeg") for f in (root / "packaging" / "ffmpeg").glob("*") if f.is_file()]
datas += [(str(root / "packaging" / "LICENSES.txt"), "."), (str(root / "packaging" / "licenses"), "licenses")]

a = Analysis([str(root / "src" / "pylon" / "main.py")], pathex=[str(root / "src" / "pylon")],
             datas=datas, binaries=binaries, hiddenimports=["vlc", "PySide6.QtSvg"],
             excludes=["tkinter", "PySide6.QtWebEngineCore", "PySide6.QtPdf", "PySide6.Qt3DCore"], noarchive=False)
pyz = PYZ(a.pure)
exe = EXE(pyz, a.scripts, [], exclude_binaries=True, name="Pylon", console=False,
          icon=str(root / "packaging" / "pylon.ico"))
coll = COLLECT(exe, a.binaries, a.datas, name="Pylon")
