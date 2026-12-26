#!/bin/sh
# Replay the conductor rehearsal. No network. Run from anywhere.
cd "$(dirname "$0")" || exit 1
bun rehearsal.mjs > evidence.log
status=$?
tail -n 5 evidence.log
exit $status
