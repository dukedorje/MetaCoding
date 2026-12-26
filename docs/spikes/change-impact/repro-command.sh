#!/bin/sh
# Replay the change-impact rehearsal. No network. Stdlib only.
cd "$(dirname "$0")" || exit 1
python3 evidence.code > evidence.log 2>evidence.result
status=$?
cat evidence.result
exit "$status"
