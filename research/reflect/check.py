"""Independent black-box checks and a replay of the three frozen packets."""
import itertools
import json
from collections import Counter
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent
BINARY = sys.argv[1]


def call(*args, data=None, reject=None):
    run = subprocess.run([BINARY, *args], text=True, capture_output=True,
                         input=json.dumps(data), timeout=30)
    if reject is not None:
        assert run.returncode == 1 and reject in run.stderr, (args, run)
        return
    assert run.returncode == 0, (args, run.stderr)
    return json.loads(run.stdout)


def ledger(ops):
    total = low = 0
    for op in ops:
        total += int(op)
        low = min(low, total)
    return total, low


def predict(model, x):
    debit, credit = model
    return max(0, x - debit) + credit


def pair(model):
    return model["debit"], model["credit"]


def check_search(name, p, ops):
    # The two one-shot guesses see the seed, never a new answer.
    result = call("trial", data=dict(p, target=ops))
    total, low = ledger(ops)
    truth = -low, total-low
    candidates = [m for m in itertools.product(range(p["bound"] + 1), repeat=2)
                  if all(predict(m, x) == y for x, y in p["observations"])]
    assert pair(result["audit"]) == truth
    assert result["inFamily"] == (truth in candidates)
    assert len(candidates) == result["seedFits"]
    assert tuple(p["guess"]) in candidates
    print(f'{name}: audit={truth} seedFits={len(candidates)} seedFuel={result["seedFuel"]}'
          f' first={candidates[0]} AI-guess={tuple(p["guess"])}')
    for policy in ["ascending", "plain", "guided"]:
        models = candidates
        run = result[policy]
        assert len(run["steps"]) <= p["budget"]
        probes = []
        # One predicted answer per (model,input) in a full scoring pass.
        # Count only queried rounds, separately from oracle and replay work.
        predictions = 0
        for row in run["steps"]:
            # Recompute the ranking from the public information only.
            groups = {i: Counter(predict(m, i) for m in models) for i in p["menu"]}
            viable = [i for i, ys in groups.items() if len(ys) > 1]
            hints = p["prefer"] if policy == "guided" else []
            def priority(i):
                return (max(groups[i].values()),
                        hints.index(i) if i in hints else len(hints), i)
            x = min(viable) if policy == "ascending" else min(viable, key=priority)
            predictions += len(models) * (1 + sorted(p["menu"]).index(x)
                                          if policy == "ascending" else len(groups))
            assert x == row["asked"] and len(models) == row["before"]
            y = predict(truth, x)
            assert y == row["answer"]
            models = [m for m in models if predict(m, x) == y]
            settled = [i for i in viable if i != x and len({predict(m, i) for m in models}) == 1]
            assert sorted(settled) == row["newlySettled"] and len(models) == row["after"]
            probes.append((x, y, len(settled)))
        assert list(map(pair, run["remaining"])) == models
        f = run["frontier"]
        assert f["remaining"] == len(models)
        if f["status"] == "no-legal-separator":
            assert len(models) > 1 and f["requestOnly"] not in p["menu"]
            assert all(len({predict(m, i) for m in models}) == 1 for i in p["menu"])
        misses = [x for x,y in f.get("deduced", []) if y != predict(truth,x)]
        fuel = sum(r["fuel"] for r in run["steps"])
        print(f'  {policy}: (input,answer,other deductions)={probes} fuel={fuel} scorePredictions={predictions}'
              f' remaining={len(models)} status={f["status"]} wrongMenuInputs={misses}')
    return result


def check_program(ops):
    trial = call("optimize", *ops)
    total, low = ledger(ops)
    expected = ([str(low)] if low else []) + ([f"+{total-low}"] if total != low else [])
    assert trial["replacement"] == expected
    assert (trial["totalChange"], trial["lowestPrefix"]) == (total, low)
    for row in trial["runs"]:
        x = row["input"]
        for op in ops:
            x = max(0, x + int(op))
        assert x == row["output"]
    return trial


def main():
    public = json.loads((HERE / "public.json").read_text())
    reveal = json.loads((HERE / "reveal.json").read_text())
    assert set(reveal) == {"A", "B", "C"} and public["B"] == public["C"]
    print(call("discover"))
    scores = {n: check_search(n, public[n], ops) for n,ops in reveal.items()}
    assert [s["asked"] for s in scores["A"]["guided"]["steps"]] == [9]
    assert scores["B"]["guided"]["frontier"]["remaining"] == 4
    assert not scores["C"]["inFamily"]
    assert pair(scores["C"]["guided"]["frontier"]["model"]) == (12, 6)
    assert call("compare", *reveal["C"], "--", "-12", "+6")["status"] == "different"
    # A retrospective stress test. No answer is supplied to 'challenge'.
    packet = dict(public["C"], observations=[[10,6], [7,6], [12,6]])
    challenge = call("challenge", "24", data=packet)
    extra = challenge["alternative"]["input"]
    assert challenge["original"]["remaining"] == 1 and extra == 24
    answer = call("run", str(extra), *reveal["C"])["output"]
    packet["observations"].append([extra, answer])
    updated = call("challenge", "24", data=packet)
    assert updated["original"]["status"] == "inconsistent"
    assert pair(updated["alternative"]["model"]) == (15, 6)
    print(f"Retrospective scope check C: input {extra} -> {answer}, old family inconsistent, wider fit (15,6)")
    # A post-reveal variation. Break primary ties using the wider family's
    # worst case, retaining the original legal menu and two-query budget.
    replay = dict(public["C"], observations=list(public["C"]["observations"]))
    for expected in [7, 24]:
        choices = call("challenge", "24", data=replay)
        tie = choices["widerTieBreak"]
        assert tie["worst"] == choices["original"]["worst"] and tie["input"] == expected
        y = call("run", str(expected), *reveal["C"])["output"]
        replay["observations"].append([expected, y])
    assert call("ask", data=replay)["status"] == "inconsistent"
    print("Retrospective tie-break C: 7 then 24 refute the declared family within two probes")
    # Adversarial advice cannot expand the domain, force a worse split or invent an answer.
    hint = dict(public["A"], prefer=[100, 0, 0])
    assert call("ask", data=hint)["input"] == 8
    for policy in ("plain", "ascending", "guided"):
        zero = call("trial", data=dict(public["A"], budget=0, target=reveal["A"]))[policy]
        assert zero["steps"] == []
        assert zero["frontier"]["input"] == scores["A"][policy]["steps"][0]["asked"]
    unavailable = call("ask", data=dict(public["A"], menu=[]))
    assert unavailable["status"] == "no-legal-separator" and "input" not in unavailable
    bad = dict(public["A"], observations=[[4,5],[4,7]])
    assert call("ask", data=bad)["status"] == "inconsistent"
    call("trial", data=dict(bad, target=reveal["A"]), reject="seed conflicts")
    call("ask", data=dict(hint,bound=1000), reject="limits exceeded")

    # Correct candidates need not be minimal. Code outside the fragment is refused.
    assert call("compare", "+1", "--", "+1", "+0")["status"] == "equivalent"
    call("certify", "+1", data=[1,[3,0]], reject="rejected")
    call("certify", data=[1,1], reject="rejected")
    call("certify", data=[1,0.5], reject="expected")
    body = 0
    for _ in range(128):
        body = [6, [2, 0], [4, body, [2, [0]]]]
    assert call("certify", data=[1, body])["replacement"] == ["+0"] * 128
    call("certify", data=[1, [6, [2, 0], [4, body, [2, [0]]]]], reject="maximum 128")
    call("optimize","*7",reject="expected")
    for src,dst in [(["-1"],["-2"]), ([],["-3","+3"])]:
        submitted = check_program(dst)["reflectData"]
        call("certify", *src, data=submitted, reject="rejected")
        assert call("compare", *src, "--", *dst)["status"] == "different"
    for ops in [*reveal.values(), ["+0"], ["+7", "-5", "-9", "+1"], ["-100000", "+7"]]:
        trial = check_program(ops)
        assert call("certify", *ops, data=trial["reflectData"])["replacement"] == trial["replacement"]
        before = sum(r["before"] for r in trial["runs"])
        after = sum(r["after"] for r in trial["runs"])
        print(f'{ops} -> {trial["replacement"]} guest={trial["guestFuel"]} six runs={before}->{after}')
    total = 0
    for length in range(4):
        for ops in itertools.product(["-2", "-1", "+1", "+2"], repeat=length):
            check_program(ops)
            total += 1
    print(f"PASS {total} exhaustive short programs, three blind cases and negative controls")


if __name__ == "__main__":
    main()
