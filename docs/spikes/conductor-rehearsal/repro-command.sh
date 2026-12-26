#!/bin/sh
# Replay the conductor rehearsal. Compare with evidence.log. Do not replace it.
cd "$(dirname "$0")" || exit 1
tmp=$(mktemp)
bun rehearsal.mjs > "$tmp"
status=$?
if [ "$status" -ne 0 ]; then
  echo "rehearsal failed; evidence.log was not changed" >&2
  tail -n 30 "$tmp" >&2
  rm -f "$tmp"
  exit "$status"
fi
if ! cmp -s evidence.log "$tmp"; then
  echo "replay does not match evidence.log; evidence.log was not changed" >&2
  diff -u evidence.log "$tmp" | head -n 60 >&2
  rm -f "$tmp"
  exit 1
fi
rm -f "$tmp"
echo "replay matches evidence.log"
exit 0
