#!/bin/sh
# Replay the Python enumerator. Prints JSON on stdout.
# Does not write evidence.log unless EXPLORE_LAWS_WRITE_LOG=1.
# QuickSpec is separate: see finding.md (needs the local GHC prefix).
set -eu
cd "$(dirname "$0")"
if [ "${EXPLORE_LAWS_WRITE_LOG:-}" = 1 ]; then
  python3 enumerate.py > evidence.log
  echo "wrote $(pwd)/evidence.log" >&2
  python3 -c 'import json; d=json.load(open("evidence.log")); print("terms", d["term_count"], "discovered", len(d["discovered_examples"]))'
else
  python3 enumerate.py
fi
