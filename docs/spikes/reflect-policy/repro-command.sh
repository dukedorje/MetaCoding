#!/bin/sh
# Replay the reflect-policy probe orders. No network. No holdout file.
set -eu
cd "$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
export PYTHONDONTWRITEBYTECODE=1
root=$PWD
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -f policy.py "$work/"
cd "$work"
python3 policy.py
cmp orders.json "$root/orders.json"
python3 -I - << 'PY'
import json
orders = json.load(open("orders.json"))
assert isinstance(orders, list) and len(orders) == 3
assert all(sorted(row) == [1, 2, 4, 8, 16, 32, 64, 128] for row in orders)
report = json.load(open("results.json"))
assert report["holdout_read"] is False
assert report["narrow_claim_allowed"] is False
assert [m["rejected"] for m in report["mutations"][:3]] == [True, True, True]
assert report["mutations"][3]["rejected"] is False
assert report["mutations"][4]["matches"] is True
print("replay-ok", orders)
PY
python3 -I "$root/reflect/check.py"
