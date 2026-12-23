"""Police Inter et icônes SVG recolorées, livrées avec l'appli (dossier assets/)."""
import re
import sys
from functools import lru_cache
from pathlib import Path

from PySide6.QtCore import QSize, Qt
from PySide6.QtGui import QFont, QFontDatabase, QImage, QPainter
from PySide6.QtQuick import QQuickImageProvider
from PySide6.QtSvg import QSvgRenderer

ASSETS = (Path(sys._MEIPASS) if getattr(sys, "frozen", False) else Path(__file__).parent) / "assets"

# couleurs d'origine des SVG : gris, accent, accent assombri (icônes bicolores)
GRAY, ACCENT, ACCENT_MID = "#8f8f8f", "#d37918", "#ab6314"


def load_fonts(app):
    """Charge Inter et en fait la police de l'appli ; renvoie False si un fichier manque."""
    ids = [QFontDatabase.addApplicationFont(str(f)) for f in sorted((ASSETS / "fonts").glob("*.ttf"))]
    font = QFont("Inter")
    font.setPixelSize(14)
    font.setHintingPreference(QFont.PreferNoHinting)   # formes et largeurs identiques au design
    font.setStyleStrategy(QFont.NoSubpixelAntialias)   # lissage gris, sans franges de couleur
    app.setFont(font)
    return bool(ids) and -1 not in ids


@lru_cache(maxsize=None)
def _source(name):
    return (ASSETS / "icons" / f"{name}.svg").read_text(encoding="utf-8")


def recolor(svg, gray, accent, mid):
    """Remplace les trois couleurs en une seule passe (une couleur choisie peut valoir une autre d'origine)."""
    table = {GRAY: gray, ACCENT: accent, ACCENT_MID: mid}
    return re.sub("|".join(table), lambda m: table[m.group(0).lower()], svg, flags=re.IGNORECASE)


class IconProvider(QQuickImageProvider):
    """image://icon/<nom>/<gris>/<accent>/<accent assombri> (couleurs en rrggbb, sans #)."""

    def __init__(self):
        super().__init__(QQuickImageProvider.Image)

    def requestImage(self, ident, size, requested):
        name, *colors = ident.split("/")
        side = requested if requested.width() > 0 and requested.height() > 0 else QSize(24, 24)
        img = QImage(side, QImage.Format_ARGB32_Premultiplied)
        img.fill(Qt.transparent)
        try:
            svg = recolor(_source(name), *("#" + c for c in colors))
        except (OSError, TypeError):
            print(f"icône introuvable ou mal demandée : {ident}", file=sys.stderr)
            return img
        renderer = QSvgRenderer(svg.encode("utf-8"))
        renderer.setAspectRatioMode(Qt.KeepAspectRatio)
        painter = QPainter(img)
        renderer.render(painter)
        painter.end()
        return img
