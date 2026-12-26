#!/bin/sh
# Rebuild the pinned homoiconic kernel and rerun this spike.
# Expects ../homoiconic relative to the MetaCoding repo root, or $HOMOICONIC.
# Uses the kernel's lean-toolchain (leanprover/lean4:v4.35.0) via elan. No network.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
SRC=${HOMOICONIC:-"$ROOT/../homoiconic"}
PIN=3122521938cc8c953b0915eb0a52740af8a836f3
if [ -x "$HOME/.elan/bin/lake" ]; then
  PATH="$HOME/.elan/bin:$PATH"
fi
command -v lake >/dev/null
command -v git >/dev/null
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
git -C "$SRC" archive "$PIN" kernel | tar -x -C "$WORK"
cp -f "$ROOT/docs/spikes/reflect/ChargeProbe.lean" "$WORK/kernel/ChargeProbe.lean"
printf '\n[[lean_exe]]\nname = "chargeProbe"\nroot = "ChargeProbe"\n' >> "$WORK/kernel/lakefile.toml"
cd "$WORK/kernel"
lake build chargeProbe reflectCostBench
./.lake/build/bin/chargeProbe
./.lake/build/bin/reflectCostBench codes-text 16 20
./.lake/build/bin/reflectCostBench codes-text 2000000 3
./.lake/build/bin/reflectCostBench equal-text 2000000 3
