"""Prépare le moteur de VLC livré avec RLC : seulement ce dont RLC se sert.  python moteur.py  ->  setup/build/vlc"""
import os, shutil, subprocess, sys
from pathlib import Path
here = Path(__file__).parent
vlc = Path(os.environ.get("VLC_DIR", r"C:\Program Files\VideoLAN\VLC"))
out = here / "build" / "vlc"
# dossiers entiers : interface de VLC, extensions, télécommandes, effets de fond, découverte du réseau, archives
SKIP_DIRS = {"gui", "lua", "control", "visualization", "services_discovery", "video_splitter", "stream_extractor", "logger"}
# dossiers dont on ne garde que ceci
ONLY = {
    "access_output": "file dummy", "stream_out": "transcode standard dummy es", "mux": "mp4 wav dummy", "misc": "gnutls xml", "spu": "subsdelay", "text_renderer": "freetype tdummy",
    "video_output": "direct3d11 direct3d9 directdraw wingdi drawable vmem vdummy winhibit",
    "video_filter": "blend deinterlace adjust canvas croppadd postproc scale fps transform rotate",
    "audio_filter": "mad equalizer audio_format tospdif compressor scaletempo scaletempo_pitch speex_resampler ugly_resampler simple_channel_mixer trivial_channel_mixer mono remap normvol gain dolby_surround_decoder param_eq",
    "access": "http https access_mms ftp smb rtp live555 udp tcp sdp filesystem attachment access_concat imem access_imem idummy",
}
# ailleurs, tout sauf ceci : encodeurs, matériel disparu, musiques de consoles, Chromecast
SKIP = set("x265 x26410b qsv aom twolame fluidsynth crystalhd t140 rtpvideo edummy sid gme mod demux_chromecast nsc smf dmxmus demuxdump demux_cdg cdg afile".split())
def short(f): return f.name[3:].removesuffix("_plugin.dll")
def tidy(d, n): return n.removeprefix(d + "_").removeprefix("access_output_").removeprefix("stream_out_").removeprefix("mux_")

if out.exists(): shutil.rmtree(out)
(out / "plugins").mkdir(parents=True)
for f in ("libvlc.dll", "libvlccore.dll"): shutil.copy2(vlc / f, out)
seen = {d: set() for d in ONLY}
for f in sorted((vlc / "plugins").rglob("*.dll")):
    d = f.parent.name; n = short(f)
    if d in SKIP_DIRS or n in SKIP: continue
    if d in ONLY:
        keep = ONLY[d].split(); k = n if n in keep else tidy(d, n)
        if k not in keep: continue
        seen[d].add(k)
    (out / "plugins" / d).mkdir(exist_ok=True); shutil.copy2(f, out / "plugins" / d)
lost = {d: set(ONLY[d].split()) - s for d, s in seen.items() if set(ONLY[d].split()) - s}
if lost: sys.exit(f"modules introuvables : {lost}")
# liste des modules, pour que RLC démarre vite
subprocess.run([str(vlc / "vlc-cache-gen.exe"), str(out / "plugins")], check=True, creationflags=0x08000000)
n = list(out.rglob("*.dll"))
print(len(n), "fichiers,", round(sum(f.stat().st_size for f in n) / 1e6, 1), "Mo, liste :", (out / "plugins" / "plugins.dat").exists())
