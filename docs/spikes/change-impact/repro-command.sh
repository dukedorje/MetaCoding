#!/bin/sh
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -f "$work/log" "$work/result"; rmdir "$work"' EXIT
python3 evidence.code >"$work/log" 2>"$work/result" || { cat "$work/result" >&2; exit 1; }
cmp "$work/log" evidence.log
cmp "$work/result" evidence.result
cat "$work/result"
