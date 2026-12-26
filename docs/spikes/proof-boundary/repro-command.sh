#!/bin/sh
# Replay the proof-boundary spike. No download. No repo writes except this run's stdout.
set -eu
ROOT="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
PIN=3237c1496bb7566637d2bacf51c67d8c984d4e56
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/metacoding/antt/$PIN"
ANTT="${ANTT_BIN:-$CACHE/target/release/antt}"
LIB="${ANTT_LIB:-$CACHE/rattle/antt/lib}"
LEAN="${LEAN:-$HOME/.elan/bin/lean}"
if [ ! -x "$ANTT" ]; then
  echo "missing AnTT binary" >&2
  exit 1
fi
if [ ! -d "$LIB/src" ]; then
  echo "missing AnTT library" >&2
  exit 1
fi
SCRATCH="$(mktemp -d "${TMPDIR:-/tmp}/proof-boundary.XXXXXXXX")"
mkdir -p "$SCRATCH/src" "$SCRATCH/mutant/src" "$SCRATCH/lean"
cp -f "$ROOT/src/Lib.antt" "$SCRATCH/src/Lib.antt"
cp -f "$ROOT/antt-project.json" "$SCRATCH/antt-project.json"
cp -f "$ROOT/mutant/src/Lib.antt" "$SCRATCH/mutant/src/Lib.antt"
cp -f "$ROOT/mutant/antt-project.json" "$SCRATCH/mutant/antt-project.json"
cp -f "$ROOT/src/Phase.lean" "$SCRATCH/lean/Phase.lean"
ln -sfn "$LIB" "$SCRATCH/vendor-lib"
ln -sfn "$LIB" "$SCRATCH/mutant/vendor-lib"
export ANTT_CACHE_DIR="$SCRATCH/cache"
cd "$SCRATCH"
echo "lean-version:"
# Compile outside the MetaCoding Lake root. A file under /tmp is rejected
# when the working directory is the repository.
( cd "$SCRATCH/lean" && "$LEAN" +leanprover/lean4:v4.35.0 --version )
LEAN_START="$(date +%s)"
( cd "$SCRATCH/lean" && "$LEAN" +leanprover/lean4:v4.35.0 Phase.lean \
  -c Phase.c -o Phase.olean > lean.out ) || { cat "$SCRATCH/lean/lean.out" >&2; exit 1; }
LEAN_SEC="$(( $(date +%s) - LEAN_START ))"
cat "$SCRATCH/lean/lean.out"
if grep -q sorryAx "$SCRATCH/lean/lean.out"; then
  echo "sorryAx present" >&2
  exit 1
fi
extract() {
  awk -v name="$1" '
    $0 ~ "^LEAN_EXPORT uint8_t " name "\\(uint8_t [^)]*\\)\\{" { p = 1 }
    p { print }
    p && /^}/ { exit }
  ' "$SCRATCH/lean/Phase.c"
}
echo "----- caller (csimp of stepBits) -----"
extract l_caller
echo "----- callerPlain (stepBitsPlain, no csimp) -----"
extract l_callerPlain
extract l_caller | grep -q 'l_stepPhase'
extract l_caller | grep -q 'l_stepBits' && {
  echo "csimp caller still names stepBits" >&2
  exit 1
}
extract l_callerPlain | grep -q 'l_stepBitsPlain'
echo "lean-seconds: $LEAN_SEC"
ANTT_START="$(date +%s)"
"$ANTT" check --no-cache src > "$SCRATCH/check.log" 2>&1 || { cat "$SCRATCH/check.log" >&2; exit 1; }
ANTT_SEC="$(( $(date +%s) - ANTT_START ))"
grep 'src/Lib.antt: [1-9][0-9]* declaration(s) admitted, 0 rejected, 0 with holes' "$SCRATCH/check.log"
cat "$SCRATCH/check.log"
echo "antt-seconds: $ANTT_SEC"
set +e
"$ANTT" check --no-cache mutant > "$SCRATCH/mutant.log" 2>&1
MUT="$?"
set -e
echo "mutant-exit: $MUT"
if [ "$MUT" -ne 1 ]; then
  echo "mutant exit $MUT; expected 1" >&2
  cat "$SCRATCH/mutant.log" >&2
  exit 1
fi
grep -E 'TypeMismatch.*false-comm' "$SCRATCH/mutant.log"
echo "scratch: $SCRATCH"
