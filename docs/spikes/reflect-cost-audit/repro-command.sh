#!/bin/sh
# Rebuild pinned homoiconic kernel/Reflect and run the cost audit.
# Expects ../homoiconic relative to the MetaCoding repo root, or $HOMOICONIC.
# Toolchain: kernel/lean-toolchain via elan. No network. No timing gates.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
SRC=${HOMOICONIC:-"$ROOT/../homoiconic"}
PIN=3122521938cc8c953b0915eb0a52740af8a836f3
if [ -x "$HOME/.elan/bin/lake" ]; then
  PATH="$HOME/.elan/bin:$PATH"
fi
command -v lake >/dev/null
command -v git >/dev/null
command -v lean >/dev/null
echo "pin $(git -C "$SRC" rev-parse "$PIN")"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
git -C "$SRC" archive "$PIN" kernel | tar -x -C "$WORK"
cp -f "$ROOT/docs/spikes/reflect-cost-audit/Audit.lean" "$WORK/kernel/Audit.lean"
printf '\n[[lean_exe]]\nname = "audit"\nroot = "Audit"\n' >> "$WORK/kernel/lakefile.toml"
cd "$WORK/kernel"
echo "lean $(lake env lean --version | head -n 1)"
lake build audit
set +e
out=$(./.lake/build/bin/audit)
rc=$?
set -e
printf '%s\n' "$out"
printf '%s\n' "$out" | grep -q FAIL && exit 1
test "$rc" -eq 0
# Record compiled names. Absence fails the script: provenance of the
# within-charge path is part of the audit, not a timing result.
hits=$(grep -l 'stepCostWithin' .lake/build/ir/*.c .lake/build/ir/*/*.c .lake/build/ir/*/*/*.c 2>/dev/null | wc -l | tr -d ' ')
echo "c-files-mentioning-stepCostWithin $hits"
test "$hits" -gt 0
echo "audit-ok"
