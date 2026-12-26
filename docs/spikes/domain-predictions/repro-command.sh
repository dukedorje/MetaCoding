#!/bin/sh
# Replay the domain-predictions spike. No network. No new packages.
# Optional: HEYDJ_REPO=/path/to/heydj  (commit 828b175 must be present)
# to confirm the embedded rules still match that file.
set -eu
cd "$(dirname "$0")"
python3 - "$@" << 'PY'
import os, subprocess, sys, json, re, tempfile
from pathlib import Path

# Bits: playing, cueSet, cueHold, pfl, loaded. 1 = set.
# Transcribed from HeyDJ 828b175 src/lib/deck/deck-state.svelte.ts
# togglePlay, pressCue, releaseCue, togglePfl, loadSelectedRow.
# selectedRow starts at 0, so one load sets loaded (index 0, not null).

def code(st, a):
    p, c, h, f, l = st
    if a == "P":
        if h: h = 0
        else: p = 1 - p
    elif a == "C":
        if p: p = 0          # does not clear cueHold
        elif c: p, h = 1, 1
        else: c = 1
    elif a == "U":
        if h: h, p = 0, 0
    elif a == "H":
        f = 1 - f
    elif a == "D":
        l = 1
    else:
        raise SystemExit("bad action " + a)
    return [p, c, h, f, l]

def readers(st, a):
    """Shared reader rule. Extra effect: C while playing also clears cueHold."""
    p, c, h, f, l = st
    if a == "P":
        if h: h = 0
        else: p = 1 - p
    elif a == "C":
        if p: p, h = 0, 0
        elif c: p, h = 1, 1
        else: c = 1
    elif a == "U":
        if h: h, p = 0, 0
    elif a == "H":
        f = 1 - f
    elif a == "D":
        l = 1
    return [p, c, h, f, l]

def run(seq, step):
    sides = {"L": [0, 0, 0, 0, 0], "R": [0, 0, 0, 0, 0]}
    raw = seq.replace(" ", "")
    if len(raw) % 2:
        raise SystemExit("odd token " + seq)
    for i in range(0, len(raw), 2):
        sides[raw[i + 1]] = step(sides[raw[i + 1]], raw[i])
    fmt = lambda s: "".join(str(b) for b in s)
    return fmt(sides["L"]) + "/" + fmt(sides["R"])

TRAIN = {
    "P": "10000", "PP": "00000", "C": "01000", "CC": "11100",
    "CCU": "01000", "PC": "00000", "CCP": "11000", "H": "00010",
    "HH": "00000", "D": "00001", "PD": "10001",
}
# Held-out strings returned by both arms (whitespace-normalized trial).
PRED = [
    "11010/00000", "00011/00000", "00000/00000", "00001/01010",
    "01001/00000", "10010/10011", "01000/00000", "00000/10011",
    "01000/00000", "11000/00000",
]
SEQ = [
    "CL UL CL HL PL UL", "HL DL PR CR", "PL CL UL", "CR UR CR DL HR UR",
    "CL UL CL DL UL", "HR PR DR HL PL", "CL UL CL PL UL CL",
    "PL PR CL HR UL DR", "CL CL CL", "CL CL CL PL",
]

fails = 0
for name, expect in TRAIN.items():
    got = run("".join(ch + "L" for ch in name), code).split("/")[0]
    ok = got == expect
    print(f"train {name} {got} {'ok' if ok else 'FAIL expected '+expect}")
    fails += not ok

print("case ground reader match")
normal_ok = stress_ok = 0
for i, (seq, pred) in enumerate(zip(SEQ, PRED), 1):
    ground = run(seq, code)
    same = ground == pred
    kind = "normal" if i <= 8 else "stress"
    print(f"{i} {kind} {ground} {pred} {'ok' if same else 'MISS'}")
    if i <= 8:
        normal_ok += same
    else:
        stress_ok += same
    # Reader rule must reproduce the recorded strings (control on the record).
    replay = run(seq, readers)
    if replay != pred:
        print(f"  reader-rule drift {replay}")
        fails += 1

# Negative controls aimed at specific claims.
# N1: "both arms match the program on stress case 9" must be false.
if PRED[8] == run(SEQ[8], code):
    print("N1 FAIL: stress 9 unexpectedly matched")
    fails += 1
else:
    print("N1 ok: stress 9 reader string is not the program")
# N2: dropping the extra clear-cueHold makes 9 and 10 match the program.
if run(SEQ[8], code) != "01100/00000" or run(SEQ[9], code) != "01000/00000":
    print("N2 FAIL: program outcomes moved")
    fails += 1
else:
    print("N2 ok: program stress outcomes 01100/00000 and 01000/00000")
# N3: the reader extra effect is exactly what the recorded stress answers are.
if run(SEQ[8], readers) != PRED[8] or run(SEQ[9], readers) != PRED[9]:
    print("N3 FAIL: recorded stress answers are not the extra clear-cueHold rule")
    fails += 1
else:
    print("N3 ok: recorded stress answers equal C-while-playing clears cueHold")
raw = Path("responses.txt").read_text()
arms = [re.findall(r"(?m)^(\d+) ([01?]{5}/[01?]{5})$", text)
        for text in raw.split("\nA\n")[1].split("\nB\n")]
numbered = [(str(i), pred) for i, pred in enumerate(PRED,1)]
if arms != [numbered, numbered] or len(PRED) != len(SEQ) or len(SEQ) != 10:
    raise SystemExit("recorded arms differ from reported predictions")
print("matched both frozen records against the scored strings")

print(f"summary normal {normal_ok}/8 stress {stress_ok}/2 fails {fails}")
if normal_ok != 8 or stress_ok != 0 or fails:
    sys.exit(1)

repo = os.environ.get("HEYDJ_REPO", "")
if not repo:
    print("source check skipped (HEYDJ_REPO unset)")
    sys.exit(0)
show = subprocess.run(
    ["git", "-C", repo, "show", "828b175:src/lib/deck/deck-state.svelte.ts"],
    check=True, capture_output=True, text=True,
).stdout
# Run committed methods with plain state. None needs browser row contents.
src = show.replace("import { browserRows } from '../browser/rows';",
                   "const browserRows = [{}]; const $state = x => x;")
extra = """
const v = deckView;
const bits = side => [v.playing[side],v.cueSet[side],v.cueHold[side],
  v.pfl[side],v.loaded[side] !== null].map(Number).join("");
const result = [];
for (const seq of JSON.parse(process.argv[2])) {
  for (const side of ["left", "right"]) {
    v.playing[side]=v.cueSet[side]=v.cueHold[side]=false;
    v.pfl[side]=0; v.loaded[side]=null;
  }
  for (const [k, side] of seq.split(" ")) {
    ({P:togglePlay,C:pressCue,U:releaseCue,H:togglePfl,D:loadSelectedRow})[k](
      side === "L" ? "left" : "right");
  }
  result.push(bits("left") + "/" + bits("right"));
}
console.log(JSON.stringify(result));
"""
cases = [" ".join(c + "L" for c in history) for history in TRAIN] + SEQ
with tempfile.TemporaryDirectory() as d:
    script = Path(d) / "probe.ts"
    script.write_text(src + extra)
    actual = json.loads(subprocess.check_output(["bun", str(script), json.dumps(cases)]))
if actual != [run(case, code) for case in cases]:
    raise SystemExit("ground truth transcription differs from pinned HeyDJ")
print("21 cases matched HeyDJ 828b175 under Bun with plain state")
PY
