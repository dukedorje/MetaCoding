"""Replay both studies with an independent oracle and change their assumptions."""
from collections import Counter
from itertools import accumulate, product
import json
from math import ceil
from pathlib import Path
import random
import subprocess
import sys

HERE = Path(__file__).resolve().parent


def run(*args, packet=None):
    cmd = [sys.argv[1], *args]
    p = subprocess.run(cmd, input=json.dumps(packet), text=True, capture_output=True,
                       timeout=30, check=False)
    assert not p.returncode, (cmd, p.stderr)
    return json.loads(p.stdout)


def revision():
    p = json.loads((HERE / "public.json").read_text())["C"]
    target = json.loads((HERE / "reveal.json").read_text())["C"]
    trace = run("trial", packet=dict(p, target=target))["plain"]["steps"]
    observed = p["observations"] + [[q["asked"], q["answer"]] for q in trace]
    p.update(observations=observed, extra=[])
    wide = run("revise", "24", packet=p)
    x = wide["current"]["input"]
    y = run("run", str(x), *target)["output"]
    p["extra"] = [[x, y]]
    settled = run("revise", "24", packet=p)
    unsupported = run("revise", "12", packet=p)
    assert (x, y) == (24, 15)
    for report, status in [(wide, "reopened"), (settled, "refuted"),
                           (unsupported, "inconsistent")]:
        assert report["observations"] == observed
        assert report["menu"] == p["menu"] and report["prefer"] == p["prefer"]
        for key, evidence in [("previous", observed), ("current", observed + report["extra"])]:
            assert not ({i for i, y in report[key].get("deduced", [])} & {i for i, y in evidence})
        rows = report["priorDeductions"]
        assert {r["input"] for r in rows} == {8, 9, 11, 15, 20, 24}
        # Recompute the new set without importing previous conclusions.
        b = report["current"]["conditionalOnBound"]
        models = [(d, c) for d, c in product(range(b + 1), repeat=2)
                  if all(max(0, i-d) + c == j for i, j in observed + report["extra"])]
        for row in rows:
            i = row["input"]
            possible = sorted({max(0, i-d) + c for d, c in models})
            assert possible == row["possibleNow"]
            expected = ("inconsistent" if not possible else
                        "refuted" if row["prior"] not in possible else
                        "retained" if len(possible) == 1 else "reopened")
            assert row["status"] == expected
            if i in (15, 20, 24):
                assert expected == status
        print("C", b, report["extra"], len(models), "survivors",
              dict(sorted(Counter(r["status"] for r in rows).items())))
    assert "deduced" not in unsupported["current"]
    assert settled["current"]["model"] == {"debit": 15, "credit": 6}
    # Negative control. A caller can still mislabel a prior prediction.
    # If source is available, check it with trial at zero new-query budget.
    stale = next(r["prior"] for r in wide["priorDeductions"] if r["input"] == x)
    poisoned = run("revise", "24", packet=dict(p, extra=[[x, stale]]))
    assert poisoned["current"]["model"] == {"debit": 12, "credit": 6}
    clean = dict(p, target=target, observations=observed + [[x, y]], budget=0, bound=24)
    assert run("trial", packet=clean)["inFamily"]
    bad = dict(clean, observations=observed + [[x, stale]])
    failed = subprocess.run([sys.argv[1], "trial"], input=json.dumps(bad), text=True,
                            capture_output=True, timeout=30, check=False)
    assert failed.returncode == 1 and "seed conflicts" in failed.stderr
    print("Stale 24 -> 18 relabeled as evidence fools revise, source replay rejects it")


def first(ops, x):
    return next((i for i, s in enumerate(accumulate(map(int, ops)), 1) if x+s < 0), None)


def check_shortage(ops, x):
    r = run("shortage", str(x), *ops)
    records, low = [], 0
    for i, s in enumerate(accumulate(map(int, ops)), 1):
        if s < low:
            low = s
            records.append([-s, i])
    assert r["records"] == records and r["first"] == first(ops, x)
    assert r["total"] == sum(map(int, ops)) and r["length"] == len(ops)
    return r


def histories():
    result = run("retention")
    fits = [r for r in result["trials"] if r["fits"]]
    assert len(result["trials"]) == 8 and sorted(r["retained"] for r in fits) == [2, 3, 3, 4]
    assert result["winner"] == {"lower": True, "equal": False, "higher": False}
    print("Retention: 8 policies, 4 fits, 1 cheapest on the training trace")
    rng = random.Random(96013)
    for _ in range(48):
        ops = [f"{rng.randint(-12,12):+d}" for _ in range(rng.randrange(1, 28))]
        check_shortage(ops, rng.randrange(24))
    print("48 fresh generated histories checked against signed replay")
    cases = [
        ("empty", [], 0),
        ("tied low", ["-4", "+4", "-4"], 4),
        ("late", ["+3", "-2"]*12 + ["-15"], 2),
        ("large", [f"-{2**128}", "+3"], 2**128-1),
        ("sparse early", ["-1", "+1"]*64, 0),
        ("sparse safe", ["-1", "+1"]*64, 1),
        ("dense", ["-1"]*128, 128)]
    for label, ops, x in cases:
        r = check_shortage(ops, x)
        delta = r["rawFuel"] - r["queryFuel"]
        payback = ceil(r["buildFuel"]/delta) if delta > 0 else None
        print(label, "first", r["first"], "cells raw/profile", r["rawCells"], r["profileCells"],
              "fuel build/raw/query", r["buildFuel"], r["rawFuel"], r["queryFuel"],
              "queries to recover build", payback)

    # Hand the previous experiment's actual accepted output to a stronger test.
    for source, expected in [
        (["+0", "-4", "+4"], (True, False, False)),
        (["-4", "+4", "+0"], (True, True, False)),
        (["-4", "+4"], (True, True, True)),
    ]:
        proposal = run("optimize", *source)["replacement"]
        assert proposal == ["-4", "+4"]
        review(source, proposal, expected)
    review(["+1"], ["+2"], (False, True, False))
    review(["-5", "+0", "+2", "-4"], ["-5", "+2", "-4", "+0"], (True, False, False))


def review(a, b, expected):
    verdicts = run("review", *a, "--", *b)
    keys = ["finalBalance", "firstShortage", "firstShortageWithContinuations"]
    assert tuple(verdicts[k]["status"] == "equivalent" for k in keys) == expected
    print("Review", a, "vs", b, "final/first/future", expected)
    for name in keys[1:]:
        row = verdicts[name]
        if row["status"] == "equivalent":
            continue
        tail = row["append"]
        assert (not tail or (name == keys[2] and len(tail) == 1))
        x = row["opening"]
        left, right = [check_shortage(ops + tail, x)["first"] for ops in [a, b]]
        assert left != right and (left, right) == (row["source"], row["proposal"])
        print(" ", name, "open", x, "append", tail, "first", left, right)


def routine():
    r = run("routine")
    rows = r["candidates"]
    assert len(rows) == 18 and all(c["fits"] for c in rows)
    assert r["searchFuel"] == r["sourceFuel"] + sum(c["fuel"] for c in rows)
    assert {(c["lo"], c["hi"], c["order"]) for c in rows} == set(
        product([47, 48, 49], [56, 57, 58], ["lower", "upper"]))
    for c in rows:
        assert c["accepted"] == ((c["lo"], c["hi"]) == (48, 57))
        if not c["accepted"]:
            i, (a, b) = c["counterexample"]
            assert a != b and a == (48 <= i <= 57) and b == (c["lo"] <= i <= c["hi"])
    print("Classifier: 18 sparse fits, 16 counterexamples, 2 proven trees")
    q = r["questions"]
    rival = rows
    for step in q["steps"]:
        def split(i):
            n = sum(c["lo"] <= i <= c["hi"] for c in rival)
            return max(n, len(rival)-n)
        x = min(range(128), key=split)
        assert x == step["input"] and step["before"] == len(rival)
        assert step["answer"] == (48 <= x <= 57)
        rival = [c for c in rival if (c["lo"] <= x <= c["hi"]) == step["answer"]]
        assert step["after"] == len(rival)
    assert q["status"] == "no-legal-separator" and len(rival) == 2
    assert all(c["accepted"] for c in rival)
    print("Boundary questions", [(s["input"], s["after"]) for s in q["steps"]])
    assert r["winner"]["fuel"] == min(c["fuel"] for c in rival)
    assert r["high"]["lowerFirst"] > r["high"]["upperFirst"]
    assert r["orderBudget"]["lowerFirst"] == "exhausted" and r["orderBudget"]["upperFirst"] == "halted"
    fixed = r["fixedBudget"]
    assert fixed["original"] == "exhausted" and fixed["replacement"] == "halted"
    assert fixed["replacementFuel"] <= fixed["budget"] < fixed["sourceFuel"]
    print("At", fixed["input"], "with", fixed["budget"], "fuel", fixed["original"], fixed["replacement"])
    delta = r["sourceFuel"] - r["winner"]["fuel"]
    audit = r["audit"]["fuel"] + q["sourceFuel"] + q["auditFuel"]
    assert r["reuseForBreakEven"] == ceil(r["searchFuel"]/delta)
    print("Classifier fuel original/selected", r["sourceFuel"], r["winner"]["fuel"],
          "search", r["searchFuel"], "audit and questions", audit)
    print("Batches to recover search, then search plus audit and questions",
          r["reuseForBreakEven"], ceil((r["searchFuel"]+audit)/delta))
    calc = r["calculator"]
    assert calc["result"] == "2 * (3 + 4) * 5 - 100 / (7 - 2) = 50"
    print("Calculator", calc["result"], "fuel", calc["sourceFuel"], calc["replacementFuel"])
    total = (r["searchFuel"] + audit + r["budgetWitnessFuel"] + sum(
        group[k] for group, keys in [
            (calc, ["sourceFuel", "replacementFuel"]), (fixed, ["sourceFuel", "replacementFuel"]),
            (r["high"], ["lowerFirst", "upperFirst"])] for k in keys))
    assert total == r["totalReportFuel"]
    print("Full routine report fuel", total, "recovered in", ceil(total/delta), "batches")


def contexts():
    # Retrospective challenges. All rivals run in a private copy of the
    # calculator. Their outputs never authorize a program replacement.
    fuel = 0
    for expression, answer, count in [
        (None, 50, 12), ("8 / 2", 4, 18), ("8/2", 4, 12), ("10/2+9", 14, 4),
        ("1:2", 1, 12), ("10/2+9:1", 14, 2), ("0*1:2", 0, 18), ("+".join("1"*10), 10, 18)]:
        report = run("calculator", *([] if expression is None else [expression]))
        assert report["result"].endswith(f" = {answer}")
        rows = report["rows"]
        fuel += report["fuel"] + sum(r["fuel"] for r in rows)
        matches = [r for r in rows if r["result"] == report["result"]]
        assert len(rows) == 18 and len(matches) == count
        assert all(c["matches"] == (c in matches) for c in rows)
        lower, upper = [r for r in rows if r["accepted"]]
        assert lower in matches and upper in matches
        colon, = [r for r in rows if r["exceptColonTree"]]
        assert (colon["lo"], colon["hi"], colon["order"]) == (48, 58, "lower")
        assert colon["matches"] == (expression not in ("1:2", "10/2+9:1"))
        if expression is None:
            assert rows[0]["matches"] and rows[0]["fuel"] == lower["fuel"]
        if expression == "8/2":
            assert rows[0]["result"] == "8/2 = 802"
        if expression == "10/2+9":
            assert {(r["lo"], r["hi"]) for r in matches} == {(48, 57), (48, 58)}
        if expression == "1:2":
            assert colon["result"] == "1:2 = 202"
        if expression == "+".join("1"*10):
            assert lower["fuel"] < report["fuel"] < upper["fuel"]
        print("Context", report["result"], count, "fits, fuel source/lower/upper",
              report["fuel"], lower["fuel"], upper["fuel"])
    print("Additional whole-program challenges, 8 x 19 runs, fuel", fuel)


if __name__ == "__main__":
    revision()
    histories()
    routine()
    contexts()
    print("PASS changes of family, observation, continuation, budget and workload")
