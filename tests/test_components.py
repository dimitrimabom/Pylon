"""Étape 1 : icônes, police et comportement des composants (vrais clics et vraies touches)."""
import re
from pathlib import Path

import pytest
from PySide6.QtCore import QPoint, QSize, Qt, QUrl
from PySide6.QtGui import QFont, QFontInfo
from PySide6.QtQml import QQmlComponent, QQmlEngine, qmlRegisterSingletonInstance
from PySide6.QtTest import QTest

from assets_loader import ASSETS, IconProvider, load_fonts, recolor
from conftest import ROOT, app
from settings import Settings
from video import Player

QML = ROOT / "src" / "pylon" / "qml"



@pytest.fixture(scope="session")
def moteur():
    """Les panneaux du module PylonUI lisent Settings et Player."""
    settings, player = Settings(), Player()
    qmlRegisterSingletonInstance(Settings, "Pylon", 1, 0, "Settings", settings)
    qmlRegisterSingletonInstance(Player, "Pylon", 1, 0, "Player", player)
    yield settings, player
    player.shutdown()


@pytest.fixture
def show(moteur):
    load_fonts(app)
    engine = QQmlEngine()
    engine.addImportPath(str(QML))
    engine.addImageProvider("icon", IconProvider())
    keep, warnings = [], []
    engine.warnings.connect(lambda ws: warnings.extend(w.toString() for w in ws))

    def _show(body):
        c = QQmlComponent(engine)
        c.setData(("import QtQuick\nimport QtQuick.Window\nimport PylonUI\n"
                   "Window { width: 600; height: 500; visible: true; property var got: null; " + body + " }").encode(), QUrl())
        win = c.create()
        assert win, c.errorString()
        keep.extend([c, win])
        QTest.qWait(60)
        return win
    yield _show
    assert not warnings
    for w in keep[1::2]:
        w.close()


def click(win, x, y):
    QTest.mouseClick(win, Qt.LeftButton, Qt.NoModifier, QPoint(x, y))
    QTest.qWait(30)


def got(win):
    v = win.property("got")
    return v.toVariant() if hasattr(v, "toVariant") else v


def test_toutes_les_icones_se_dessinent():
    p = IconProvider()
    names = [f.stem for f in (ASSETS / "icons").glob("*.svg")]
    assert len(names) >= 205
    vides = []
    for n in names:
        img = p.requestImage(f"{n}/ffffff/ff0000/00ff00", QSize(), QSize(24, 24))
        if not any(img.pixelColor(x, y).alpha() for x in range(24) for y in range(24)):
            vides.append(n)
    assert vides == []


def test_recoloration_en_une_passe():
    svg = '<a stroke="#8F8F8F"/><b fill="#D37918"/><c fill="#AB6314"/>'
    assert recolor(svg, "#d37918", "#ab6314", "#111111") == '<a stroke="#d37918"/><b fill="#ab6314"/><c fill="#111111"/>'


def test_inter_est_chargee():
    assert load_fonts(app)
    assert QFontInfo(QFont("Inter")).family() == "Inter"


def test_icones_nommees_dans_le_code_existent():
    names = {f.stem for f in (ASSETS / "icons").glob("*.svg")}
    used = set()
    for f in QML.rglob("*.qml"):
        used |= set(re.findall(r'\b(?:icon|active|trailingIcon): "([a-z0-9_]+)"', f.read_text(encoding="utf-8")))
    assert used and used <= names


def test_bouton(show):
    w = show('PButton { text: "a"; onClicked: got = 1 }')
    click(w, 50, 16)
    assert got(w) == 1
    w = show('PButton { text: "a"; enabled: false; onClicked: got = 1 }')
    click(w, 50, 16)
    assert got(w) is None


def test_interrupteur(show):
    w = show("PToggle { checked: true; focus: true; onToggled: (v) => got = v }")
    click(w, 30, 16)
    assert got(w) is False


def test_choix_souris_et_clavier(show):
    w = show('PSegmented { focus: true; value: "a"; options: [["a","A"],["b","B"],["c","C"]]; onPicked: (v) => { value = v; got = v } }')
    click(w, 290, 18)
    assert got(w) == "c"
    QTest.keyClick(w, Qt.Key_Left)
    assert got(w) == "b"


def test_curseur(show):
    w = show("PSlider { focus: true; from: -10; to: 10; value: 4; defaultValue: 0; stepSize: 0.1; onMoved: (v) => { value = v; got = v } }")
    click(w, 1, 12)
    assert got(w) == -10
    QTest.qWait(600)
    click(w, 359, 12)
    assert got(w) == 10
    QTest.qWait(600)
    QTest.keyClick(w, Qt.Key_Left)
    assert got(w) == pytest.approx(9.9)
    QTest.mouseDClick(w, Qt.LeftButton, Qt.NoModifier, QPoint(300, 12))
    assert got(w) == 0


@pytest.mark.parametrize("forme", ["", "ticks: 10;", "ticks: 2; labels: [1, 2, 3];"])
@pytest.mark.parametrize("v", [0, 0.1, 0.4286, 0.7, 1])
def test_curseur_clic_sur_la_poignee_ne_change_rien(show, v, forme):
    w = show(f"PSlider {{ id: s; {forme} Component.onCompleted: got = s.place({v}) }}")
    x = round(got(w) + 4)
    w = show("PSlider { " + forme + " onMoved: (v) => got = v }")
    click(w, x, 12)
    assert got(w) == pytest.approx(v, abs=0.004)


def test_liste_deroulante(show):
    w = show('PDropdown { focus: true; options: [[1,"Un"],[2,"Deux"],[3,"Trois"]]; value: 1; onPicked: (v) => { value = v; got = v } }')
    click(w, 100, 18)
    QTest.qWait(250)
    click(w, 100, 56 + 46 + 20)          # deuxième ligne
    assert got(w) == 2
    QTest.qWait(250)
    QTest.keyClick(w, Qt.Key_Down)       # liste fermée : passe au suivant
    assert got(w) == 3
    QTest.keyClick(w, Qt.Key_Space)
    QTest.qWait(250)
    QTest.keyClick(w, Qt.Key_Escape)
    QTest.qWait(250)
    assert got(w) == 3


def test_menu_au_clavier_saute_les_lignes_inactives(show):
    w = show('PMenu { visible: true; items: [{id:1,text:"a",enabled:false},{sep:true},{id:2,text:"b"},{id:3,text:"c"}]; onPicked: (i) => got = i }')
    QTest.qWait(250)
    QTest.keyClick(w, Qt.Key_Down)
    QTest.keyClick(w, Qt.Key_Return)
    assert got(w) == 2


def test_champ_une_seule_ligne(show):
    w = show("PTextField { id: f; onAccepted: got = f.text }")
    click(w, 60, 18)
    for k in "abc":
        QTest.keyClick(w, k)
    QTest.keyClick(w, Qt.Key_Return)
    assert got(w) == "abc"


def test_onglets(show):
    w = show('PTabs { current: "a"; tabs: ["a","b","c"].map(i => ({id: i, label: i, icon: "video"})); onPicked: (i) => got = i }')
    click(w, 330, 25)
    assert got(w) == "c"


def test_dialogue(show):
    w = show("PDialog { visible: true; width: 500; height: 300; x: 0; y: 0; onSaved: got = 1; onClosed: got = (got || 0) + 10 }")
    QTest.qWait(250)
    click(w, 430, 264)
    QTest.qWait(300)
    assert got(w) == 11
    w = show("PDialog { visible: true; canSave: false; width: 500; height: 300; x: 0; y: 0; onSaved: got = 1; onClosed: got = (got || 0) + 10 }")
    QTest.qWait(250)
    click(w, 430, 264)
    assert got(w) is None
    QTest.keyClick(w, Qt.Key_Escape)
    QTest.qWait(300)
    assert got(w) == 10


def test_aucun_import_d_image_figma():
    assert not [f for f in Path(ASSETS).rglob("*") if f.suffix.lower() in {".png", ".jpg", ".jpeg"}]
