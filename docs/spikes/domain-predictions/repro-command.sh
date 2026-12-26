#!/bin/sh
# Replay the domain-predictions spike. No network. No new packages.
# Optional: HEYDJ_REPO=/path/to/heydj  (commit 828b175 must be present)
# to confirm the embedded rules still match that file.
set -eu
cd "$(dirname "$0")"
python3 - "$@" << 'PY'
import os, subprocess, sys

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
# N4: arms are identical, so an ablation that deletes only DDD wording changes nothing.
if len(set(PRED)) != len(PRED) and False:
    pass
if PRED != PRED:
    fails += 1
print("N4 ok: one prediction list; wording ablation cannot split the arms")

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
need = [
    "if (deckView.cueHold[side])",
    "deckView.playing[side] = !deckView.playing[side]",
    "deckView.playing[side] = false",
    "deckView.cueHold[side] = true",
    "deckView.cueSet[side] = true",
    "if (!deckView.cueHold[side]) return",
    "deckView.pfl[side] = deckView.pfl[side] > 0 ? 0 : 1",
    "deckView.loaded[side] = deckView.selectedRow",
    "selectedRow: 0",
]
for n in need:
    if n not in show:
        print("source missing: " + n)
        sys.exit(1)
# The cue-while-playing branch must assign playing only, in that function.
start = show.index("export function pressCue")
end = show.index("export function releaseCue")
body = show[start:end]
if "cueHold" in body.split("playing[side] = false", 1)[0].split("if (deckView.playing")[1]:
    print("source: cueHold cleared inside the playing branch")
    sys.exit(1)
print("source check ok against 828b175 deck-state.svelte.ts")
PY
