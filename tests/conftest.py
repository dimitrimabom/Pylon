import atexit
import os
import shutil
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
os.environ["QT_QPA_PLATFORM"] = "offscreen"
os.environ["QT_QUICK_BACKEND"] = "software"
os.environ["PYLON_LANG"] = "en"
os.environ["PYLON_DATA"] = tempfile.mkdtemp(prefix="pylon-tests-")   # jamais la vraie bibliothèque
atexit.register(shutil.rmtree, os.environ["PYLON_DATA"], ignore_errors=True)
sys.path.insert(0, str(ROOT / "src" / "pylon"))

import pytest
from PySide6.QtGui import QGuiApplication

app = QGuiApplication.instance() or QGuiApplication([])


@pytest.fixture
def clip():
    f = ROOT / "test" / "test.mp4"
    if not f.exists():
        pytest.skip("test/test.mp4 absent")
    return f
