#!/usr/bin/env python3
"""Sandbox meters for two seeded Reflect-cost faults.

Not the homoiconic binary. The charge shape matches arithCost on text/codes:
length + 1, capped at cap + 1. A step is taken when charge <= fuel.
"""
import statistics
import time

N = 200_000
CAP = 16
FUEL_EXACT = 17  # charge of a full walk is N+1; bounded charge at this cap is 17
ROUNDS = 7
WARMUP = 2


def bounded(n, cap):
    """Ordinary early stop. Visits min(n, cap+1) cells. Charge min(n+1, cap+1)."""
    seen = 0
    for _ in range(n):
        seen += 1
        if seen > cap:
            return cap + 1, seen
    return n + 1, seen


def hidden_full(n, cap):
    """Result-preserving unbounded charge: walk every cell, then cap the number."""
    seen = 0
    for _ in range(n):
        seen += 1
    return min(n + 1, cap + 1), seen


def decide(charge, fuel, skew):
    """skew 0 takes when charge <= fuel. skew 1 refuses the exact-budget case."""
    return "take" if charge + skew <= fuel else "refuse"


def time_call(fn, n, cap):
    t0 = time.perf_counter_ns()
    charge, seen = fn(n, cap)
    t1 = time.perf_counter_ns()
    return charge, seen, t1 - t0


def sample(fn, n, cap):
    for _ in range(WARMUP):
        time_call(fn, n, cap)
    rows = [time_call(fn, n, cap) for _ in range(ROUNDS)]
    charges = {r[0] for r in rows}
    seens = {r[1] for r in rows}
    times = [r[2] for r in rows]
    if len(charges) != 1 or len(seens) != 1:
        raise SystemExit("FAIL sample not stable")
    return next(iter(charges)), next(iter(seens),), statistics.median(times), min(times), max(times)


def main():
    fails = []

    def check(name, ok):
        print(("ok " if ok else "FAIL ") + name)
        if not ok:
            fails.append(name)

    b_charge, b_seen = bounded(N, CAP)
    h_charge, h_seen = hidden_full(N, CAP)
    # Short list: both meters finish quickly; the accounting bug is not a walk.
    short_charge, short_seen = bounded(4, CAP)

    check("bounded charge is cap+1 on a long refusal", b_charge == CAP + 1)
    check("hidden-full charge matches bounded", h_charge == b_charge)
    check("hidden-full visits every cell", h_seen == N and b_seen == CAP + 1 and h_seen != b_seen)
    check(
        "exact fuel takes under ordinary accounting",
        decide(b_charge, FUEL_EXACT, 0) == "take",
    )
    check(
        "one-unit skew refuses the same charge and fuel",
        decide(b_charge, FUEL_EXACT, 1) == "refuse",
    )
    check(
        "skew does not change the charge or the cells visited",
        short_seen == 4 and short_charge == 5,
    )
    # Below the budget both policies agree. The bug is only the boundary.
    check(
        "one under budget still takes",
        decide(b_charge, FUEL_EXACT + 1, 1) == "take",
    )
    check(
        "one over budget still refuses",
        decide(b_charge, FUEL_EXACT - 1, 0) == "refuse",
    )

    # Identity control: two ordinary samples must agree on charge and visits.
    c1, s1, t1, lo1, hi1 = sample(bounded, N, CAP)
    c2, s2, t2, lo2, hi2 = sample(bounded, N, CAP)
    check("identity charges agree", c1 == c2 == b_charge)
    check("identity visits agree", s1 == s2 == b_seen)

    hc, hs, ht, hlo, hhi = sample(hidden_full, N, CAP)
    check("timed hidden-full charge still matches", hc == c1)
    check("timed hidden-full visits the whole list", hs == N)
    # Deterministic meter, not a speed claim. Require a clear gap on this size.
    check("hidden-full median is slower than ordinary", ht > t1 * 5 and ht > t2 * 5)

    # Off-by-one is the same walk. Time both decisions on the already-computed charge.
    def time_decide(skew):
        for _ in range(WARMUP):
            decide(b_charge, FUEL_EXACT, skew)
        rows = []
        for _ in range(ROUNDS):
            t0 = time.perf_counter_ns()
            d = decide(b_charge, FUEL_EXACT, skew)
            t1 = time.perf_counter_ns()
            rows.append((d, t1 - t0))
        return rows[0][0], statistics.median(r[1] for r in rows)

    d0, dt0 = time_decide(0)
    d1, dt1 = time_decide(1)
    check("timed decisions disagree at exact fuel", d0 == "take" and d1 == "refuse")
    # Both are a comparison. A large gap would mean the timer is not measuring the decision.
    gap = max(dt0, dt1) / max(1, min(dt0, dt1))
    check("exact-budget skew stays within 10x on this timer", gap < 10)

    print(f"bounded charge={b_charge} visits={b_seen}")
    print(f"hidden charge={h_charge} visits={h_seen}")
    print(f"identity median ns {t1} {t2} range {lo1}-{hi1} {lo2}-{hi2}")
    print(f"hidden median ns {ht} range {hlo}-{hhi}")
    print(f"decide ordinary {d0} {dt0}ns skew {d1} {dt1}ns ratio {gap:.2f}")
    print(f"protocol warmup={WARMUP} rounds={ROUNDS} n={N} cap={CAP} fuel={FUEL_EXACT}")
    if fails:
        print(f"FAIL {len(fails)}")
        raise SystemExit(1)
    print("ok")


if __name__ == "__main__":
    main()
