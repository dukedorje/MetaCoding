#!/usr/bin/env bash
# Reuse the pinned AnTT distribution of the earlier transport study.
set -euo pipefail
root=$(cd "$(dirname "$0")" && pwd)
pin=3237c1496bb7566637d2bacf51c67d8c984d4e56
base="${XDG_CACHE_HOME:-$HOME/.cache}/metacoding/antt/$pin"
src=${ANTT_SRC:-"$base/rattle"}
target=${ANTT_TARGET:-"$base/target"}
if [[ ! -x "$target/release/antt" || ! -d "$src/antt/lib/src" ]]; then
  sh "$root/../../../docs/spikes/compare-antt/repro-command.sh"
fi
src=$(cd "$src" && pwd)
target=$(cd "$target" && pwd)
[[ $(git -C "$src" rev-parse HEAD) == "$pin" ]] &&
  git -C "$src" diff --quiet HEAD -- antt || { echo "Expected clean pinned Rattle checkout" >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/src"
cp -f "$root/antt-project.json" "$work/"
cp -f "$root"/src/*.antt "$work/src/"
ln -s "$src/antt/lib" "$work/vendor-lib"
cd "$work"
export ANTT_CACHE_DIR="$work/cache"
"$target/release/antt" check --no-cache src >good.log 2>&1 || { cat good.log >&2; exit 1; }
for file in "$root"/src/*.antt; do
  grep -E "src/$(basename "$file"): [1-9][0-9]* declaration\(s\) admitted, 0 rejected, 0 with holes" good.log
done

# Append a false claim (standard input) to a module. The checker must reject
# that declaration, and nothing else, with a type mismatch.
reject() {
  local module=$1 name=$2 rc=0
  cat >>"src/$module"
  "$target/release/antt" check --no-cache src >bad.log 2>&1 || rc=$?
  [[ $rc == 1 ]] && grep "TypeMismatch.*$name" bad.log &&
    grep -qE "src/$module: [1-9][0-9]* declaration\(s\) admitted, 1 rejected, 0 with holes" bad.log ||
    { cat bad.log >&2; exit 1; }
  cp -f "$root/src/$module" "src/$module"
}

# Wrong comparator agreement at the exact pair where the encoding collapses.
reject Lib.antt false-agreement <<'EOF'

pub false-agreement : factors sample question (ℕ, (lose, ℕ_discrete)) ≡ (one, one)
unfolding discrete ℕ_discrete std.Option.Dec-some
false-agreement = refl
EOF

# Two histories with one summary and shortages at different steps. A timing
# question must not pass as one that respects, or lifts from, the summary.
reject History.antt false-timing <<'EOF'

pub false-timing : first 3 early ≡ first 3 late
unfolding dec_le
false-timing = refl
EOF
reject History.antt false-respect <<'EOF'

pub false-respect : Respects summarize (first 3)
unfolding dec_le
false-respect a b p = refl
EOF
# The quotient cannot be read as keeping the bit that `timing_loss` loses.
reject History.antt false-budget <<'EOF'

pub false-budget : factors four (timing 0) meaning ≡ (256, 256)
unfolding Q-discrete stock ℕ_discrete dec_le discrete std.Option.Dec-some std.Quot.Lemmas.discrete
false-budget = refl
EOF
