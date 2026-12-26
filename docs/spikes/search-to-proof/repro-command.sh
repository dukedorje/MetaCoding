#!/bin/sh
# Search a tiny rank-fold grammar against pickLatest, then check emitted Lean.
# Compiler failures propagate. Writes only under a fresh temp directory.
set -eu
ROOT="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
REPO="$(CDPATH= cd -- "$ROOT/../../.." && pwd)"
LEAN="${LEAN:-$HOME/.elan/bin/lean}"
OUT="$(mktemp -d "${SEARCH_TO_PROOF_OUT:-${TMPDIR:-/tmp}}/search-to-proof.XXXXXXXX")"
cd "$REPO"
"$LEAN" +leanprover/lean4:v4.35.0 --version
SEARCH_LIB=0 bun test "$ROOT/search.ts"
SEARCH_OUT="$OUT" bun "$ROOT/emit.ts"
"$LEAN" +leanprover/lean4:v4.35.0 "$OUT/SearchCert.lean" > "$OUT/cert.out" || {
  cat "$OUT/cert.out" >&2
  exit 1
}
cat "$OUT/cert.out"
if grep -q sorryAx "$OUT/cert.out"; then
  echo "sorryAx in certificate" >&2
  exit 1
fi
set +e
"$LEAN" +leanprover/lean4:v4.35.0 "$OUT/SearchReject.lean" > "$OUT/reject.out" 2>&1
status=$?
set -e
if [ "$status" -eq 0 ]; then
  echo "impostor reused decode_stream" >&2
  exit 1
fi
# A type error elsewhere is not evidence about this candidate. Check the
# location, term and expected saturated expression in Lean 4.35's diagnostic.
line=$(awk '/^  decode_stream$/ { print NR }' "$OUT/SearchReject.lean")
if [ "$status" -ne 1 ] || [ "$(grep -c 'error:' "$OUT/reject.out")" -ne 1 ] ||
   ! grep -Fq "SearchReject.lean:$line:2: error: Type mismatch" "$OUT/reject.out" ||
   ! grep -Fxq '  decode_stream' "$OUT/reject.out" ||
   ! grep -Fq 'acc.max ((rank + 1).min 3)' "$OUT/reject.out"; then
  echo "unexpected diagnostic from the negative control" >&2
  cat "$OUT/reject.out" >&2
  exit 1
fi
echo "CERTIFICATE accepted selected fold via decode_stream and stream_batch"
echo "REJECTED saturating impostor is not decode_stream (type mismatch)"
echo "lean-out: $OUT"
echo "workdir: $ROOT"
