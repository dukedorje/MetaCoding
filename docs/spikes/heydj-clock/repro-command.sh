#!/bin/sh
# Replay the heydj-clock spike. Requires bun, HeyDJ's installed svelte, and HEYDJ_ROOT.
# Does not write into the HeyDJ tree. No network.
set -eu
if [ -z "${HEYDJ_ROOT:-}" ]; then
  echo "Set HEYDJ_ROOT to a HeyDJ checkout that still has src/lib/deck/deck-state.svelte.ts" >&2
  exit 2
fi
cd "$HEYDJ_ROOT"
HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
echo "=== FIXTURE=published120 ==="
FIXTURE=published120 bun "$HERE/evidence.code"
echo "=== FIXTURE=shipped ==="
FIXTURE=shipped bun "$HERE/evidence.code"
