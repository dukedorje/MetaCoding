"""Independent controls for the Reflect dependency, synthesis and caller studies."""
from itertools import accumulate, product
import json
from pathlib import Path
import random
import runpy
import subprocess
import sys

HERE = Path(__file__).resolve().parent
CASE = json.loads((HERE / "trace.json").read_text())
TARGET = json.loads((HERE / "reveal.json").read_text())["C"]


def run(*args, data=None, reject=False):
    p = subprocess.run([sys.argv[1], *args], input=json.dumps(data), text=True,
                       capture_output=True, timeout=60)
    if reject:
        assert p.returncode == 1 and p.stderr and not p.stdout, (args, p)
        return
    assert not p.returncode, (args, p.stderr)
    return json.loads(p.stdout)


def real(x):
    for op in TARGET:
        x = max(0, x + int(op))
    return x


def first(ops, x):
    return next((i for i, y in enumerate(accumulate(ops), 1) if y + x < 0), 0)


def predict(m, x):
    return max(x - m[0], 0) + m[1]


def outputs(m):
    # Independent of the graph evaluator. In particular reconstruct every
    # padding event, rather than using its predicted effect on position.
    a, b, c = [predict(m, x) for x in (24, 20, 15)]
    delay = max(0, c-6)
    padded = [-4, 4] + [0]*delay
    late = first(padded + [-5], 4)
    return [a, b, a-b, first([-10, 10, -19], a), first([-10, 10, -16], a),
            c, 6, delay, 4, first(padded, 4), 3, late, first([-5], late)]


def graph(nodes):
    values = []
    for op, *args in nodes:
        a = args[0]
        if op == "read":
            v = real(a)
        elif op == "num":
            v = a
        elif op == "sub":
            v = max(0, values[a] - values[args[1]])
        elif op == "add":
            v = values[a] + values[args[1]]
        else:
            assert op == "first"
            v = first(args[1], values[a])
        values.append(v)
    return values


def trace(epochs):
    d = run("trace", *TARGET, data=dict(CASE, epochs=epochs))
    assert d["measurements"] == [[x, real(x)] for x in dict.fromkeys(x for _, xs in epochs for x in xs)]
    assert d["fullProbes"] == sum(len(xs) for _, xs in epochs)
    assert len(d["epochs"]) == len(epochs)
    seen = set()
    total = 0
    truth = graph(CASE["nodes"])
    for (bound, xs), e in zip(epochs, d["epochs"]):
        ms = [m for m in product(range(bound+1), repeat=2)
              if all(predict(m, i) == real(i) for i in xs)]
        total += len(ms)
        assert e["survivors"] == len(ms) and e["newRows"] == len(set(ms) - seen)
        seen.update(ms)
        columns = [sorted(set(v)) for v in zip(*map(outputs, ms))] if ms else [[] for _ in truth]
        assert e["possible"] == columns
        folds = [v[0] if len(v) == 1 else None for v in columns]
        assert e["conditional"] == folds
        assert e["inScope"] == ((15, 6) in ms)
        approved = folds if e["inScope"] else [None]*len(folds)
        assert e["authorized"] == approved
        assert e["rewritten"] == [node if v is None else ["num", v]
                                  for node, v in zip(CASE["nodes"], approved)]
        assert graph(e["rewritten"]) == truth
    assert d["cachedRows"] == len(seen) and d["fullRows"] == total
    return d


def withdrawal():
    d = trace(CASE["epochs"])
    rows = d["epochs"]
    print("C: bound, survivors, f(24), f(20), gap, shortage19, shortage16, future, next")
    for e in rows:
        print(e["bound"], e["survivors"], *[e["conditional"][i] for i in [0,1,2,3,4,11,12]])
    for field in ["possible", "rewritten"]:
        assert rows[5][field] == rows[7][field] and rows[6][field] == rows[8][field]
    assert all(rows[7]["conditionalChange"][i] == "reopened" for i in [0,1,2,3,4,11,12])
    assert all(rows[7]["authorizationChange"][i] == "revoked" for i in [0,1,2,3,4,11,12])
    assert all(rows[8]["authorizationChange"][i] == "granted" for i in [0,1,2,3,4,11,12])
    assert all(v is None for v in rows[0]["authorized"])
    print("Probe count, fuel, graph rows (fresh / cached)",
          d["fullProbes"], len(d["measurements"]), d["fullFuel"], d["probeFuel"],
          d["fullRows"], d["cachedRows"])
    for invalid in [dict(CASE, observations=[[24,18]]), dict(CASE, epochs=[[24,[[24,18]]]]),
                    dict(CASE, nodes=[["read",24], ["add",0,1]]),
                    dict(CASE, nodes=[["observe",24,18]]), dict(CASE, epochs=[[24,[7,7]]])]:
        run("trace", *TARGET, data=invalid, reject=True)
    # This counterfeit answer agrees with reality but adds no evidence.
    assert sum(3 == first([-10,10,-19], a) for a in rows[5]["possible"][0]) == 9
    assert rows[5]["survivors"] == 13
    run("trace", *TARGET, data=dict(CASE, derived=[[3,3]]), reject=True)

    # All 256 subsets of the original menu. The seed probes are always
    # present, so some subsets yield the same active evidence.
    menu = [7,8,9,11,12,15,20,24]
    tests = 0
    for b in range(12,25):
        plans = [[b, sorted({7,10,12} | {x for x, bit in zip(menu, mask) if bit})]
                 for mask in product([0,1], repeat=len(menu))]
        trace(plans)
        tests += len(plans)
    print(tests, "subset and bound replays (832 distinct packets), no differences from fresh oracle")
    # Deliberately incorrect withdrawal methods. Each must be caught.
    wider = rows[3]["possible"]
    assert wider[2] == [4] and max(wider[0]) - min(wider[1]) != 4  # independent parents
    assert wider[3] == [3] and len(wider[0]) > 1                  # delete descendants
    assert outputs((12,6))[0] == 18 and len(wider[0]) > 1         # take first survivor
    assert wider[9] == [0] and len(wider[11]) > 1                 # ignore continuation
    print("Rejected 4 incorrect withdrawal shortcuts and 6 malformed or counterfeit plans")
    return rows


def pairing():
    data = dict(nodes=[["read",1], ["read",0], ["sub",0,1]],
                epochs=[[2,[2]], [2,[0]], [2,[2,1]], [2,[0,1]]])
    a,b,c,d = run("trace", "-1", "+1", data=data)["epochs"]
    assert a["possible"][::2] == b["possible"][::2] == [[1,2],[0,1]]
    assert c["possible"][2] == [0,1] and d["possible"][2] == [0]
    print("Same answer histograms before probing 1, surviving gaps", c["possible"][2], d["possible"][2])
    data = dict(nodes=[["read",0],["first",0,[-1]]], epochs=[[1,[0]], [0,[0]], [1,[0]]])
    a,b,c = run("trace", "-1", data=data)["epochs"]
    assert b["conditionalChange"] == c["conditionalChange"] == ["retained"]*2
    assert b["authorizationChange"] == ["revoked"]*2 and c["authorizationChange"] == ["granted"]*2
    print("Unchanged predictions with a failed premise still revoke both substitutions")


def spell(xs):
    return [f"{n:+d}" for n in xs]


def synthesis(rows):
    d = run("synthesis")
    joint = runpy.run_path(str(HERE / "joint.py"))
    fits, winners = joint["check"](d, first)
    assert len(fits) == 108 and sum(r[1] for r in fits) == 2 and len(winners) == 1
    for key, want in [("update", (36,18,5,1)), ("merge", (240,6,24,1))]:
        s = d[key]
        assert tuple(s[k] for k in ["candidates","fits","rows","tied"]) == want
        assert len(s["survivors"]) == s["fits"]
        print(key, *want, s["winner"])
    other = d["firstFitGrouping"]
    assert other["left"] == [[1,1],[1,3]] and other["right"] == [[1,1]]
    held = [[], [1,0,-1], [-1]*17, [1,-1]*6, [2**90,-2**91,2**90]]
    rng = random.Random(7341)
    held.extend([[rng.randint(-8,8) for _ in range(rng.randrange(2,10))] for _ in range(8)])
    # Feed all possible openings (not just the actual one) into the learned
    # assembler. Cross-check against the legacy guest and signed replay.
    trials = [(xs,k,rng.randrange(12)) for xs in held for k in range(len(xs)+1)]
    trials.extend(([-10,10,-limit], 2, x)
                  for limit in [19,16] for x in rows[5]["possible"][0])
    assert all(xs not in d["training"] for xs, _, _ in trials)
    visited = steps = 0
    for xs, k, x in trials:
        r = run("synthesize", str(k), str(x), *spell(xs))
        answer = first(xs,x) or None
        assert r["first"] == answer and r["total"] == sum(xs)
        records, low = [], 0
        for j, s in enumerate(accumulate(xs),1):
            if s < low:
                low = s
                records.append([-low,j])
        assert r["records"] == records
        visited += r["rowsVisited"]
        steps += r["replaySteps"]
        if k == 0 or xs[0:2] == [-10,10]:
            guest = run("shortage", str(x), *spell(xs))
            assert guest["first"] == answer and guest["records"] == records
    run("synthesize", "3", "0", "-1", reject=True)
    print(len(trials), "new splits/openings, rows visited vs raw events", visited, steps)


def caller():
    d = run("caller")
    controls = d["negativeControls"]
    assert len(controls) == 2 and all(c["status"] == "trace-mismatch" for c in controls)
    assert all(c["checkedEvents"] != c["rejectedEvents"] for c in controls)
    assert (d["input"],d["source"],d["proposal"]) == (58,0,1)
    rows = {r["question"]:r for r in d["cases"]}
    rng = random.Random(912)
    for _ in range(18):
        a,b,c = [rng.randrange(1,30) for _ in range(3)]
        text = f"({a}+{b})*{c}"
        r = run("caller",text)
        assert r["source"] == f"{text} = {(a+b)*c}"
        assert r["calls"] == list(map(ord, f"{a}+{b}){c}"))
        rows[text] = r
    for text,r in rows.items():
        assert r["events"] == [[x,int(48<=x<=57)] for x in r["calls"]]
        assert r["proposalEvents"] == [[x,int(48<=x<=58)] for x in r["proposalCalls"]]
        assert (r["events"] == r["proposalEvents"]) == (58 not in r["calls"])
        if not r["colonReached"]:
            assert r["safeFuel"] == r["proposalFuel"] and r["sameResult"]
        assert not r["globalAccepted"]
    masked = rows["0*1:"]
    assert masked["sameResult"] and masked["calls"] == masked["proposalCalls"]
    assert masked["events"] != masked["proposalEvents"]
    assert not rows["1 :2"]["colonReached"] and rows["1:2"]["colonReached"]
    print(len(rows), "calculator contexts", sum(r["colonReached"] for r in rows.values()),
          "reach colon, no cheaper conditional program when premise holds")
    print("0*1: equal answers and arguments, final event", masked["events"][-1],
          "vs", masked["proposalEvents"][-1])


if __name__ == "__main__":
    pairing()
    synthesis(withdrawal())
    caller()
    print("PASS withdrawal, synthesis, and caller controls")
