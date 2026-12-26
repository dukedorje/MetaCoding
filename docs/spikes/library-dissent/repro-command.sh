#!/bin/sh
# Replay the library-dissent synthetic check. Offline. Python 3 standard library only.
set -eu
cd "$(dirname "$0")"
export PYTHONDONTWRITEBYTECODE=1
python3 check.py
