#!/bin/sh
# Reproduce the compare-antt spike, including the operation-law transport.
# Does not install toolchains, and does not leave a vendor symlink in the repo.
# Requires: git, cargo/rustup, a C compiler (mimalloc). Network only for the
# first clone and the first cargo fetch.
set -eu
ROOT="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
PIN=3237c1496bb7566637d2bacf51c67d8c984d4e56
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/metacoding/antt/$PIN"
SRC="${ANTT_SRC:-$CACHE/rattle}"
TARGET="${ANTT_TARGET:-$CACHE/target}"
if [ ! -d "$SRC/antt/lib/src" ]; then
  mkdir -p "$(dirname "$SRC")"
  git clone --filter=blob:none --sparse --no-checkout https://github.com/anthropics/rattle.git "$SRC"
  git -C "$SRC" sparse-checkout set antt
  git -C "$SRC" checkout --detach "$PIN"
fi
SRC="$(cd "$SRC" && pwd)"
if [ "$(git -C "$SRC" rev-parse HEAD)" != "$PIN" ] || ! git -C "$SRC" diff --quiet HEAD -- antt; then
  echo "Expected a clean AnTT checkout at $PIN" >&2
  exit 1
fi
mkdir -p "$TARGET"
TARGET="$(cd "$TARGET" && pwd)"
if [ ! -x "$TARGET/release/antt" ]; then
  # Upstream rust-toolchain is picked up only when cargo runs inside antt/.
  ( cd "$SRC/antt" && CARGO_TARGET_DIR="$TARGET" cargo build --locked --release -p antt )
fi
SCRATCH="$(mktemp -d)"
mkdir -p "$SCRATCH/src" "$SCRATCH/mutant/src"
cp -f "$ROOT/src/Lib.antt" "$SCRATCH/src/Lib.antt"
cp -f "$ROOT/antt-project.json" "$SCRATCH/antt-project.json"
cp -f "$ROOT/mutant/src/Lib.antt" "$SCRATCH/mutant/src/Lib.antt"
cp -f "$ROOT/mutant/antt-project.json" "$SCRATCH/mutant/antt-project.json"
# Symlink sits beside each source root, never inside it.
ln -sfn "$SRC/antt/lib" "$SCRATCH/vendor-lib"
ln -sfn "$SRC/antt/lib" "$SCRATCH/mutant/vendor-lib"
# Private cache for this scratch. The check itself passes --no-cache.
export ANTT_CACHE_DIR="$SCRATCH/cache"
cd "$SCRATCH"
"$TARGET/release/antt" check --no-cache src >check.log 2>&1 || { cat check.log >&2; exit 1; }
grep 'src/Lib.antt: [1-9][0-9]* declaration(s) admitted, 0 rejected, 0 with holes' check.log
echo "checker: $TARGET/release/antt"
echo "pin: $PIN"
echo "scratch: $SCRATCH"
set +e
"$TARGET/release/antt" check --no-cache mutant >"$SCRATCH/mutant.log" 2>&1
MUT="$?"
set -e
echo "mutant-exit: $MUT"
if [ "$MUT" -ne 1 ]; then
  echo "mutant exit $MUT; expected 1 (rejected:user)" >&2
  exit 1
fi
grep 'TypeMismatch.*false-hom' "$SCRATCH/mutant.log"
