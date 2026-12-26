#!/bin/sh
# Replay the heydj-clock spike. Requires bun, HeyDJ's installed svelte, and HEYDJ_ROOT.
# Does not write into the HeyDJ tree. No network.
set -eu
if [ -z "${HEYDJ_ROOT:-}" ]; then
  echo "Set HEYDJ_ROOT to a HeyDJ checkout that still has src/lib/deck/deck-state.svelte.ts" >&2
  exit 2
fi
HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
HEYDJ_ROOT=$(cd "$HEYDJ_ROOT" && pwd)
cd "$HEYDJ_ROOT"
echo "=== FIXTURE=published120 ==="
FIXTURE=published120 bun "$HERE/evidence.code"
echo "=== FIXTURE=shipped ==="
FIXTURE=shipped bun "$HERE/evidence.code"
