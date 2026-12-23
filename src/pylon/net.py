"""Petits téléchargements : listes .m3u et sous-titres donnés par une adresse."""
import hashlib
import os
import re
import urllib.request
from pathlib import Path
from urllib.parse import unquote, urljoin, urlsplit

SUB_EXT = (".srt", ".ass", ".ssa", ".sub", ".vtt")


def fetch(url, limit):
    """Contenu d'une adresse http(s), `limit` octets au plus ; ValueError si c'est plus gros ou une autre sorte d'adresse."""
    if urlsplit(url).scheme.lower() not in ("http", "https"):
        raise ValueError("adresse non prise en charge")
    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "Pylon"}), timeout=10) as r:
        data = r.read(limit + 1)
    if len(data) > limit:
        raise ValueError("fichier trop gros")
    return data


def parse_m3u(text, base):
    """Lignes d'une liste -> [(chemin ou adresse, titre)]. base : dossier (Path) ou adresse de la liste."""
    out, title = [], ""
    for ln in text.splitlines():
        ln = ln.strip().lstrip("\ufeff")
        if ln.upper().startswith("#EXTINF"):
            title = ln.split(",", 1)[1].strip() if "," in ln else ""
        elif ln and not ln.startswith("#"):
            if "://" in ln or (isinstance(base, Path) and Path(ln).is_absolute()):
                out.append((ln, title))
            else:
                out.append((str(base / ln) if isinstance(base, Path) else urljoin(base, ln), title))
            title = ""
    return out


def expand(url):
    """Une adresse de liste .m3u donne ses éléments ; tout le reste (vidéo, direct HLS, liste illisible) est rendu tel quel."""
    if not urlsplit(url).path.lower().endswith((".m3u", ".m3u8")):
        return [(url, "")]
    try:
        text = fetch(url, 8_000_000).decode("utf-8", "replace")
    except (OSError, ValueError):
        return [(url, "")]
    if "#EXT-X-" in text:                 # un direct découpé en morceaux : à libVLC de le lire
        return [(url, "")]
    return parse_m3u(text, url) or [(url, "")]


def fetch_subtitle(url, folder):
    """Télécharge un fichier de sous-titres dans `folder` ; renvoie son chemin, ou lève ValueError/OSError."""
    data = fetch(url, 5_000_000)
    head = data[:4000].decode("utf-8", "replace").lstrip("\ufeff \r\n\t")
    if head[:200].lower().startswith(("<!doctype", "<html")):
        raise ValueError("page web")
    name = re.sub(r'[\\/:*?"<>|\x00-\x1f]', "_", unquote(os.path.basename(urlsplit(url).path)))[-120:].strip(". ") or "subtitles"
    if not name.lower().endswith(SUB_EXT):
        ext = ".vtt" if head.startswith("WEBVTT") else ".ass" if "[Script Info]" in head else ".srt" if "-->" in head else ""
        if not ext:
            raise ValueError("pas des sous-titres")
        name += ext
    out = Path(folder) / hashlib.sha1(url.encode()).hexdigest()[:10]
    out.mkdir(parents=True, exist_ok=True)
    (out / name).write_bytes(data)
    return str(out / name)
