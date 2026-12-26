#!/bin/sh
# Replay the reflect-cost-audit fixture and check the pinned projection proof.
# Sibling homoiconic checkout, or $HOMOICONIC. No network. No lake build.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
SRC=${HOMOICONIC:-"$ROOT/../homoiconic"}
PIN=3122521938cc8c953b0915eb0a52740af8a836f3
command -v python3 >/dev/null
command -v git >/dev/null
git -C "$SRC" rev-parse --verify "${PIN}^{commit}" >/dev/null
python3 "$ROOT/docs/spikes/reflect-cost-audit/audit.py" | tee "$ROOT/docs/spikes/reflect-cost-audit/evidence.log"
# The measured run's first component is the ordinary run. The theorem does not
# mention cells, storage, or time. A rewrite of .1 into the whole pair would
# be a different statement; this grep is that boundary.
show=$(git -C "$SRC" show "${PIN}:kernel/Reflect/HoldProof.lean")
printf '%s\n' "$show" | grep -F 'theorem runSpaceLeft_fst' >/dev/null
printf '%s\n' "$show" | grep -F '(runSpaceLeft sp fuel credit s).1 = runSpace sp fuel credit s' >/dev/null
# runPriced_eq_within equates the two runners' states, not the work inside costWithin.
run=$(git -C "$SRC" show "${PIN}:kernel/Reflect/RunUntil.lean")
printf '%s\n' "$run" | grep -F 'theorem runPriced_eq_within' >/dev/null
echo "ok pin ${PIN} states runSpaceLeft_fst on .1 and runPriced_eq_within"
