#!/bin/sh
# Setup de RLC : moteur allégé, puis compression.  sh setup/construire.sh  ->  setup/Output/RLC-Setup-x.y.z.exe
cd "$(dirname "$0")" && "${PYTHON:-python}" moteur.py && MSYS_NO_PATHCONV=1 "$LOCALAPPDATA/Programs/Inno Setup 6/ISCC.exe" /Qp rlc.iss && ls -la Output
