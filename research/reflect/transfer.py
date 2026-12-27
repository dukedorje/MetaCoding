"""Frozen selection, independent transfer cases and searches for counterexamples."""
from fractions import Fraction
from hashlib import sha256
from itertools import accumulate, product
import json
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent
BASES = ("original", "probe", "fused", "reuse")


def run(*args, data=None, raw=False):
    p = subprocess.run([sys.argv[1], *args], input=json.dumps(data), text=True,
                       capture_output=True, timeout=120)
    if p.returncode:
        raise RuntimeError((args, p.stderr))
    return p.stdout if raw else json.loads(p.stdout)


def ledger(xs):
    sums = list(accumulate(map(int, xs), initial=0))
    return -min(sums), sums[-1]-min(sums)


def check(xs, result):
    assert result["source"] == xs and "error" not in result, result
    d, c = ledger(xs)
    bound = sum(max(0, -int(x)) for x in xs)
    terms = ([f"-{d}"] if d else []) + ([f"+{c}"] if c else [])
    body = 0
    for op in terms:
        body = [6, [2, int(op.startswith("-"))], [4, body, [2, [abs(int(op))]]]]
    assert result["replacement"] == terms
    assert result["receipt"] == [[1, body], bound, c, bound-d+c]


def decline(xs, x):
    for n in map(int, xs):
        if x+n >= 0:
            x += n
    return x


def interpretation():
    found = None
    for length in range(4):
        for xs in product(["-1", "+1"], repeat=length):
            for x in range(3):
                r = run("boundary", str(x), *xs)
                d, _ = ledger(xs)
                assert r["threshold"] == d and r["allRepresentativesAgree"] == (x >= d)
                a, b, l, h = r["examples"]
                assert len({p["saturate"] for p in r["examples"]}) == 1
                for p in r["examples"]:
                    assert p["decline"] == decline(p["chain"], x)
                assert (l["decline"] == h["decline"]) == (x >= d)
                if a["decline"] != b["decline"] and found is None:
                    found = (list(xs), x, b["chain"], a["decline"], b["decline"])
    assert found == (["-1", "-1"], 1, ["-2"], 0, 1)
    print("First refusal witness (history, opening, compressed, original, compressed answer)", found)


def family(label, cases):
    scored = [r for r in cases if "error" not in r]
    assert len(scored) == len(cases), [(label, r["error"]) for r in cases if "error" in r]
    sums = [sum(r[k] for r in scored) for k in (*BASES, "selected")]
    counts = []
    for name in BASES:
        delta = [r["selected"] - r[name] for r in scored]
        counts.append("/".join(str(sum(1 for x in delta if (x>0)-(x<0) == s))
                               for s in [-1,0,1]))
    print(label, len(cases), *sums, *counts)
    return sums


def engines():
    exported = run("generated-code", raw=True)
    digest = sha256(exported.encode()).hexdigest()
    assert digest == (HERE / "selected.sha256").read_text().strip()
    assert run("verify-winner")["sameEngine"]
    code = json.loads(exported)
    assert code[2] == [2, code[1]]
    forged = [0, code[1][1], [1,0]]
    p = subprocess.run([sys.argv[1], "run-winner", "+1"], text=True, capture_output=True,
                       input=json.dumps([0,forged,[2,forged]]), timeout=30)
    assert p.returncode == 1 and "unrecognized winner" in p.stderr
    result = run("generate")
    assert result["generated"] == result["failed"] + result["passed"] == 1458
    assert result["searchFuel"] == result["failedFuel"] + result["passedFuel"]
    assert result["totalFuel"] == result["searchFuel"] + result["baselineFuel"] + result["replayFuel"]
    assert result["trainingFuel"]["selected"] == min(result["passedRules"].values())
    assert result["rejected"] == ["changed infer", "missing evidence"]
    print("Winner", result["rule"], digest)
    print("Candidates", result["generated"], "passed", result["passed"], "failed fuel",
          result["failedFuel"], "search fuel", result["searchFuel"],
          "search + references + replay", result["totalFuel"], "controls", result["separateControlFuel"])
    print("Training", result["trainingFuel"])
    families = json.loads((HERE / "challenges.json").read_text())
    inputs = [xs for group in families for xs in group["cases"]]
    assert len(set(map(tuple, inputs))) == len(inputs) == 30
    results = run("generated-batch", data=inputs)
    assert len(results) == len(inputs)
    print("Per family: n, original/probe/fused/reuse/selected fuel, then W/T/L vs each baseline")
    fresh, errors, overlap = [], [], []
    first = 0
    for group in families:
        part = results[first:first+len(group["cases"])]
        first += len(part)
        new = []
        for ix, (xs,r) in enumerate(zip(group["cases"],part)):
            check(xs,r)
            loaded = run("run-winner",*xs,data=code)
            assert loaded["receipt"] == r["receipt"] and loaded["fuel"] == r["selected"]
            assert r["rule"] == result["rule"]
            key = (group["family"],ix)
            if xs in result["training"]:
                overlap.append(key)
                continue
            new.append(r)
            fresh.append((key,r))
            d, _ = ledger(xs)
            openings = {0,1,max(0,d-1),d,d+1}
            for x in sorted(openings):
                if decline(xs,x) != decline(r["replacement"],x):
                    assert x < d
                    errors.append((key,x))
        family(group["family"],new)
    assert overlap == [("identities",0)]
    print("Excluded overlap (zero based)", overlap)
    totals = family("Outside selection", [r for _,r in fresh])
    # Stricter, retrospective overlap screen suggested by the reader.
    # This still cannot establish that the workload is representative.
    seen = {ledger(xs) for xs in result["training"]}
    def familiar(xs):
        d,c = ledger(xs)
        if (d,c) in seen or (d <= 4 and c <= 4):
            return True
        return any(seed and xs[:len(seed)] == seed for seed in result["training"])
    print("Related by summary, discovery grid or nonempty prefix",
          [k for k,r in fresh if familiar(r["source"])])
    family("Stricter screen", [r for _,r in fresh if not familiar(r["source"])])
    for i, name in enumerate(BASES):
        key,r = max(fresh,key=lambda p: Fraction(p[1]["selected"],p[1][name]))
        saved = totals[i]-totals[-1]
        payback = (result["searchFuel"] + saved - 1)//saved if saved > 0 else "never"
        print("vs",name,"highest ratio",key,r["selected"],"/",r[name],
              "search payback in repeated challenge batches",payback)
    print("Declining rather than saturating: changed answers on",len(set(k for k,_ in errors)),
          "of",len(fresh),"histories at sampled openings")
    # After reveal, replay the other rule that passed train. Do not
    # rerank or change the frozen winner based on these cases.
    runner = run("alternative-batch",data=[r["source"] for _,r in fresh])
    assert len(runner) == len(fresh)
    for other, (_,r) in zip(runner, fresh):
        assert other["rule"] in result["passedRules"] and other["rule"] != result["rule"]
        assert other["receipt"] == r["receipt"]
    print("Retrospective runner-up",sum(r["fuel"] for r in runner),"fuel,",
          sum(r["fuel"] < old["selected"] for r,(_,old) in zip(runner,fresh)),"strict wins")
    # Post-reveal stress, never part of the headline score. Locate adjacent
    # exponents where the winner ceases to beat the original on one deposit.
    sizes = [1, 64, 128, 256, 512, 1024, 2048]
    def loses(n):
        return n["selected"] > n["original"]
    tests = run("generated-batch",data=[[f"+{2**n}"] for n in sizes])
    i = next(i for i,r in enumerate(tests) if loses(r))
    assert i > 0
    lo,hi = sizes[i-1:i+1]
    while lo+1 < hi:
        mid = (lo+hi)//2
        if loses(run("generated",f"+{2**mid}")):
            hi = mid
        else:
            lo = mid
    print("Single deposit exponents (original, selected)",
          [(n, r["original"], r["selected"]) for n,r in zip([lo,hi],
              run("generated-batch",data=[[f"+{2**n}"] for n in (lo,hi)]))])


def inspection():
    d = run("inspect","0")
    assert run("inspect-successor",raw=True) == run("successor",raw=True)
    assert d["poison"] == "rejected" and d["tie"]["winner"] == "original"
    assert d["changedOffer"]["winner"] == "probe"
    assert d["changedEngine"]["sites"] == 0 and d["changedReference"]["sites"] == 1
    assert [r["sites"] for r in d["structural"]] == [0,2,1,3,0]
    for depth,rows in [(0,d["training"]),(1,run("inspect","1"))]:
        assert all(r["winner"] == "fused" and r["depth"] == depth for r in rows)
        totals = [sum(r[k] for r in rows) for k in ("original","walk","memo")]
        print("Depth",depth,"original/walk/warm-key totals",totals)
        for r in rows:
            print(r["base"],r["original"],r["walk"],r["memo"])
    print("Cost setup",d["setupFuel"],"changed engine/reference memo",d["changedEngine"]["memo"],
          d["changedReference"]["memo"],"poison refused")
    print("Synthetic sites and prices",[(r["base"],r["sites"],r["original"],r["walk"],r["memo"])
                                        for r in d["structural"]])
    # Locate reversals without assuming the cost difference is monotone.
    def price(n):
        r = run("payload", str(n))
        return (n, r["walk"], r["memo"])
    samples = [price(0)] + [price(2**i) for i in range(16)]
    def faster(t):
        return t[2] < t[1]
    reversals = []
    for l,h in zip(samples,samples[1:]):
        if faster(l) == faster(h):
            continue
        while l[0]+1 < h[0]:
            mid = price((l[0]+h[0])//2)
            if faster(mid) == faster(l):
                l = mid
            else:
                h = mid
        reversals.append([l,h])
    assert len(reversals) >= 2
    print("Warm cache reversals (literal items, walk, memo)", reversals)


if __name__ == "__main__":
    engines()
    inspection()
    interpretation()
    print("PASS transfer, inspector and boundary controls")
