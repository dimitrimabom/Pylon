"""Génère packaging/pylon.ico depuis brand/pylon-icon.svg (rendu avec Qt, PNG dans l'ICO)."""
import struct, sys
from pathlib import Path
from PySide6.QtCore import QBuffer, QByteArray, QIODevice, Qt
from PySide6.QtGui import QGuiApplication, QImage, QPainter
from PySide6.QtSvg import QSvgRenderer

root = Path(__file__).resolve().parent.parent
app = QGuiApplication(sys.argv)
svg = (root / "brand" / "pylon-icon.svg").read_text(encoding="utf-8")
sizes, blobs = [16, 24, 32, 48, 64, 128, 256], []
for s in sizes:
    # aux petites tailles, un trait plus épais reste lisible
    r = QSvgRenderer(svg.replace('stroke-width="10"', f'stroke-width="{14 if s <= 24 else 12 if s <= 48 else 10}"').encode())
    img = QImage(s, s, QImage.Format_ARGB32)
    img.fill(Qt.transparent)
    p = QPainter(img); r.render(p); p.end()
    ba = QByteArray(); buf = QBuffer(ba); buf.open(QIODevice.WriteOnly); img.save(buf, "PNG")
    blobs.append(bytes(ba))
out = struct.pack("<HHH", 0, 1, len(sizes))
off = 6 + 16 * len(sizes)
for s, b in zip(sizes, blobs):
    out += struct.pack("<BBBBHHII", s % 256, s % 256, 0, 0, 1, 32, len(b), off)
    off += len(b)
(root / "packaging" / "pylon.ico").write_bytes(out + b"".join(blobs))
print("ok", off)
