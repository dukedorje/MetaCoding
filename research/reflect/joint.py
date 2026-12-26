"""Independent finite check. Score all update/merge pairs before committing to either."""
from itertools import product
import operator

GUARDS = dict(lt=operator.lt, le=operator.le, gt=operator.gt, ge=operator.ge)


def scan(ops, rule):
    bal = mem = 0
    rows = []
    guard, yes, no = rule
    for i, op in enumerate(ops, 1):
        bal += op
        emit = GUARDS[guard](bal, mem)
        if emit:
            rows.append((max(0, -bal), i))
        mem = dict(old=mem, next=bal, zero=0)[yes if emit else no]
    return rows


def join(a, b, total, size, rule):
    shift, index, anchor, guard = rule
    threshold = dict(zero=0, total=total, last=-a[-1][0] if a else 0)[anchor]
    rows = a.copy()
    for d, j in b:
        t = (d, d+total, total-d, d-total)[shift]
        pos = (j, size, max(0,size-j), max(0,j-size), j+size)[index]
        if GUARDS[guard](-t, threshold):
            rows.append((max(0,t), pos))
    return rows


def check(data, first):
    ops = data["training"]
    openings = data["openings"]
    # Signed replay uses one-based positions. Untrusted merge rules may
    # emit a bogus position zero, which must differ from no shortage.
    targets = [[first(xs, x) or None for x in openings] for xs in ops]

    def answers(rows):
        return [next((j for d,j in rows if d > x), None) for x in openings]

    wrong = join([], [(1, 1)], 1, 1, (0, 2, "zero", "lt"))
    assert answers(wrong)[0] == 0 and answers([])[0] is None
    registers = ["old", "next", "zero"]
    updates = list(product(GUARDS, registers, registers))
    merges = list(product(range(4), range(5), ["zero","total","last"], GUARDS))
    fits = []
    for u in updates:
        scans = [scan(xs,u) for xs in ops]
        if list(map(answers,scans)) != targets:
            continue
        tasks = [(scan(xs[:i],u), scan(xs[i:],u), sum(xs[:i]), i, truth, rows)
                 for xs,truth,rows in zip(ops,targets,scans) for i in range(len(xs)+1)]
        for m in merges:
            merged = [join(a,b,t,i,m) for a,b,t,i,_,_ in tasks]
            if all(answers(z) == t[4] for z,t in zip(merged,tasks)):
                cost = sum(map(len, scans)) + sum(map(len, merged))
                stable = all(z == t[5] for z,t in zip(merged,tasks))
                fits.append((cost,stable,u,m))
    best = min(r[0] for r in fits)
    winners = [r for r in fits if r[0] == best]
    assert (best,True,("lt","next","old"),(3,4,"last","lt")) in winners
    print("Joint search", len(updates)*len(merges), "pairs,", len(fits), "answer fits,",
          sum(r[1] for r in fits), "also match their own unbroken scans,",
          len(winners), "minimum-cost pairs at", best, "rows")
    return fits, winners
