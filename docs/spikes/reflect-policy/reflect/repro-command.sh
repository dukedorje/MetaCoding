#!/bin/sh
# Explicit opt-in to the existing sibling binary.
set -eu
cd "$(dirname "$0")"
python3 -IB check.py
