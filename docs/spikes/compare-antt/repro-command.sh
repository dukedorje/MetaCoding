#!/bin/sh
# Reproduce the compare-antt spike, including the operation-law transport.
# Does not install toolchains, and does not leave a vendor symlink in the repo.
# Requires: git, cargo/rustup, a C compiler (mimalloc). Network only for the
# first clone and the first cargo fetch.
set -eu
ROOT="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
PIN="${ANTT_PIN:-3237c1496bb7566637d2bacf51c67d8c984d4e56}"
SRC="${ANTT_SRC:-/tmp/rattle-antt}"
# Explicit sandbox. Do not fall through to Cargo's default target directory.
TARGET="${ANTT_TARGET:-/tmp/antt-target}"
case "$TARGET" in
  /tmp/*) ;;
  *) echo "ANTT_TARGET must be an explicit /tmp sandbox, got $TARGET" >&2; exit 2 ;;
esac
if [ ! -d "$SRC/antt/lib/src" ]; then
  git clone --filter=blob:none --sparse --depth 1 https://github.com/anthropics/rattle.git "$SRC"
  git -C "$SRC" sparse-checkout set antt
fi
GOT="$(git -C "$SRC" rev-parse HEAD)"
if [ "$GOT" != "$PIN" ]; then
  echo "checkout is $GOT, spike is pinned to $PIN" >&2
  exit 1
fi
if [ ! -x "$TARGET/release/antt" ]; then
  # Upstream rust-toolchain is picked up only when cargo runs inside antt/.
  ( cd "$SRC/antt" && CARGO_TARGET_DIR="$TARGET" cargo build --locked --release -p antt )
fi
SCRATCH="${ANTT_SCRATCH:-/tmp/compare-antt-scratch}"
rm -rf "$SCRATCH"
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
"$TARGET/release/antt" check --no-cache src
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
