#!/bin/sh
# Score the frozen JS reconstructions against library-entry's register.py.
# Offline. Python 3, plus node or bun. No packages.
set -eu
cd "$(dirname "$0")"
export PYTHONDONTWRITEBYTECODE=1
REFERENCE=$(mktemp)
export REFERENCE
trap 'rm -f "$REFERENCE"' EXIT

python3 - <<'PY'
import os, importlib.util
import json
from pathlib import Path

root = Path(".").resolve()
reg_path = root.parent / "library-entry" / "bundles" / "common" / "register.py"
spec = importlib.util.spec_from_file_location("register", reg_path)
register = importlib.util.module_from_spec(spec)
spec.loader.exec_module(register)

cases = [
    ("retry", [(10, 7), (10, 7)]),
    ("losers", [(8, 1), (4, 2), (4, 3)]),
    ("hidden", [(1, 7), (1, 9), (2, 4)]),
    ("held1", [(-1, 2), (-1, 2), (-2, 6), (0, 2), (0, 9)]),
    ("held2", [(3, 5), (1, 7), (1, 4), (3, 5)]),
    ("unsafe", [(2**53, 1), (2**53 + 1, 2)]),
]
out = []
for name, writes in cases:
    for rule in ("strict", "tie"):
        flags, state, seen = register.run(rule, writes)
        out.append({
            "name": name,
            "tie": rule == "tie",
            "writes": [[int(rank), int(value)] for rank, value in writes],
            "flags": flags,
            "state": [int(state[0]), int(state[1])],
            "seen": [int(value) for value in seen],
            "state_dec": [str(int(state[0])), str(int(state[1]))],
            "seen_dec": [str(int(value)) for value in seen],
        })
Path(os.environ["REFERENCE"]).write_text(json.dumps(out))
print("reference rows", len(out))
PY

ran=0
if command -v node >/dev/null 2>&1; then
  echo "--- node ---"
  node score.mjs
  ran=1
fi
if command -v bun >/dev/null 2>&1; then
  echo "--- bun ---"
  bun score.mjs
  ran=1
fi
if [ "$ran" -ne 1 ]; then
  echo "need node or bun" >&2
  exit 2
fi
echo ok
