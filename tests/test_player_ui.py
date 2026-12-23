"""Étape 2 : le lecteur entier, dans un processus à part (libVLC et la fenêtre réelles)."""
import os
import subprocess
import sys

import pytest
from conftest import ROOT


@pytest.mark.parametrize("parcours", ["fenetre", "ecran", "panneaux", "gauche", "biblio", "musique", "dialogues", "reglages", "accueil", "perso", "clavier"])
def test_parcours_du_lecteur(clip, parcours):
    r = subprocess.run([sys.executable, str(ROOT / "tests" / "drive_player.py"), parcours], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=90)
    assert "PARCOURS OK" in r.stdout, r.stdout[-2000:] + r.stderr[-4000:]
    alertes = [ligne for ligne in r.stderr.splitlines() if ".qml:" in ligne]
    assert not alertes, "\n".join(alertes)


@pytest.mark.parametrize("moitie", ["1", "2"])
@pytest.mark.parametrize("langue", ["en", "fr"])
def test_controle_des_ecrans(clip, langue, moitie):
    """Aucun texte coupé ou superposé, tout s'atteint au clavier et porte un nom."""
    r = subprocess.run([sys.executable, str(ROOT / "tests" / "drive_player.py"), "controle", moitie, "strict"], capture_output=True, text=True, encoding="utf-8",
                       errors="replace", timeout=90, env={**os.environ, "PYLON_LANG": langue, "PYTHONIOENCODING": "utf-8"})
    assert "PARCOURS OK" in r.stdout, r.stdout[-3000:] + r.stderr[-3000:]
