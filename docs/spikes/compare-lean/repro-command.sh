#!/bin/sh
# Reproduce the compare-lean spike. Uses the already-installed elan toolchain.
# Does not download, install, or write outside a temp directory.
set -eu
ROOT="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
LEAN="${LEAN:-$HOME/.elan/bin/lean}"
OUT="$(mktemp -d "${COMPARE_LEAN_OUT:-${TMPDIR:-/tmp}}/compare-lean.XXXXXXXX")"

cd "$ROOT"
"$LEAN" +leanprover/lean4:v4.35.0 --version
"$LEAN" +leanprover/lean4:v4.35.0 src/Compare.lean \
  -c "$OUT/Compare.c" -o "$OUT/Compare.olean" > "$OUT/lean.out" || { cat "$OUT/lean.out" >&2; exit 1; }
cat "$OUT/lean.out"
if grep -q sorryAx "$OUT/lean.out"; then
  echo "sorryAx in axiom report" >&2
  exit 1
fi
if grep -n sorry src/Compare.lean; then
  echo "source contains sorry" >&2
  exit 1
fi
extract() {
  awk -v name="$1" '
    $0 ~ "^LEAN_EXPORT lean_object\\* " name "\\(lean_object\\* v_" { p = 1 }
    p { print }
    p && /^}/ { exit }
  ' "$OUT/Compare.c"
}
echo "----- l_caller (csimp) -----"
extract l_caller
echo "----- l_callerPlain (no csimp) -----"
extract l_callerPlain
echo "----- l_reference (exported body, not the caller) -----"
extract l_reference
caller_body="$(extract l_caller)"
plain_body="$(extract l_callerPlain)"
printf '%s\n' "$caller_body" | grep -q 'l_sentBody'
printf '%s\n' "$caller_body" | grep -q 'l_streamBody' && {
  echo "caller still mentions streamBody" >&2
  exit 1
}
printf '%s\n' "$plain_body" | grep -q 'l_referencePlain'
extract l_referencePlain | grep -q 'l_streamBody'
echo "c-file: $OUT/Compare.c"
echo "workdir: $ROOT"
