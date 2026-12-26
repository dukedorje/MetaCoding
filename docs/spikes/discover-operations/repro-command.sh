#!/usr/bin/env bash
# Re-run the discover-operations probes. Workdir: repo root.
set -eu
# tee is last in the pipeline; keep a failing probe visible.
set -o pipefail
cd "$(dirname "$0")/../../.."
OUT="${1:-/dev/null}"
WORK="$(mktemp -d)"
RUST_BIN="$WORK/selector"
trap 'rm -f "$RUST_BIN" "$WORK/keys"; rmdir "$WORK"' EXIT
{
  echo "=== rustc idiom ==="
  rustc --edition 2021 -O -o "$RUST_BIN" docs/spikes/discover-operations/rust_max_by_key.rs
  "$RUST_BIN"
  echo "=== bun kernel ==="
  bun docs/spikes/discover-operations/probe.ts > "$WORK/keys" || {
    echo "bun probe failed"; cat "$WORK/keys"; exit 1; }
  # Strip TS key block from the human log; the python step consumes the full file.
  awk 'BEGIN{p=1} /^TS_KEYS_BEGIN$/{p=0} p{print} /^TS_KEYS_END$/{p=1}' "$WORK/keys"
  echo "=== python ast bucket ==="
  python3 docs/spikes/discover-operations/bucket_probe.py < "$WORK/keys"
  echo "=== residue ==="
  echo "rust binary path is mktemp and removed on exit; repo tree has no build output"
} 2>&1 | tee "$OUT"
