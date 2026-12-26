"""Génère brand/banner.svg et banner.png : une ligne de pylônes au crépuscule, dont le câble est la barre de lecture."""
import random
import sys
from pathlib import Path

from PySide6.QtCore import QRectF, Qt
from PySide6.QtGui import QFont, QFontDatabase, QGuiApplication, QImage, QPainter, QPainterPath
from PySide6.QtSvg import QSvgRenderer

root = Path(__file__).resolve().parent.parent
app = QGuiApplication(sys.argv)
FONTS = root / "brand" / "fonts"
W, H = 1280, 400


def text(s, x, y, px, face, spacing=0.0):
    """Le texte en tracés : GitHub n'a pas la police Chakra Petch."""
    fam = QFontDatabase.applicationFontFamilies(QFontDatabase.addApplicationFont(str(FONTS / face)))[0]
    f = QFont(fam)
    f.setPixelSize(px)
    f.setWeight({"ChakraPetch_700Bold.ttf": QFont.Bold, "ChakraPetch_400Regular.ttf": QFont.Normal}[face])
    f.setLetterSpacing(QFont.AbsoluteSpacing, spacing)
    f.setHintingPreference(QFont.PreferNoHinting)
    p = QPainterPath()
    p.addText(x, y, f, s)
    d, i = [], 0
    while i < p.elementCount():
        e = p.elementAt(i)
        if e.type == QPainterPath.CurveToElement:
            a, b = p.elementAt(i + 1), p.elementAt(i + 2)
            d.append(f"C{e.x:.1f} {e.y:.1f} {a.x:.1f} {a.y:.1f} {b.x:.1f} {b.y:.1f}")
            i += 3
            continue
        d.append(f"{'M' if e.type == QPainterPath.MoveToElement else 'L'}{e.x:.1f} {e.y:.1f}")
        i += 1
    return " ".join(d)


# pylônes, du plus loin au plus proche : (axe, pied, échelle, couleur)
TOWERS = [(602, 306, .30, "#3d6f92"), (668, 311, .50, "#2f6f9b"), (780, 321, .92, "#2b86bd"), (1010, 366, 2.3, "#38BDF8")]
AFTER = (1620, 440, 5.2)      # le suivant, hors de l'image


def at(t, px, py):            # un point du logo (120 × 120) placé sur le pylône
    x, foot, s = t[:3]
    return x + (px - 60) * s, foot + (py - 114) * s


def cable(a, b, px, py):
    (x1, y1), (x2, y2) = at(a, px, py), at(b, px, py)
    sag = 17 * (a[2] + b[2]) / 2
    return (x1, y1), ((x1 + x2) / 2, (y1 + y2) / 2 + 2 * sag), (x2, y2)


def split(c, t):
    p, q, r = c
    m = lambda u, v: (u[0] + (v[0] - u[0]) * t, u[1] + (v[1] - u[1]) * t)
    a, b = m(p, q), m(q, r)
    z = m(a, b)
    return (p, a, z), (z, b, r)


def d(c):
    (a, b), (e, f), (g, h) = c
    return f"M{a:.1f} {b:.1f}Q{e:.1f} {f:.1f} {g:.1f} {h:.1f}"


out = []
rnd = random.Random(7)
for _ in range(70):
    x, y = rnd.uniform(0, W), rnd.uniform(0, 1) ** 1.6 * 190
    out.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{rnd.choice((.6, .8, 1.1))}" fill="#fff" opacity="{rnd.uniform(.15, .6) * (1 - y / 230):.2f}"/>')
out.append('<path d="M0 304C120 280 210 292 330 300S520 286 640 298S860 282 1000 296S1180 280 1280 292V400H0Z" fill="#12314a"/>')
line = [*TOWERS, AFTER]
wires, lit = [], []
for i, (a, b) in enumerate(zip(line, line[1:])):
    w = .5 + 1.1 * a[2]
    for px, py in ((30, 42), (45, 22)):
        wires.append(f'<path d="{d(cable(a, b, px, py))}" stroke="#7fb4d6" stroke-opacity=".5" stroke-width="{w * .7:.2f}"/>')
    c = cable(a, b, 90, 42)
    if i < 2:
        lit.append((d(c), w + 1.2))
    elif i == 2:
        done, rest = split(c, .45)
        lit.append((d(done), 3.6))
        wires.append(f'<path d="{d(rest)}" stroke="#7fb4d6" stroke-opacity=".5" stroke-width="2"/>')
        knob = done[2]
    else:
        wires.append(f'<path d="{d(c)}" stroke="#7fb4d6" stroke-opacity=".5" stroke-width="2.4"/>')
out.append('<g fill="none" stroke-linecap="round">' + "".join(wires) + "</g>")
for x, foot, s, col in TOWERS[:3]:
    out.append(f'<use href="#mark" transform="translate({x - 60 * s:.1f} {foot - 114 * s:.1f}) scale({s})" stroke="{col}"/>')
out.append('<path d="M0 330C160 306 300 316 460 324S760 306 900 322S1160 336 1280 318V400H0Z" fill="#0b2136"/>')
x, foot, s, col = TOWERS[3]
out.append(f'<use href="#mark" transform="translate({x - 60 * s:.1f} {foot - 114 * s:.1f}) scale({s})" stroke="{col}"/>')
out.append('<g fill="none" stroke="#7DD8FF" stroke-linecap="round">' + "".join(f'<path d="{p}" stroke-width="{w * 3.2:.1f}" stroke-opacity=".16"/><path d="{p}" stroke-width="{w:.1f}"/>' for p, w in lit) + "</g>")
out.append(f'<circle cx="{knob[0]:.1f}" cy="{knob[1]:.1f}" r="34" fill="url(#halo)"/><rect x="{knob[0] - 5:.1f}" y="{knob[1] - 14:.1f}" width="10" height="28" rx="3.5" fill="#fff"/>')
out.append('<path d="M0 366C200 350 420 358 640 364S1000 344 1280 358V400H0Z" fill="#06121f"/>')

svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" role="img" aria-label="RLC">
<defs>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#050d18"/><stop offset=".35" stop-color="#0c2a45"/><stop offset=".6" stop-color="#2a6285"/><stop offset=".78" stop-color="#e09a62"/></linearGradient>
<linearGradient id="calm" x1="0" x2="1"><stop offset="0" stop-color="#06121f" stop-opacity=".9"/><stop offset=".34" stop-color="#06121f" stop-opacity=".6"/><stop offset=".58" stop-color="#06121f" stop-opacity="0"/></linearGradient>
<radialGradient id="sun" gradientUnits="userSpaceOnUse" cx="0" cy="0" r="1" gradientTransform="translate(790 306) scale(430 120)"><stop offset="0" stop-color="#ffe2b0" stop-opacity=".95"/><stop offset=".45" stop-color="#f2a65a" stop-opacity=".4"/><stop offset="1" stop-color="#f2a65a" stop-opacity="0"/></radialGradient>
<radialGradient id="halo"><stop offset="0" stop-color="#aee6ff" stop-opacity=".75"/><stop offset="1" stop-color="#38BDF8" stop-opacity="0"/></radialGradient>
<g id="mark" fill="none" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"><path d="M60 8V22M45 22H75M30 42H90M56 22L36 110M64 22L84 110M45.5 80H74.5"/></g>
</defs>
<rect width="{W}" height="{H}" fill="url(#sky)"/>
<rect width="{W}" height="{H}" fill="url(#sun)"/>
<rect width="{W}" height="{H}" fill="url(#calm)"/>
{chr(10).join(out)}
<path fill="#fff" d="{text("RLC", 68, 196, 124, "ChakraPetch_700Bold.ttf", 0)}"/>
<path fill="#c9dbe8" d="{text("A modern, open source media player", 74, 246, 26, "ChakraPetch_400Regular.ttf", 0)}"/>
</svg>
'''
(root / "brand" / "banner.svg").write_text(svg, encoding="utf-8", newline="\n")
img = QImage(W * 2, H * 2, QImage.Format_RGB32)
p = QPainter(img)
p.setRenderHint(QPainter.Antialiasing)
QSvgRenderer(svg.encode()).render(p, QRectF(0, 0, W * 2, H * 2))
p.end()
img.save(str(root / "brand" / "banner.png"))
print("ok", len(svg))

# logo avec le nom : symbole inchangé + « RLC » en tracés
MARK = "M60 8V22M45 22H75M30 42H90M56 22L36 110M64 22L84 110M45.5 80H74.5"
for nom, trait, encre in (("rlc-logo-dark", "#38BDF8", "#FFFFFF"), ("rlc-logo-light", "#0284C7", "#0E1116"), ("rlc-logo-white", "#FFFFFF", "#FFFFFF"), ("rlc-logo-black", "#000000", "#000000")):
    (root / "brand" / f"{nom}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="22 0 252 120" role="img" aria-label="RLC"><path d="{MARK}" fill="none" stroke="{trait}" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"/><path d="{text("RLC", 108, 90, 88, "ChakraPetch_700Bold.ttf")}" fill="{encre}"/></svg>', encoding="utf-8", newline="\n")
