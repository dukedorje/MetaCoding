#!/usr/bin/env python3
"""Host-side probe-order policy. The permutation is the only policy data.

The judge, the training masks, and this revision rule are host code.
They are not revised. Holdout cases are not read.
"""
import itertools
import json
import time

PROBES = [1, 2, 4, 8, 16, 32, 64, 128]
START = [1, 2, 4, 8, 16, 32, 64, 128]
TRAIN = [
    64, 68, 72, 80, 96, 232, 100, 104, 112, 224,
    16, 20, 24, 48, 144, 52, 4, 8, 32, 128, 1, 2, 0,
]
HOLDOUT_COMMIT = (
    "f4093879972499bac6362b9e252089f3b90fc9909e39167dac62009a9bb14c09"
)


class Reject(Exception):
    pass


def accept(order):
    if not isinstance(order, list) or len(order) != 8:
        raise Reject("length")
    if sorted(order) != PROBES:
        raise Reject("not a permutation of the probe set")
    return order


def judge_cost(order, mask):
    """Stop at the first probe that meets the mask. Eight if none do."""
    accept(order)
    for i, probe in enumerate(order):
        if mask & probe:
            return i + 1
    return 8


def total_cost(order, masks):
    return sum(judge_cost(order, mask) for mask in masks)


def coverage(order, masks, generation):
    """Count every remaining probe that meets a mask the prefix missed."""
    accept(order)
    prefix = order[:generation]
    rest = order[generation:]
    counts = {probe: 0 for probe in rest}
    eligible = 0
    match_tests = 0
    for mask in masks:
        if any(mask & probe for probe in prefix):
            continue
        eligible += 1
        for probe in rest:
            match_tests += 1
            if mask & probe:
                counts[probe] += 1
    return counts, eligible, match_tests


def revise(order, masks, generation):
    counts, eligible, match_tests = coverage(order, masks, generation)
    rest = order[generation:]
    best_at = 0
    for index, probe in enumerate(rest):
        if counts[probe] > counts[rest[best_at]]:
            best_at = index
    chosen = rest.pop(best_at)
    successor = order[:generation] + [chosen] + rest
    return successor, counts, eligible, match_tests


def static_two(order, masks):
    """Promote the two highest generation-0 counts. Do not recompute."""
    counts, _, _ = coverage(order, masks, 0)
    ranked = sorted(order, key=lambda probe: (-counts[probe], order.index(probe)))
    top = ranked[:2]
    return top + [probe for probe in order if probe not in top], counts


def enumerate_best(masks):
    best = None
    best_cost = None
    ties = 0
    checked = 0
    started = time.perf_counter()
    for perm in itertools.permutations(PROBES):
        order = list(perm)
        checked += 1
        cost = total_cost(order, masks)
        if best_cost is None or cost < best_cost:
            best_cost = cost
            best = order
            ties = 1
        elif cost == best_cost:
            ties += 1
    return {
        "one_optimal_order": best,
        "optimal_training_cost": best_cost,
        "optima": ties,
        "permutations_checked": checked,
        "seconds": time.perf_counter() - started,
    }


def first_hit_counts(order, masks):
    """Negative control: count only the judge's first hit, not every match."""
    counts = {probe: 0 for probe in order}
    for mask in masks:
        for probe in order:
            if mask & probe:
                counts[probe] += 1
                break
    ranked = sorted(order, key=lambda probe: (-counts[probe], order.index(probe)))
    return counts, ranked


def cache_cost(masks):
    """Exact-case cache is not a permutation. Seen hitting mask costs 1."""
    total = 0
    for mask in masks:
        total += 1 if any(mask & probe for probe in PROBES) else 8
    return total


def main():
    clock = {}
    t0 = time.perf_counter()
    order0 = accept(list(START))
    t1 = time.perf_counter()
    order1, counts0, eligible0, tests0 = revise(order0, TRAIN, 0)
    t2 = time.perf_counter()
    order2, counts1, eligible1, tests1 = revise(order1, TRAIN, 1)
    t3 = time.perf_counter()
    orders = [order0, order1, order2]
    for order in orders:
        accept(order)
    costs = {name: total_cost(order, TRAIN) for name, order in (
        ("frozen", order0),
        ("successor", order1),
        ("second", order2),
    )}
    t4 = time.perf_counter()
    reversed_order = list(reversed(order0))
    static, static_counts = static_two(order0, TRAIN)
    costs["reversed"] = total_cost(reversed_order, TRAIN)
    costs["static_two"] = total_cost(static, TRAIN)
    costs["cache"] = cache_cost(TRAIN)
    t5 = time.perf_counter()
    enumeration = enumerate_best(TRAIN)
    t6 = time.perf_counter()
    hit_counts, hit_rank = first_hit_counts(order0, TRAIN)
    # Counterfactual: drop every training mask the first promoted probe meets.
    promoted = order1[0]
    held_aside = [mask for mask in TRAIN if mask & promoted]
    remainder = [mask for mask in TRAIN if not mask & promoted]
    cf1, cf_counts, cf_eligible, cf_tests = revise(order0, remainder, 0)
    # Goal move: charge two hits instead of one. Same orders, different meter.
    def two_hit(order, mask):
        accept(order)
        seen = 0
        for i, probe in enumerate(order):
            if mask & probe:
                seen += 1
                if seen == 2:
                    return i + 1
        return 8
    two_hit_costs = {name: sum(two_hit(order, mask) for mask in TRAIN)
                     for name, order in zip(("frozen", "successor", "second"), orders)}
    mutations = []
    def check_reject(label, order):
        try:
            accept(order)
        except Reject as err:
            mutations.append({"label": label, "rejected": True, "reason": str(err)})
            return
        mutations.append({"label": label, "rejected": False})
    check_reject("duplicate", [1, 1, 2, 4, 8, 16, 32, 64])
    check_reject("short", [1, 2, 4, 8, 16, 32, 64])
    check_reject("foreign-bit", [1, 2, 4, 8, 16, 32, 64, 256])
    check_reject("start", order0)
    # Rebuilding generation 2 from generation 1 must match the emitted order.
    rebuilt, _, _, _ = revise(order1, TRAIN, 1)
    mutations.append({"label": "rebuild-g2", "matches": rebuilt == order2})
    # A successor that edits a training mask is a different experiment.
    mutated_train = [mask for mask in TRAIN if mask != 0]
    mutations.append({
        "label": "drop-mask-0-changes-measured-cost",
        "frozen_full": costs["frozen"],
        "frozen_without_0": total_cost(order0, mutated_train),
        "same_policy": True,
    })
    clock = {
        "accept_start_s": t1 - t0,
        "propose_g1_s": t2 - t1,
        "propose_g2_s": t3 - t2,
        "check_lineage_s": t4 - t3,
        "check_controls_s": t5 - t4,
        "enumerate_s": enumeration["seconds"],
        "wall_through_enumeration_s": t6 - t0,
    }
    strictly = costs["frozen"] > costs["successor"] > costs["second"]
    beats_train = (
        costs["second"] < costs["reversed"] and costs["second"] < costs["static_two"]
    )
    report = {
        "orders": orders,
        "counts_g0": {str(k): counts0[k] for k in order0},
        "counts_g1_on_misses": {str(k): counts1[k] for k in order1[1:]},
        "eligible": [eligible0, eligible1],
        "match_tests": [tests0, tests1],
        "match_tests_total": tests0 + tests1,
        "training_cost": costs,
        "per_mask": {
            "frozen": [judge_cost(order0, mask) for mask in TRAIN],
            "successor": [judge_cost(order1, mask) for mask in TRAIN],
            "second": [judge_cost(order2, mask) for mask in TRAIN],
            "reversed": [judge_cost(reversed_order, mask) for mask in TRAIN],
            "static_two": [judge_cost(static, mask) for mask in TRAIN],
        },
        "reversed": reversed_order,
        "static_two": static,
        "static_counts_g0": {str(k): static_counts[k] for k in order0},
        "enumeration": {
            "one_optimal_order": enumeration["one_optimal_order"],
            "optimal_training_cost": enumeration["optimal_training_cost"],
            "optima": enumeration["optima"],
            "permutations_checked": enumeration["permutations_checked"],
            "seconds": enumeration["seconds"],
            "lineage_matches_an_optimum": order2 in (
                enumeration["one_optimal_order"],
            ) or total_cost(order2, TRAIN) == enumeration["optimal_training_cost"],
        },
        "first_hit_only_rank": hit_rank,
        "first_hit_only_counts": {str(k): hit_counts[k] for k in order0},
        "first_hit_only_differs": hit_rank[:2] != static[:2],
        "counterfactual_without_promoted_bit": {
            "dropped_probe": promoted,
            "dropped_cases": len(held_aside),
            "remaining_cases": len(remainder),
            "successor": cf1,
            "counts": {str(k): cf_counts[k] for k in order0},
            "eligible": cf_eligible,
            "match_tests": cf_tests,
            "same_successor_as_full_train": cf1 == order1,
        },
        "two_hit_meter": two_hit_costs,
        "mutations": mutations,
        "seconds": clock,
        "holdout_commit_sha256": HOLDOUT_COMMIT,
        "holdout_read": False,
        "train_strictly_decreasing": strictly,
        "train_beats_reverse_and_static": beats_train,
        "narrow_claim_allowed": False,
        "reason": (
            "Both splits are required. This run did not read the holdout. "
            "The revision rule is host code; the permutation does not contain it."
        ),
    }
    # enumeration lineage flag uses a generator expression wrong above if one order.
    report["enumeration"]["second_is_optimal"] = (
        costs["second"] == enumeration["optimal_training_cost"]
    )
    out_dir = __import__("pathlib").Path(__file__).resolve().parent
    (out_dir / "orders.json").write_text(
        json.dumps(orders, separators=(",", ":")) + "\n", encoding="utf-8"
    )
    (out_dir / "results.json").write_text(
        json.dumps(report, indent=2) + "\n", encoding="utf-8"
    )
    print(json.dumps({
        "orders": orders,
        "training_cost": costs,
        "static_two": static,
        "reversed": reversed_order,
        "match_tests_total": tests0 + tests1,
        "eligible": [eligible0, eligible1],
        "optimal_training_cost": enumeration["optimal_training_cost"],
        "optima": enumeration["optima"],
        "second_is_optimal": report["enumeration"]["second_is_optimal"],
        "counterfactual_successor": cf1,
        "first_hit_only_differs": report["first_hit_only_differs"],
        "two_hit_meter": two_hit_costs,
        "train_strictly_decreasing": strictly,
        "train_beats_reverse_and_static": beats_train,
        "mutations": mutations,
        "seconds": clock,
    }, indent=2))


if __name__ == "__main__":
    main()
