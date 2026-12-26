#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")" && pwd)
guide="$root/guide.txt"
case "${1:-}" in
  --brief)
    cat "$root/brief.md"
    echo
    bun "$root/oracle.ts"
    exit 0 ;;
  --guide) guide="${2:?supply a guide file}" ;;
  "") ;;
  *) echo "usage: $0 [--brief | --guide FILE]" >&2; exit 2 ;;
esac
work=$(mktemp -d)
echo "Scratch and certificates: $work"
cp -f "$guide" "$work/guide.txt"
cp -f "$root"/{Model,Examples,TraceExamples}.lean "$work/"
bun "$root/oracle.ts" > "$work/observations"
cd "$work"
lean_check() {
  "${LEAN:-$HOME/.elan/bin/lean}" +leanprover/lean4:v4.35.0 -DwarningAsError=true "$@"
}
lean_check --version
# Only extract definitions. Never import the original helper declarations.
sed -n '/^def join /,/^  xs.foldl observe none$/p' \
  "$root/../compare-lean/src/Compare.lean" > Inputs.lean
test "$(grep -c '^def ' Inputs.lean)" = 4
if grep -Eq 'theorem|axiom|sorry|^import' Inputs.lean; then exit 1; fi

for op in add sub max; do
  sed "s/Nat.max/Nat.$op/" Inputs.lean > Definitions.lean
  cat Definitions.lean Model.lean "$root"/{Folds,Requirements,Actions,Guards,Main}.lean > Explore.lean
  lean_check --run Explore.lean "$op"
done
for f in max add sub Characterization Order Traces; do
  echo "Checking $f"
  lean_check "$f.lean" | tee "$f.log"
  if grep -q 'sorryAx' "$f.log"; then exit 1; fi
done
