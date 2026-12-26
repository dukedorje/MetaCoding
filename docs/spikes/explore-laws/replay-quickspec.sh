#!/bin/sh
# Replay Winner.hs against an existing local GHC prefix. Does not install GHC.
# Does not write files in this directory.
# Example:
#   QS_PREFIX=/path/to/prefix sh replay-quickspec.sh
set -eu
: "${QS_PREFIX:?set QS_PREFIX to a prefix with local/bin/ghc and cabaldir}"
export PATH="$QS_PREFIX/local/bin:$QS_PREFIX:$PATH"
export CABAL_DIR="$QS_PREFIX/cabaldir"
cd "$(dirname "$0")"
exec cabal run -j6 -O0 ./Winner.hs --builddir "${QS_BUILDDIR:-$QS_PREFIX/dist-qs}"
