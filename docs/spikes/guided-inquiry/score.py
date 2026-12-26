#!/usr/bin/env python3
"""Replay five search orders on one frozen grammar.

A candidate is accepted at the first order position that matches every
training row. Held-out rows, the 9x9 grid, and the independent key are
audits. They do not reorder an arm. Re-expression is checked for equality
with a grammar point; it is not a sixth scored observation.
"""

from __future__ import annotations

TRAIN = (
    (1, 1, 0),
    (2, 3, 0),
    (3, 3, 1),
    (4, 2, 1),
    (6, 1, 0),
    (7, 3, 0),
    (8, 3, 1),
    (9, 4, 1),
    (8, 6, 0),
    (9, 1, 0),
)
KEYS = (
    (5, 1, 1),
    (1, 5, 1),
    (5, 5, 1),
    (5, 9, 1),
    (6, 9, 0),
    (7, 9, 1),
)
REPS = ("id", 0, 1, 2, 3, 4)
KS = (1, 2, 3, 4, 5, 6, 7, 8)
CHEAP_KS = (4, 3, 5, 2, 6, 1, 7, 8)


def truth(a: int, b: int) -> int:
    return int((a + 4) // 5 + (b + 4) // 5 == (a + b + 4) // 5)


def feat(rep, x: int) -> int:
    if rep == "id":
        return x
    return (x - rep) % 5


def predict(rep, k: int, a: int, b: int) -> int:
    return int(feat(rep, a) + feat(rep, b) >= k)


def name(cand) -> str:
    rep, k = cand
    if rep == "id":
        return f"id/k={k}"
    return f"t={rep}/k={k}"


def train_ok(cand) -> bool:
    return all(predict(*cand, a, b) == y for a, b, y in TRAIN)


def errors(cand, rows) -> int:
    return sum(predict(*cand, a, b) != y for a, b, y in rows)


def grid():
    return tuple((a, b, truth(a, b)) for a in range(1, 10) for b in range(1, 10))


def baseline():
    return [(rep, k) for rep in REPS for k in KS]


def cheap():
    return [(rep, k) for rep in REPS for k in CHEAP_KS]


def feature():
    head = [(1, k) for k in KS]
    return head + [c for c in baseline() if c not in head]


def complete():
    head = [(1, 4), (0, 6)]
    return head + [c for c in baseline() if c not in head]


def bad():
    order = (4, 3, "id", 0, 1, 2)
    return [(rep, k) for rep in order for k in KS]


def position(rep):
    return (rep - 1) % 5 + 1


def reexpr(a: int, b: int) -> int:
    return int((position(a) + position(b)) / 2 >= 3)


def first_consistent(order):
    for i, cand in enumerate(order, start=1):
        if train_ok(cand):
            return i, cand
    return None, None


def first_perfect(order, full):
    for i, cand in enumerate(order, start=1):
        if errors(cand, full) == 0:
            return i, cand
    return None, None


def audit(cand, full, held):
    return errors(cand, KEYS), errors(cand, full), errors(cand, held)


def main() -> None:
    full = grid()
    train_cells = {(a, b) for a, b, _ in TRAIN}
    held = tuple(row for row in full if (row[0], row[1]) not in train_cells)
    assert len(TRAIN) == 10
    assert len(full) == 81
    assert len(held) == 71
    assert all(truth(a, b) == y for a, b, y in TRAIN)
    assert all((a, b) not in train_cells for a, b, _ in KEYS)
    base = baseline()
    assert len(base) == 48
    assert len(set(base)) == 48

    arms = {
        "plain": base,
        "cheap": cheap(),
        "ai-feature": feature(),
        "ai-complete": complete(),
        "bad": bad(),
    }
    for label, order in arms.items():
        assert order == list(dict.fromkeys(order))
        assert set(order) == set(base)
        assert len(order) == 48

    consistent = [c for c in base if train_ok(c)]
    print(f"TRAIN_CONSISTENT {len(consistent)}")
    for cand in consistent:
        e6, e81, e71 = audit(cand, full, held)
        print(
            f"FIT {name(cand)} key6={e6} grid81={e81} held71={e71} train=0"
        )

    print("ARMS")
    stopped = {}
    for label, order in arms.items():
        work, cand = first_consistent(order)
        perfect_at, perfect = first_perfect(order, full)
        assert work is not None and cand is not None
        e6, e81, e71 = audit(cand, full, held)
        stopped[label] = (work, cand, e6, e81, e71, perfect_at, perfect)
        print(
            f"ARM {label} stop={work} adopted={name(cand)} "
            f"failed_before={work - 1} key6={e6} grid81={e81} held71={e71} "
            f"offline_perfect={perfect_at}:{name(perfect)}"
        )

    budgets = (1, 4, 13, 14, 30, 48)
    print("EQUAL_BUDGET")
    for budget in budgets:
        parts = []
        for label, order in arms.items():
            work, cand = first_consistent(order[:budget])
            if cand is None:
                parts.append(f"{label}=abstain")
            else:
                e6, e81, _ = audit(cand, full, held)
                parts.append(f"{label}={name(cand)}@key6:{e6}/grid:{e81}")
        print(f"B={budget} " + " ".join(parts))

    # Probes. None of these slices are search arms.
    mismatches = [
        (a, b)
        for a in range(1, 10)
        for b in range(1, 10)
        if reexpr(a, b) != predict(1, 4, a, b)
    ]
    print(f"PROBE reexpr_vs_t1_k4 mismatches={len(mismatches)}")

    false_fit = (0, 6)
    counters = [
        (a, b, predict(*false_fit, a, b), truth(a, b))
        for a in range(1, 10)
        for b in range(1, 10)
        if predict(*false_fit, a, b) != truth(a, b)
    ]
    print(f"PROBE false_fit_cells {len(counters)}")
    for a, b, got, want in counters[:8]:
        print(f"COUNTER t=0/k=6 a={a} b={b} pred={got} key={want}")
    key_rows = []
    for a, b, y in KEYS:
        key_rows.append(
            f"({a},{b}) key={y} t0k6={predict(0, 6, a, b)} t1k4={predict(1, 4, a, b)}"
        )
    print("PROBE key_rows " + " ".join(key_rows))

    identity_only = base[:8]
    id_work, id_cand = first_consistent(identity_only)
    print(
        f"CONTROL fewer_identity tested={len(identity_only)} "
        f"adopted={name(id_cand) if id_cand else 'abstain'}"
    )

    surgery = [c for c in base if c != false_fit]
    surg_work, surg_cand = first_consistent(surgery)
    print(
        f"CONTROL space_surgery removed=t=0/k=6 stop={surg_work} "
        f"adopted={name(surg_cand)} tag=invalid_transfer"
    )

    memory = {(a, b): y for a, b, y in TRAIN}

    def memorized(a: int, b: int) -> int:
        return memory.get((a, b), 0)

    mem_train = sum(memorized(a, b) != y for a, b, y in TRAIN)
    mem_key = sum(memorized(a, b) != y for a, b, y in KEYS)
    mem_held = sum(memorized(a, b) != y for a, b, y in held)
    print(
        f"CONTROL memorize train={mem_train} key6={mem_key} held71={mem_held} "
        f"tag=not_transfer"
    )

    oracle = sorted(base, key=lambda c: (errors(c, full), base.index(c)))
    or_work, or_cand = first_consistent(oracle)
    print(
        f"CONTROL oracle_key_order stop={or_work} adopted={name(or_cand)} "
        f"tag=leakage"
    )

    # Pinned results of this packet. A drift fails the replay.
    expect = {
        "plain": (14, (0, 6), 4, 17, 17, 20, (1, 4)),
        "cheap": (13, (0, 6), 4, 17, 17, 17, (1, 4)),
        "ai-feature": (4, (1, 4), 0, 0, 0, 4, (1, 4)),
        "ai-complete": (1, (1, 4), 0, 0, 0, 1, (1, 4)),
        "bad": (30, (0, 6), 4, 17, 17, 36, (1, 4)),
    }
    assert stopped == expect, stopped
    assert consistent == [(0, 6), (1, 4)]
    assert mismatches == []
    assert len(counters) == 17
    assert id_cand is None
    assert surg_cand == (1, 4) and surg_work == 19
    assert mem_train == 0 and mem_key == 5 and mem_held == 37
    assert or_work == 1 and or_cand == (1, 4)
    assert errors((1, 4), full) == 0
    print("ASSERTIONS ok")
    print(
        "SENSITIVITY stop_lessons_differ=1 "
        "guide_tests_to_true=1 plain_tests_to_false=14 "
        "plain_offline_tests_to_true=20 "
        "candidate_gap_if_search_continues_to_true=19 "
        "model_time_unmeasured=1"
    )


if __name__ == "__main__":
    main()
