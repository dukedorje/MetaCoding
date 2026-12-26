#!/bin/sh
# Replay the explore-laws fallback enumerator. No network, no GHC.
# Workdir may be anywhere; the script path is this file's directory.
set -eu
cd "$(dirname "$0")"
python3 enumerate.py > evidence.log
echo "wrote $(pwd)/evidence.log" >&2
python3 -c '
import json
d=json.load(open("evidence.log"))
holds=[n["law"] for n in d["named_laws"] if n["holds"]]
fails=[(n["law"], n["counterexample"]) for n in d["named_laws"] if not n["holds"]]
print("holds", len(holds))
print("rejected", len(fails))
print("terms", d["term_count_size_le_4"], "behaviours", d["distinct_behaviours"])
'
