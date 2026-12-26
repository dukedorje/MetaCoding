#!/bin/sh
# Replay the minimal-state spike. Standard library only. No network. No repo writes.
set -eu
ROOT="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
python3 "$ROOT/check.py"
