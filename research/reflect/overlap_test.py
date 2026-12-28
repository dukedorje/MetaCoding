"""Independent oracle for overlap, projection/rejoin and witnessed leaks."""
from collections import Counter
from itertools import combinations, product
from math import prod, log2, isclose
from pathlib import Path
import json
import random
import subprocess
import sys

HERE = Path(__file__).resolve().parent


def capture(mode):
    return json.loads(subprocess.check_output(["bun", str(HERE/"register.ts"), mode],
                                              text=True, timeout=30))


def run(rows, reject=False):
    p = subprocess.run([sys.argv[1], "overlap"], input=json.dumps(rows),
                       capture_output=True, text=True, timeout=20)
    if reject:
        assert p.returncode == 1 and not p.stdout, p
        return
    assert p.returncode == 0, p.stderr
    return json.loads(p.stdout)


keys = dict(c="context", a="left", b="right", q="answer")


def project(row, fields):
    return tuple(row[keys[k]] for k in fields)


def verify(rows):
    result = run(rows)
    by_id = {r["id"]:r for r in rows}
    n = len(rows)
    assert n == result["rows"] == len(by_id)

    def counts(fields):
        return Counter(project(r, fields) for r in rows)

    def mass(fields):
        return prod(k**k for k in counts(fields).values())

    # Compute bits independently by entropy differences on histograms.
    def entropy(fields):
        return sum(k/n * log2(n/k) for k in counts(fields).values())

    def check(name, num, den, bits):
        m = result[name]
        assert m["ratio"] == [num, den], name
        assert m["exactZero"] == (num == den)
        assert isclose(m["bits"], bits, abs_tol=1e-6), name

    for name, retained, target in [
            ("left","","a"), ("right","","b"),
            ("leftGivenContext","c","a"), ("rightGivenContext","c","b"),
            ("leftGivenContextAndRight","cb","a"), ("rightGivenContextAndLeft","ca","b"),
            ("answerGivenContext","c","q"), ("answerGivenContextAndLeft","ca","q"),
            ("answerGivenContextAndRight","cb","q"), ("answerGivenAll","cab","q")]:
        check(name, mass(retained), mass(retained+target), entropy(retained+target)-entropy(retained))
        m = result[name]
        if "matchingPairs" not in m:
            assert name in ["left","right","leftGivenContext","rightGivenContext"]
            continue
        pairs = [(x,y) for x,y in combinations(rows,2) if project(x,retained)==project(y,retained)]
        assert m["matchingPairs"] == len(pairs)
        assert (m["conflict"] is None) == m["exactZero"]
        assert m["status"] == ("no-matched-pairs" if not pairs else
                               "conflict" if m["conflict"] else "agrees-on-matches")
        if m["conflict"]:
            x,y = [by_id[i] for i in m["conflict"]]
            assert (x,y) in pairs and project(x,target) != project(y,target)

    for name, c, x, y in [("shared","","a","b"), ("sharedGivenContext","c","a","b"),
                           ("leftContribution","cb","q","a"), ("rightContribution","ca","q","b")]:
        check(name, mass(c)*mass(c+x+y), mass(c+x)*mass(c+y),
              entropy(c+x)+entropy(c+y)-entropy(c+x+y)-entropy(c))

    j = result["joinOnContext"]
    actual = set(counts("cab"))
    joined = {(c,a,b) for c,a in counts("ca") for d,b in counts("cb") if c==d}
    assert j["observedTriples"] == len(actual) and j["joinedTriples"] == len(joined)
    assert j["extraLeftLabels"] == len(actual)-len(counts("cb"))
    assert j["extraRightLabels"] == len(actual)-len(counts("ca"))
    assert result["contexts"] == len(counts("c"))
    assert (j["missingExample"] is None) == (actual == joined)
    if result["sharedGivenContext"]["exactZero"]:
        assert actual == joined
    if actual != joined:
        missing = j["missingExample"]
        x,y = [by_id[i] for i in missing["from"]]
        z = project(missing, "cab")
        assert z in joined-actual and z == (x["context"],x["left"],y["right"])
        assert x["context"] == y["context"]
    return result


def grid(points):
    return [dict(id=str(i),context=str(c),left=str(a),right=str(b),answer=str(q))
            for i,(c,a,b,q) in enumerate(points)]


def main():
    for mode in ["base","challenge","physical","clock","clock-check"]:
        rows = capture(mode)
        d = verify(rows)
        full = d["answerGivenAll"]
        print(mode, len(rows), "rows, raw/conditioned shared bits", d["shared"]["bits"],
              d["sharedGivenContext"]["bits"], "unresolved answer bits", full["bits"],
              "matched pairs", full["matchingPairs"], "conflict", full["conflict"],
              "triples observed/joined",d["joinOnContext"]["observedTriples"],
              d["joinOnContext"]["joinedTriples"])
        assert d["joinOnContext"]["missingExample"]
        if mode == "base":
            assert d["rightContribution"]["bits"] == 0.5 and full["exactZero"]
            assert d["joinOnContext"]["joinedTriples"] == 6
        elif mode == "challenge":
            assert full["conflict"] == ["A@20:0:a","A@12:0:a"]
        elif mode == "physical":
            assert full["conflict"] == ["A@15:0:a","A@15:0:z"]
        elif mode == "clock":
            assert full["exactZero"] and full["matchingPairs"] == 0
        else:
            assert full["status"] == "agrees-on-matches" and full["matchingPairs"] == 2
            by_id = verify([dict(r,right=r["id"]) for r in rows])
            assert by_id["answerGivenAll"]["status"] == "no-matched-pairs"
    w = capture("witness")
    assert w["ordinary"]["visible"] == w["skipped"]["visible"] == "A"
    assert w["ordinary"]["final"] == "A" and w["skipped"]["final"] == "C"
    print("Skip same-value update, final state",w["ordinary"]["final"],"->",w["skipped"]["final"])

    confound = verify(grid([(x,x,x,x) for x in [0,1,0,1]]))
    assert confound["shared"]["bits"] == 1 and confound["sharedGivenContext"]["exactZero"]
    assert confound["joinOnContext"]["contextsWhereBothVary"] == 0
    xor = grid([(0,x,y,x^y) for x,y in product(range(2),repeat=2)])
    synergy = verify(xor)
    for side in ["Left","Right"]:
        assert synergy["answerGivenContextAnd"+side]["bits"] == 1
        assert synergy[side.lower()+"Contribution"]["bits"] == 1
    assert synergy["shared"]["exactZero"] and synergy["answerGivenAll"]["exactZero"]
    skew = verify(grid([(0,x,y,x^y) for x,y in product(range(2),repeat=2)] + [(0,0,0,0)]*9))
    assert not skew["shared"]["exactZero"] and skew["joinOnContext"]["missingExample"] is None
    hidden = verify(grid([(0,0,0,0),(0,0,0,1)]))
    assert hidden["rightContribution"]["exactZero"] and hidden["answerGivenAll"]["bits"] == 1

    rng = random.Random(2901)
    for _ in range(36):
        verify(grid([tuple(rng.randrange(k) for k in (3,4,5,2))
                     for _ in range(rng.randint(1,25))]))
    verify(grid([(0,0,0,0)]*128))
    for invalid in [[],xor*2,grid([(0,0,0,0)]*129),[dict(xor[0],left=" ")],
                    [dict(xor[0],right=None)],[dict(xor[0],answer=True)],[{}]]:
        run(invalid, reject=True)
    print("PASS context, interaction, skew, hidden answer, 36 seeded samples, maximum size and 7 refusals")


if __name__ == "__main__":
    main()
