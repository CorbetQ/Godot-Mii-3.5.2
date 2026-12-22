#!/usr/bin/env bash
# Offline production session after installing tools/audio/requirements.txt.
set -euo pipefail
cd "$(dirname "$0")"
export PLAZA_BANK="${PLAZA_BANK:-$HOME/.cache/plaza-instruments}"
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 PYTHONDONTWRITEBYTECODE=1
project="$PLAZA_BANK/plaza.le_bal_des_voisins"
python3 compose.py --midi-dir "$project/midi"
python3 compose.py --check
python3 auditions.py
python3 auditions.py --check
python3 build.py --stems
python3 review.py
python3 check_studio.py --full
node check_player.js
python3 portable.py "$project/Le-Bal-des-voisins.html"
echo "Session vérifiée dans $project"
