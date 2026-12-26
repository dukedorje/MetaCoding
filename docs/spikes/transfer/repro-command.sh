#!/usr/bin/env bash
# Replay pinned Conduit latest_edit against pickLatest. Workdir: repo root.
# Sibling checkout: ../Conduit (override with CONDUIT_DIR). No network.
set -eu
set -o pipefail
cd "$(dirname "$0")/../../.."
REV=f52d451518c40e446316c0b5f083face02501ae5
CONDUIT="${CONDUIT_DIR:-../Conduit}"
OUT="${1:-/dev/null}"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

git -C "$CONDUIT" cat-file -e "$REV^{commit}"
git -C "$CONDUIT" grep -n "latest_edit" "$REV" -- '*.rs' > "$WORK/grep.txt"
git -C "$CONDUIT" show "$REV:conduit/src/room_content.rs" | sed -n '224,230p' > "$WORK/fn.rs"
# The extracted body must be the max_by on timestamp then event id.
grep -q 'origin_server_ts' "$WORK/fn.rs"
grep -q 'event_id.cmp' "$WORK/fn.rs"

python3 - <<'PY' > "$WORK/traces.txt"
cases = [
    ("empty", []),
    ("solo", [(5, "$a", "pa")]),
    ("tie-forward", [(5, "$a", "pa"), (5, "$b", "pb")]),
    ("tie-reverse", [(5, "$b", "pb"), (5, "$a", "pa")]),
    ("unequal-forward", [(6, "$a", "pa"), (5, "$b", "pb")]),
    ("unequal-reverse", [(5, "$b", "pb"), (6, "$a", "pa")]),
    # Selector input with no sender check. Later id must win here.
    ("unfiltered-later", [(5, "$a", "pa"), (9, "$z", "pz")]),
    ("unsafe-ts", [(2**53, "$z", "p0"), (2**53 + 1, "$a", "p1")]),
    # Supplementary plane vs U+FFFF. UTF-8 order and UTF-16 order disagree.
    ("unicode-tie", [(5, "$\uffff", "lo"), (5, "$\U0001f600", "hi")]),
]
for name, items in cases:
    print(f"CASE {name}")
    for ts, eid, payload in items:
        print(f"ITEM {ts}\t{eid}\t{payload}")
    print("END")
PY

{
  echo "pin $REV"
  echo "symbol hits:"
  cat "$WORK/grep.txt"
  echo "fn sha256 $(shasum -a 256 "$WORK/fn.rs" | awk '{print $1}')"
  cat > "$WORK/harness.rs" <<EOF
struct Event {
    event_id: String,
    origin_server_ts: u64,
}
$(cat "$WORK/fn.rs")
fn main() {
    let text = std::fs::read_to_string(std::env::args().nth(1).unwrap()).unwrap();
    let mut name = String::new();
    let mut items: Vec<(Event, String)> = Vec::new();
    for line in text.lines() {
        if let Some(rest) = line.strip_prefix("CASE ") {
            name = rest.to_string();
            items.clear();
        } else if line == "END" {
            let refs: Vec<&Event> = items.iter().map(|(e, _)| e).collect();
            match latest_edit(refs) {
                None => println!("{name}\\tNONE\\t-"),
                Some(win) => {
                    let payload = items.iter().find(|(e, _)| e.event_id == win.event_id).unwrap().1.clone();
                    println!("{name}\\t{}\\t{payload}", win.event_id);
                }
            }
        } else if let Some(rest) = line.strip_prefix("ITEM ") {
            let mut parts = rest.split('\t');
            let ts: u64 = parts.next().unwrap().parse().unwrap();
            let id = parts.next().unwrap().to_string();
            let payload = parts.next().unwrap().to_string();
            items.push((Event { event_id: id, origin_server_ts: ts }, payload));
        }
    }
}
EOF
  rustc --edition 2021 -A private_bounds -A private_interfaces -o "$WORK/latest" "$WORK/harness.rs"
  "$WORK/latest" "$WORK/traces.txt" > "$WORK/rust.tsv"
  echo "=== rust ==="
  cat "$WORK/rust.tsv"
  bun docs/spikes/transfer/probe.ts "$WORK/traces.txt" > "$WORK/ts.tsv"
  echo "=== ts ==="
  cat "$WORK/ts.tsv"
  python3 - "$WORK/rust.tsv" "$WORK/ts.tsv" <<'PY'
import sys
rust = {}
for line in open(sys.argv[1]):
    name, eid, payload = line.rstrip("\n").split("\t")
    rust[name] = (eid, payload)
ts = {}
for line in open(sys.argv[2]):
    p = line.rstrip("\n").split("\t")
    ts[p[0]] = {"lawful": p[2], "payload": p[3], "rank": p[5], "idfirst": p[7], "last": p[9]}
contract = {
    "empty": "NONE",
    "solo": "$a",
    "tie-forward": "$b",
    "tie-reverse": "$b",
    "unequal-forward": "$a",
    "unequal-reverse": "$a",
    "unfiltered-later": "$z",
}
fails = []
def check(cond, msg):
    print(("ok" if cond else "FAIL") + " " + msg)
    if not cond:
        fails.append(msg)
for name, eid in contract.items():
    check(rust[name][0] == eid, f"rust {name} {rust[name][0]} == {eid}")
    check(ts[name]["lawful"] == eid, f"lawful {name} {ts[name]['lawful']} == {eid}")
    if eid != "NONE":
        check(rust[name][1] == {"$a": "pa", "$b": "pb", "$z": "pz"}[eid], f"rust payload {name}")
        check(ts[name]["payload"] == rust[name][1], f"lawful payload {name}")
# Forward tie: rank and first-arrival lose. Reverse tie: they match by accident.
check(ts["tie-forward"]["rank"] == "$a", "rank-only keeps first on forward tie")
check(ts["tie-reverse"]["rank"] == "$b", "rank-only accidentally matches reverse tie")
check(ts["tie-forward"]["last"] == "$b", "last-on-timestamp matches forward tie")
check(ts["tie-reverse"]["last"] == "$a", "last-on-timestamp keeps arrival on reverse tie")
check(ts["unequal-forward"]["idfirst"] == "$b", "id-first loses the later timestamp")
check(ts["unequal-reverse"]["idfirst"] == "$b", "id-first loses reversed unequal")
check(ts["tie-forward"]["idfirst"] == "$b", "id-first matches a pure id tie")
check(rust["unicode-tie"][0] != ts["unicode-tie"]["lawful"], "unicode tie splits rust and lawful pickLatest")
print("unicode rust", rust["unicode-tie"][0], "lawful", ts["unicode-tie"]["lawful"])
check(rust["unsafe-ts"] == ("$a","p1") and ts["unsafe-ts"]["lawful"] == "$z",
      "JavaScript number conversion changes the u64 winner")
print("FAILS", len(fails))
sys.exit(1 if fails else 0)
PY
} 2>&1 | tee "$OUT"
