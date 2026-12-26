#!/bin/sh
# Replay from this directory. Python 3 stdlib only. No network.
set -eu
cd "$(dirname "$0")"
python3 evidence.code
