#!/bin/sh
set -eu
cd "$(dirname "$0")"
actual=$(python3 -IB evaluate.py)
printf '%s\n' "$actual" | diff -u evidence.json -
python3 -IB -c 'import json; d=json.load(open("evidence.json")); print(d["totals"]); print(d["ledger"])'
