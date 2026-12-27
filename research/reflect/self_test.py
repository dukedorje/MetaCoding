"""Replay the frozen self-inspection and independently check its exact output."""
import json
import random
from pathlib import Path
from subprocess import run
import sys

HERE = Path(__file__).resolve().parent


def invoke(*args, data=None, reject=None):
    p = run([sys.argv[1], *args], input=json.dumps(data), capture_output=True,
            text=True, timeout=45)
    if reject:
        assert p.returncode == 1 and not p.stdout and reject in p.stderr, p
    else:
        assert p.returncode == 0, p.stderr
        return json.loads(p.stdout)


def expected(ops):
    total = low = withdrawals = 0
    for s in ops:
        n = int(s)
        withdrawals += max(0, -n)
        total += n
        low = min(total, low)
    out = ([str(low)] if low else []) + ([f"+{total-low}"] if total != low else [])
    body = 0
    for op in out:
        body = [6, [2, int(op.startswith("-"))], [4, body, [2, [abs(int(op))]]]]
    return out, [[1, body], withdrawals, total-low, total+withdrawals]


def main():
    d = invoke("diagnose")
    assert d["observation"] == "exact balance receipt"
    assert d["training"] == [[], ["+7", "-5", "-9", "+1"], ["-3", "+8"], ["-1", "+1"]*8]
    names = ["original", "probe", "fused"]
    assert [r["engine"] for r in d["candidates"]] == names
    costs = {n: 0 for n in names}
    for ops in d["training"]:
        r = invoke("stress", *ops)
        for n in names:
            costs[n] += r[n]
    assert [r["trainingFuel"] for r in d["candidates"]] == list(costs.values())
    assert d["winner"] == min(costs, key=costs.get) == "fused"
    assert (d["beforeSites"], d["afterSites"]) == (1, 0)
    controls = invoke("controls")
    assert controls["sites"] == 0 and controls["fromProbe"] == "fused"
    assert controls["tie"] == "probe" and len(set(controls["failures"])) == 4
    print("Site-free incumbent improved, earlier tie kept, refused", controls["failures"])
    assert sum(costs.values()) == d["searchFuel"]
    assert d["totalFuel"] == sum(d[k] for k in ["searchFuel","proposalFuel","replayFuel"])
    saved = costs["original"] - costs["fused"]
    assert d["paybackBatches"] == (d["totalFuel"]+saved-1)//saved
    print("training", costs, "interpreter subterms 1 -> 0")
    print("search, propose, replay", d["searchFuel"],d["proposalFuel"],
          d["replayFuel"],"total",d["totalFuel"],"payback",d["paybackBatches"])

    code = invoke("successor")
    assert code[0] == 0 and code[2] == [2, code[1]]
    assert code[1][0] == 0 and code[1][2][0] == 0
    # Forging just the self-description must also be rejected.
    invoke("reuse", "+1", data=[0, code[1], [2,[1,0]]], reject="unknown synthesizer")
    # Change the executable engine. A matching forged self-description
    # is no more authoritative than a stale one.
    forged = [0, code[1][1], [1,0]]
    invoke("reuse", "+1", data=[0, forged, code[2]], reject="unknown synthesizer")
    invoke("reuse", "+1", data=[0, forged, [2,forged]], reject="unknown synthesizer")
    invoke("reuse", "+1", data=[1,0], reject="unknown synthesizer")
    rng = random.Random(271828)
    tests = list(json.loads((HERE/"reveal.json").read_text()).values())
    tests.extend([["-100000","+7"], ["+12","+8","+1"], ["-1"]*32, ["-1","+1"]*32])
    tests.extend([[f"{rng.randint(-100,100):+d}" for _ in range(rng.randint(1,48))]
                  for _ in range(16)])
    before = after = wins = 0
    for ops in tests:
        assert ops not in d["training"]
        trial = invoke("improve", *ops)
        cached = invoke("reuse", *ops, data=code)
        result, receipt = expected(ops)
        assert cached["replacement"] == trial["replacement"] == result
        assert cached["receipt"] == trial["receipt"] == receipt
        assert cached["fuel"] == trial["successorFuel"]
        assert trial["budget"] == min(trial["originalFuel"], trial["successorFuel"])
        assert trial["originalFinished"] == (trial["budget"] >= trial["originalFuel"])
        assert trial["successorFinished"] == (trial["budget"] >= trial["successorFuel"])
        before += trial["originalFuel"]
        after += trial["successorFuel"]
        wins += trial["successorFuel"] < trial["originalFuel"]
    assert wins == len(tests) and after < before
    print("outside selection", len(tests), "exact receipts, wins", wins, "fuel", before, after)
    for bits in [512,4096]:
        ops = [f"+{2**bits}"]
        r = invoke("stress", *ops)
        assert r["fused"] > r["original"] > r["reuse"]
        bad = invoke("improve", *ops)
        assert bad["originalFinished"] and not bad["successorFinished"]
        assert bad["receipt"] == expected(ops)[1]
        print("single deposit 2^" + str(bits), r)
    long = invoke("stress", *(["-1","+1"]*64))
    assert long["reuse"] > long["fused"]
    print("64 pairs", long)
    print("PASS exact output, cold selection, reuse, quote rejection and fuel reversals")


if __name__ == "__main__":
    main()
