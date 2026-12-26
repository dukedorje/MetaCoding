#!/bin/sh
# Replay the intention-dialogue rehearsal. Needs bun. No network. No other repos.
set -eu
HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
cd "$HERE"
bun ./evidence.code
