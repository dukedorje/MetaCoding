#!/bin/sh
# Reproduce the compare-antt spike. Does not install toolchains globally.
# Requires: git, cargo/rustup, a C compiler (mimalloc). Network only for the
# first clone and the first cargo fetch.
set -eu
ROOT="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
PIN="${ANTT_PIN:-3237c1496bb7566637d2bacf51c67d8c984d4e56}"
SRC="${ANTT_SRC:-/tmp/rattle-antt}"
TARGET="${ANTT_TARGET:-/tmp/antt-target}"
if [ ! -d "$SRC/antt/lib/src" ]; then
  git clone --filter=blob:none --sparse --depth 1 https://github.com/anthropics/rattle.git "$SRC"
  git -C "$SRC" sparse-checkout set antt
fi
GOT="$(git -C "$SRC" rev-parse HEAD)"
if [ "$GOT" != "$PIN" ]; then
  echo "checkout is $GOT, spike is pinned to $PIN" >&2
  exit 1
fi
ln -sfn "$SRC/antt/lib" "$ROOT/vendor-lib"
if [ ! -x "$TARGET/release/antt" ]; then
  CARGO_TARGET_DIR="$TARGET" cargo build --release -p antt --manifest-path "$SRC/antt/Cargo.toml"
fi
cd "$ROOT"
"$TARGET/release/antt" check --no-cache src
echo "checker: $TARGET/release/antt"
echo "pin: $PIN"
echo "workdir: $ROOT"
