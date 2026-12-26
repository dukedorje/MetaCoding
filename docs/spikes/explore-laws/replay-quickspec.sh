#!/bin/sh
# Use an installed GHC + Cabal or point QS_PREFIX at an isolated local toolchain.
set -eu
if [ -n "${QS_PREFIX:-}" ]; then
  export PATH="$QS_PREFIX/local/bin:$QS_PREFIX:$PATH"
  export CABAL_DIR="$QS_PREFIX/cabaldir"
fi
cd "$(dirname "$0")"
exec cabal run -j6 -O0 ./Winner.hs --builddir "${QS_BUILDDIR:-$(mktemp -d)}"
