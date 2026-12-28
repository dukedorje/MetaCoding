#!/usr/bin/env bash
# Build a private copy against the exact Reflect revision. Never assemble
# a binary from mutable sibling build products. Keep stdout for the protocol.
set -euo pipefail
lab=$(cd "$(dirname "$0")" && pwd)
pin=c171434bf2ed37c0f57e52fdfff35c5d123d3557
baseline=3122521938cc8c953b0915eb0a52740af8a836f3
src=${HOMOICONIC:-"$lab/../../../homoiconic"}
case "${1:-}" in
  ""|-h|--help)
    cat <<'HELP'
Reflect laboratory · from research/reflect
  ./lab.sh discover
  ./lab.sh entropy 0 < histories.json
  ./lab.sh entropy-test
  ./lab.sh overlap < observations.json
  ./lab.sh overlap-test
  ./lab.sh diagnose
  ./lab.sh inspect 0
  ./lab.sh inspect 1
  ./lab.sh inspect-successor
  ./lab.sh alternative-batch < cases.json
  ./lab.sh inspection-time
  ./lab.sh payload 4096
  ./lab.sh generate
  ./lab.sh generated +7 -5 -9 +1
  ./lab.sh generated-batch < cases.json
  ./lab.sh verify-winner
  ./lab.sh generated-code | ./lab.sh run-winner +7 -5 -9 +1
  ./lab.sh boundary 1 -1 -1
  ./lab.sh transfer
  ./lab.sh controls
  ./lab.sh successor
  ./lab.sh successor | ./lab.sh reuse +7 -5 -9 +1
  ./lab.sh improve +7 -5 -9 +1
  ./lab.sh stress +7 -5 -9 +1
  ./lab.sh optimize +7 -5 -9 +1
  ./lab.sh run 12 +7 -5 -9 +1
  ./lab.sh compare +7 -5 -9 +1 -- -7 +1
  ./lab.sh certify +7 -5 -9 +1 < candidate.json
  ./lab.sh ask < packet.json
  ./lab.sh challenge 24 < packet.json
  ./lab.sh revise 24 < revision.json
  ./lab.sh retention
  ./lab.sh shortage 3 +0 -4 +4
  ./lab.sh review -4 +4 +0 -- +0 -4 +4
  ./lab.sh routine
  ./lab.sh calculator '10/2+9'
  ./lab.sh benchmark
  ./lab.sh integrate
  ./lab.sh trace -5 +1 -6 +2 -7 +3 +3 < trace.json
  ./lab.sh synthesis
  ./lab.sh synthesize 2 3 -4 +4 -5
  ./lab.sh caller '0*1:'
  ./lab.sh wave
  ./lab.sh self-test
  ./lab.sh trial < trial.json
  ./lab.sh proofs
  ./lab.sh test
Use --rebuild before a command to bypass the local binary cache.
HELP
    exit 0 ;;
esac
rebuild=0
if [[ "$1" == --rebuild ]]; then rebuild=1; shift; fi
if [[ -x "$HOME/.elan/bin/lake" ]]; then export PATH="$HOME/.elan/bin:$PATH"; fi
if ! git -C "$src" cat-file -e "$pin:kernel/lakefile.toml" 2>/dev/null; then
  echo "Set HOMOICONIC to a local clone with kernel at $pin" >&2; exit 2
fi
if ! git -C "$src" cat-file -e "$baseline:examples/calc.hom" 2>/dev/null; then
  echo "The lab also needs the original calculator at $baseline in $src" >&2; exit 2
fi
if ! elan toolchain list | grep -Eq '^leanprover/lean4:v4\.35\.0( |$)'; then
  echo "Install the pinned toolchain with elan toolchain install leanprover/lean4:v4.35.0" >&2
  exit 2
fi
key=$(cd "$lab"; { uname -sm; git hash-object --no-filters lab.sh *.lean *.hom; } | git hash-object --stdin)
base="${XDG_CACHE_HOME:-$HOME/.cache}/metacoding/reflect"
mkdir -p "$base"
base=$(cd "$base" && pwd)
dest="$base/$key"
if [[ "$rebuild" == 1 || ! -x "$dest/lab" || ! -s "$dest/proofs" ]]; then
  scratch=$(mktemp -d)
  trap 'rm -rf "$scratch"' EXIT
  git -C "$src" archive "$pin" kernel examples/calc.hom examples/condense-fused.hom | tar -xf - -C "$scratch"
  cp -f "$lab"/*.lean "$lab"/*.hom "$scratch/kernel/"
  cp -f "$scratch/examples/condense-fused.hom" "$scratch/kernel/"
  # Preserve the original comparison and its cost evidence after the example changed.
  git -C "$src" show "$baseline:examples/calc.hom" > "$scratch/kernel/routine-source.hom"
  (
    cd "$scratch/kernel"
    cat >> lakefile.toml <<'TOML'

[[lean_lib]]
name = "InquiryLab"
roots = ["Questions", "Experiment", "Discovery", "Runner", "Revision", "Retention", "Review", "Shortage", "Routine", "Caller", "Lineage", "Synthesis", "Diagnostic", "Inspector", "Generate", "Boundary", "Winner", "Information", "EntropyExamples", "EntropyReport", "Overlap"]

[[lean_exe]]
name = "reflectLab"
root = "Main"
TOML
    echo "Building Reflect from $pin with $(lean --version)" >&2
    lake build reflectLab >build.log 2>&1 || { tail -45 build.log >&2; exit 1; }
    lake env lean -DwarningAsError=true Proofs.lean > proofs || { cat proofs >&2; exit 1; }
    if grep -qE 'sorryAx|uses .sorry.' proofs build.log; then
      echo "An incomplete proof entered the build" >&2; exit 1
    fi
    mkdir -p "$dest"
    cp -f proofs "$dest/proofs.$$"
    cp -f .lake/build/bin/reflectLab "$dest/lab.$$"
    mv -f "$dest/proofs.$$" "$dest/proofs"
    mv -f "$dest/lab.$$" "$dest/lab"
  )
fi
case "${1:-}" in
  proofs) cat "$dest/proofs" ;;
  test) python3 -I "$lab/check.py" "$dest/lab" ;;
  integrate) python3 -I "$lab/integrate.py" "$dest/lab" ;;
  wave) python3 -I "$lab/wave.py" "$dest/lab" ;;
  self-test) python3 -I "$lab/self_test.py" "$dest/lab" ;;
  transfer) python3 -I "$lab/transfer.py" "$dest/lab" ;;
  entropy-test) python3 -I "$lab/entropy_test.py" "$dest/lab" ;;
  overlap-test) python3 -I "$lab/overlap_test.py" "$dest/lab" ;;
  *) "$dest/lab" "$@" ;;
esac
