#!/bin/sh
# Replay from this directory. No network. Python 3 standard library only.
set -eu
cd "$(dirname "$0")"
log=$(mktemp)
trap 'rm -f "$log"' EXIT
python3 score.py > "$log"
cat "$log"
cmp evidence.log "$log"
python3 - << 'PY'
from pathlib import Path
log = Path("evidence.log").read_text()
required = [
    "FIT t=0/k=6 key6=4 grid81=17 held71=17 train=0",
    "FIT t=1/k=4 key6=0 grid81=0 held71=0 train=0",
    "ARM plain stop=14 adopted=t=0/k=6",
    "ARM cheap stop=13 adopted=t=0/k=6",
    "ARM ai-feature stop=4 adopted=t=1/k=4",
    "ARM ai-complete stop=1 adopted=t=1/k=4",
    "ARM bad stop=30 adopted=t=0/k=6",
    "B=1 plain=abstain cheap=abstain ai-feature=abstain ai-complete=t=1/k=4@key6:0/grid:0 bad=abstain",
    "B=14 plain=t=0/k=6@key6:4/grid:17",
    "CONTROL fewer_identity tested=8 adopted=abstain",
    "CONTROL space_surgery removed=t=0/k=6 stop=19 adopted=t=1/k=4 tag=invalid_transfer",
    "CONTROL memorize train=0 key6=5 held71=37 tag=not_transfer",
    "CONTROL oracle_key_order stop=1 adopted=t=1/k=4 tag=leakage",
    "PROBE reexpr_vs_t1_k4 mismatches=0",
    "ASSERTIONS ok",
]
missing = [line for line in required if line not in log]
if missing:
    raise SystemExit("evidence.log missing:\n" + "\n".join(missing))
print("evidence.log matches pinned lines")
PY
