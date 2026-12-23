"""Met à jour les traductions : python packaging/translate.py [langue…]

Relit les textes du QML et de Python, complète src/pylon/i18n/pylon_<langue>.ts (à traduire avec Qt Linguist ou un éditeur de texte)
puis compile les .qm lus par Pylon. Une nouvelle langue : python packaging/translate.py es
"""
import json
import re
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

import PySide6

ROOT = Path(__file__).resolve().parent.parent / "src" / "pylon"
TOOLS = Path(PySide6.__file__).parent
LITERAL = re.compile(r'\b(?:tr|N)\("Pylon", ("(?:[^"\\]|\\.)*")')


def update(langs):
    qml = [str(f) for f in sorted((ROOT / "qml").rglob("*.qml")) if f.name != "Demo.qml"]
    with tempfile.TemporaryDirectory() as tmp:
        # lupdate ne suit pas nos fonctions Python : leurs textes lui sont donnés dans un petit fichier JavaScript
        texts = sorted({json.loads(t) for f in ROOT.glob("*.py") for t in LITERAL.findall(f.read_text(encoding="utf-8"))})
        js = Path(tmp) / "python.js"
        js.write_text("\n".join(f'qsTranslate("Pylon", {json.dumps(t, ensure_ascii=False)})' for t in texts), encoding="utf-8")
        for lang in langs:
            ts = ROOT / "i18n" / f"pylon_{lang}.ts"
            for cmd in ([TOOLS / "lupdate.exe", *qml, js, "-no-obsolete", "-locations", "none", "-source-language", "en", "-target-language", lang, "-ts", ts],
                        [TOOLS / "lrelease.exe", ts, "-qm", ts.with_suffix(".qm")]):
                subprocess.run([str(c) for c in cmd], check=True, stdout=subprocess.DEVNULL)
            left = sum(1 for t in ET.parse(ts).iter("translation") if t.get("type") == "unfinished")
            print(f"{lang} : {left} texte(s) à traduire")


if __name__ == "__main__":
    update(sys.argv[1:] or sorted(f.stem.partition("_")[2] for f in (ROOT / "i18n").glob("pylon_*.ts")))
