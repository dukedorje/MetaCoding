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
cp -f "$ROOT/docs/spikes/reflect/RunnerBench.lean" "$WORK/kernel/RunnerBench.lean"
printf '\n[[lean_exe]]\nname = "chargeProbe"\nroot = "ChargeProbe"\n\n[[lean_exe]]\nname = "runnerBench"\nroot = "RunnerBench"\n' >> "$WORK/kernel/lakefile.toml"
cd "$WORK/kernel"
lake build chargeProbe runnerBench
# A printed FAIL is a failed run even if a binary returns zero.
set +e
probe=$(./.lake/build/bin/chargeProbe)
probe_rc=$?
printf '%s\n' "$probe"
set -e
printf '%s\n' "$probe" | grep -q FAIL && exit 1
test "$probe_rc" -eq 0
set +e
runner=$(./.lake/build/bin/runnerBench)
runner_rc=$?
printf '%s\n' "$runner"
set -e
printf '%s\n' "$runner" | grep -q FAIL && exit 1
test "$runner_rc" -eq 0
# The candidate's tail loop must show up in this executable's C.
cfile=$(find .lake/build/ir -name 'RunnerBench.c' -print -quit)
test -n "$cfile"
if ! grep -q 'boundedLenTR' "$cfile"; then
  echo "FAIL candidate boundedLenTR missing from generated C"
  exit 1
fi
if ! grep -q 'runCand' "$cfile" || ! grep -q 'candCostWithin' "$cfile"; then
  echo "FAIL candidate table missing from generated C"
  exit 1
fi
echo "ok caller C mentions boundedLenTR, candCostWithin, and runCand"
