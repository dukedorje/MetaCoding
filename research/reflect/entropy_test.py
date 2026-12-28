"""Cross-check exact integer factors against an independent empirical Shannon calculation."""
from collections import Counter
from itertools import accumulate, combinations
from math import isclose, log2, prod
from pathlib import Path
import json
import random
import subprocess
import sys

HERE = Path(__file__).resolve().parent


def invoke(rows, opening, reject=False):
    p = subprocess.run([sys.argv[1], "entropy", str(opening)], text=True,
                       input=json.dumps(rows), timeout=15, capture_output=True)
    if reject:
        assert p.returncode == 1 and not p.stdout
        return
    assert p.returncode == 0, p.stderr
    return json.loads(p.stdout)


def views(row, x):
    signed = list(accumulate(map(int, row), initial=0))
    d = -min(signed)
    c = signed[-1]+d
    final = decline = x
    for n in map(int, row):
        final = max(0, final+n)
        if decline+n >= 0:
            decline += n

    def first(sums, opening):
        return next((i for i, bal in enumerate(sums) if bal+opening < 0), None)

    t = first(signed, x)
    u = first(signed, x+1)
    return dict(syntax=tuple(row), summary=(d,c),
                canonical=tuple(([f"-{d}"] if d else [])+([f"+{c}"] if c else [])),
                final=final, decline=decline, first=t, nextOpening=u,
                both=(t,u), afterWithdrawal=first(signed+[signed[-1]-1], x))


def verify_metric(metric, known, answer):
    grouped = list(zip(known, answer))
    k, j = Counter(known), Counter(grouped)
    exact = [prod(k[t] for t in known), prod(j[t] for t in grouped)]
    assert metric["ratio"] == exact
    assert metric["exactZero"] == (len(k) == len(j))
    bits = sum(n*log2(k[t]/n) for (t,_),n in j.items()) / len(known)
    assert isclose(metric["bits"], bits, abs_tol=1e-6), (metric, bits)


def check(rows, x):
    d = invoke(rows, x)
    assert (d["rows"],d["opening"]) == (len(rows),x)
    a = [views(row,x) for row in rows]
    b = [views(v["canonical"],x) for v in a]
    for key in ["syntax","summary","canonical"]:
        verify_metric(d["entropy"][key], [None]*len(a), [v[key] for v in a])
    for mode, keys in [("givenSummary",["syntax","final","decline","first","nextOpening","both","afterWithdrawal"]),
                       ("givenSummaryAndFirst",["nextOpening","afterWithdrawal"])]:
        known = [v["summary"] if mode=="givenSummary" else (v["summary"],v["first"]) for v in a]
        distinct = dict(zip([v["syntax"] for v in a], known))
        pairs = sum(i == j for i,j in combinations(distinct.values(),2))
        assert d["coverage"][mode] == dict(distinctInputs=len(distinct),
            collidingPairs=pairs, noDistinctCollision=(pairs == 0))
        for key in keys:
            m = d[mode][key]
            values = [v[key] for v in a]
            verify_metric(m,known,values)
            if m["exactZero"]:
                assert "conflict" not in m
            else:
                i,j = m["conflict"]
                assert known[i] == known[j] and values[i] != values[j]
    for key in ["final","decline","first","nextOpening","afterWithdrawal"]:
        w = d["rewriteWitness"][key]
        closed = d["rewriteClosed"][key]
        k = [v["summary"] for v in a+b]
        y = [v[key] for v in a+b]
        verify_metric(closed,k,y)
        assert closed["exactZero"] == (w is None)
        if w is not None:
            u,v = closed["conflict"]
            assert k[u] == k[v] and y[u] != y[v]
        i = next((i for i in range(len(a)) if a[i][key] != b[i][key]), None)
        if i is None:
            assert w is None
        else:
            assert w == dict(row=i, before=a[i][key], after=b[i][key],
                             replacement=list(a[i]["canonical"]))
    return d


def main():
    sparse = check([["+7","-5"],["+1"],["-3","+2"],["+1"]],0)
    assert sparse["coverage"]["givenSummary"]["noDistinctCollision"]
    assert sparse["givenSummary"]["syntax"]["exactZero"]
    four = json.loads((HERE/"histories.json").read_text())
    r = check(four,0)
    print("Equal-weight histories. Syntax, summary, first shortage at 0 and 1, both")
    print([r["entropy"]["syntax"]["bits"], r["entropy"]["summary"]["bits"]] +
          [r["givenSummary"][k]["bits"] for k in ["first","nextOpening","both"]])
    assert r["givenSummaryAndFirst"]["nextOpening"]["bits"] == 1
    one = check([["-1","-1"]],1)
    print("One row. Conditional bits", one["givenSummary"]["decline"]["bits"],
          "closed bits",one["rewriteClosed"]["decline"]["bits"],
          "rewrite witness", one["rewriteWitness"]["decline"])
    two = check([["-1","-1"],["-2"]],1)
    assert two["givenSummary"]["decline"]["bits"] == 1
    print("Adding the replacement to the sample exposes one bit")
    print("Rows, bits lost under decline, mean absolute rewrite error")
    for n in [2,4,8,16,32,64,128]:
        rows = [["-2"]]*(n-1) + [[f"+{n*n}", f"-{n*n+2}"]]
        r = check(rows,1)
        w = r["rewriteWitness"]["decline"]
        assert w["before"] - w["after"] == n*n
        print(n, r["givenSummary"]["decline"]["bits"], n)
    rng = random.Random(572)
    for _ in range(48):
        pool = [[f"{rng.randint(-4,4):+d}" for _ in range(rng.randrange(9))]
                for _ in range(12)]
        check(rng.choices(pool,k=rng.randrange(1,34)),rng.randrange(7))
    for rows in [[], [[]]*129, [["*2"]], [["+1"]*129]]:
        invoke(rows,0,True)
    print("PASS 48 seeded workload checks and 4 refusal controls")


if __name__ == "__main__":
    main()
