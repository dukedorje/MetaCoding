#!/bin/sh
# Replay from this directory. No network. Python 3 standard library only.
cd "$(dirname "$0")" || exit 1
python3 check.py
