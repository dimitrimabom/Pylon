"""Traduction française : rien d'oublié, langue suivie et changée en marche."""
import re

from conftest import ROOT, app
from PySide6.QtCore import QCoreApplication

import i18n

TS = ROOT / "src" / "pylon" / "i18n" / "pylon_fr.ts"


def test_aucun_texte_oublie():
    s = TS.read_text(encoding="utf-8")
    assert s.count("<source>") > 900
    assert "unfinished" not in s and not re.search(r"<translation>\s*</translation>", s)


def test_les_marques_de_place_sont_gardees():
    for src, fr in re.findall(r"<source>(.*?)</source>.*?<translation>(.*?)</translation>", TS.read_text(encoding="utf-8"), re.S):
        assert sorted(re.findall(r"%\d", src)) == sorted(re.findall(r"%\d", fr)), (src, fr)


def test_changer_de_langue():
    try:
        i18n.install(app, "fr")
        assert QCoreApplication.translate("Pylon", "Default") == "Par défaut"
        i18n.install(app, "en")
        assert QCoreApplication.translate("Pylon", "Default") == "Default"
    finally:
        i18n.install(app, "en")
