#!/usr/bin/env bash
# Run in private scratch. Each negative control must fail for its intended reason.
set -euo pipefail
cd "$(dirname "$0")"
temp=$(mktemp -d)
bash repro-command.sh > "$temp/default"
FORCE_COLOR=1 bash repro-command.sh --guide poor-guide.txt > "$temp/poor"
good=$(sed -n '1s/^Scratch and certificates: //p' "$temp/default")
bad=$(sed -n '1s/^Scratch and certificates: //p' "$temp/poor")
test -d "$good" && test -d "$bad" && test "$good" != "$bad"
for name in max add sub Characterization Order Traces; do
  cmp "$good/$name.lean" "$bad/$name.lean"
done
# Check the emitted statements, not just a successful compiler exit.
grep -Fq 'join x x) = x' "$good/max.lean"
if grep -Fq 'join x x) = x' "$good/add.lean"; then exit 1; fi
for op in max add; do
  grep -Fq 'xs.foldl observe s = (join s (batch xs))' "$good/$op.lean"
  grep -Fq 'stream xs = batch xs' "$good/$op.lean"
  grep -Fq "'target' depends on axioms" "$good/$op.log"
done
grep -Fq 'stream [0, 1] ≠ batch [0, 1]' "$good/sub.lean"
grep -Fq '(op y x) = (op x y)) ∧ (∀ x y z, (op (op x y) z) = (op x (op y z)))' "$good/Characterization.lean"
grep -Fq '(step (step s x) y) = (step (step s y) x)' "$good/Order.lean"
grep -Fq "'subtractInAnyOrder' depends on axioms" "$good/Order.log"
grep -Fq "'characterization' depends on axioms" "$good/Characterization.log"
grep -Fq "'refuted' does not depend on any axioms" "$good/sub.log"
grep -Fq '81 tables, 9 agree, 4 fitting law sets' "$temp/default"
grep -Fq '729 transition tables, 141 reverse, 1/105 matching equations' "$temp/default"
grep -Fq '578 possible guards' "$temp/default"
test "$(grep -c 'rejected hint' "$temp/poor")" = 3
test "$(grep -c 'Trace.*depends on axioms' "$good/Traces.log")" = 3
grep -Fq 'safe (fun s e => s.1 ≠ e.1 ∨ s.2 = e.2)' "$good/Traces.lean"
grep -Fq 'safe (fun s e => s.1 ≠ e.1)' "$good/Traces.lean"
grep -Fq 'safe (fun _ _ => True)' "$good/Traces.lean"

reject() {
  local reason=$1
  shift
  if "$@" > "$temp/error" 2>&1; then
    echo "unexpected success, expected $reason" >&2
    exit 1
  fi
  grep -Fq "$reason" "$temp/error" || { cat "$temp/error" >&2; exit 1; }
}
check() {
  "${LEAN:-$HOME/.elan/bin/lean}" +leanprover/lean4:v4.35.0 "$@"
}

# Corrupt a real observation, and offer text outside the closed hint vocabulary.
# Work only in the runner's isolated copy, not on the checked-in inputs.
cd "$good"
cp -f observations "$temp/original"
tail -n +2 "$temp/original" > observations
reject 'live transition table differs' check --run Explore.lean max
cp -f "$temp/original" observations
printf '%s\n' oldRank=rank always 'by sorry' never > guide.txt
reject 'unknown guard for payload' check --run Explore.lean max

# A plausible but too-strong guard excludes replaying the same payload.
sed 's/s.1 ≠ e.1 ∨ s.2 = e.2/s.1 ≠ e.1/' Traces.lean > TooStrong.lean
reject 'error: `grind` failed' check TooStrong.lean
grep -Eq "payloadTrace.*sorryAx" "$temp/error"
# An extra hypothesis that happens to hold for maximum is not necessary.
sed 's/↔$/↔ (∀ x, op x x = x) ∧/' Characterization.lean > Overfit.lean
reject 'error: `grind` failed' check Overfit.lean
grep -Fq '¬op x x = x' "$temp/error"
echo 'PASS: discovered laws, two guidance runs, exact statements and four negative controls'
