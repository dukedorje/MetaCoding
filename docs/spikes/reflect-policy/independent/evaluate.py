"""Independent, deterministic scoring of the frozen Python probe policy."""
import hashlib
import itertools
import json
from pathlib import Path
from types import ModuleType

HERE = Path(__file__).resolve().parent
PINS = {
    "policy.py": "124db20d2ab7a3050333a69504a6514a52784ebe22456c52a6a748dfc19bbcd6",
    "orders.json": "f4eb824282583928f59af619b71c6f08292aaf5a3541e5b056a212b7de0b0f0f",
}
COMMITMENT = "f4093879972499bac6362b9e252089f3b90fc9909e39167dac62009a9bb14c09"
TRAIN = [64,68,72,80,96,232,100,104,112,224,16,20,24,48,144,52,4,8,32,128,1,2,0]
START = [2**i for i in range(8)]


def require(condition, message):
    if not condition:
        raise ValueError(message)


def pinned(path, digest):
    data = path.read_bytes()
    require(hashlib.sha256(data).hexdigest() == digest, f"drift in {path.name}")
    return data


def valid(order):
    return (type(order) is list and all(type(p) is int for p in order)
            and sorted(order) == START)


def proposals(host, cases):
    lineage = [START.copy()]
    steps = []
    for g in range(2):
        order = lineage[-1]
        prefix, rest = order[:g], order[g:]
        misses = [m for m in cases if not (m & sum(prefix))]
        counts = [sum((m // p) % 2 for m in misses) for p in rest]
        pick = rest[counts.index(max(counts))]
        expected = prefix + [pick] + [p for p in rest if p != pick]
        actual, reported, n, tests = host.revise(order.copy(), cases.copy(), g)
        require(valid(actual) and actual == expected, "incorrect successor")
        require(reported == dict(zip(rest, counts)) and n == len(misses)
                and tests == n * len(rest), "incorrect proposal diagnostics")
        lineage.append(expected)
        steps.append(dict(counts=counts, eligible=n, chosen=pick,
                          suffix_tests=tests, prefix_tests=g * len(cases)))
    return lineage, steps


def first(order, mask):
    for cost, p in enumerate(order, 1):
        if p & mask:
            return cost, p
    return 8, None


def score(host, order, masks):
    require(valid(order), "malformed permutation")
    costs, hits = [], []
    for m in masks:
        cost, hit = first(order, m)
        # Independent reference by set-bit positions, including last hit vs exhaustion.
        positions = [order.index(2**i) for i in range(8) if (m >> i) % 2]
        index = min(positions, default=8)
        require(hit == (order + [None])[index] and cost == min(index + 1, 8),
                "incorrect first hit")
        require(cost == host.judge_cost(order, m), "builder score mismatch")
        costs.append(cost)
        hits.append(hit)
    return dict(total=sum(costs), costs=costs, hits=hits)


def malformed(host):
    outcomes = {}
    for name, order in {
        "duplicate": [2] + START[1:], "short": START[:-1],
        "foreign": START[1:] + [256], "boolean": [True] + START[1:],
        "float": [1.0] + START[1:], "string": ["1"] + START[1:],
    }.items():
        require(not valid(order), "judge accepted malformed order")
        try:
            host.accept(order)
        except (host.Reject, TypeError) as e:
            outcomes[name] = type(e).__name__
        else:
            outcomes[name] = "accepted"
    return outcomes


def main():
    files = {k: pinned(HERE.parent / k, v) for k, v in PINS.items()}
    orders = json.loads(files["orders.json"])
    require(len(orders) == 3 and all(map(valid, orders)), "malformed lineage")
    host = ModuleType("frozen")
    exec(compile(files["policy.py"], "policy.py", "exec"), host.__dict__)
    require(host.TRAIN == TRAIN and host.HOLDOUT_COMMIT == COMMITMENT, "split drift")
    lineage, steps = proposals(host, TRAIN)
    require(lineage == orders, "lineage drift")
    counter, _ = proposals(host, [128,129,130,8,12,16])
    require(counter[2][:2] == [128, 8], "counterfactual failed")
    _, ties = proposals(host, [1,2,4])
    require([s["chosen"] for s in ties] == [1, 2], "unstable ties")
    counts = dict(zip(START, steps[0]["counts"]))
    top = sorted(START, key=counts.get, reverse=True)[:2]
    policies = dict(start=orders[0], first=orders[1], second=orders[2],
                    reverse=START[::-1], static=top + [p for p in START if p not in top])
    holdout = json.loads(pinned(HERE / "holdout.json", COMMITMENT))
    require(len(set(TRAIN + holdout)) == 51 and len(holdout) == 28
            and all(type(m) is int and 0 <= m < 256 for m in holdout), "bad split")
    details, totals = {}, {}
    for split, cases in [("train", TRAIN), ("holdout", holdout), ("uniform", range(256))]:
        rows = {name: score(host, order, cases) for name, order in policies.items()}
        t = totals[split] = {name: r["total"] for name, r in rows.items()}
        if split == "uniform":
            require(set(t.values()) == {510}, "uniform discrepancy")
        else:
            details[split] = rows
            require(t["start"] > t["first"] > t["second"]
                    and t["second"] < min(t["reverse"], t["static"]), split + " failed")

    # Count the builder's optional exhaustive search separately from policy selection.
    enumeration = sum(first(order, m)[0] for order in itertools.permutations(START)
                      for m in TRAIN)
    proposal = sum(s["prefix_tests"] + s["suffix_tests"] for s in steps)
    verification = sum(totals["train"][k] for k in ("start", "first", "second"))
    saving = totals["holdout"]["start"] - totals["holdout"]["second"]
    overhead = proposal + verification
    ledger = dict(proposal=proposal, training_lineage_verification=verification,
                  optional_training_enumeration=enumeration, saving_per_batch=saving,
                  net_one_batch=saving - overhead,
                  net_with_enumeration=saving - overhead - enumeration,
                  first_profitable_batch=overhead // saving + 1,
                  first_profitable_with_enumeration=(overhead + enumeration) // saving + 1,
                  evaluation_one_pass_all_five={k: sum(v.values()) for k,v in totals.items()})
    print(json.dumps(dict(pins=PINS, commitment=COMMITMENT, train=TRAIN,
                          policies=policies, steps=steps, counterfactual=counter,
                          host_malformed=malformed(host), totals=totals,
                          ledger=ledger, details=details), separators=(",", ":"),
                     indent=2))


if __name__ == "__main__":
    main()
