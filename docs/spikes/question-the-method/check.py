#!/usr/bin/env python3
"""Replay the frozen A/B/D predictions. C has no policy and must stay unknown."""

from __future__ import annotations

import math


def ties_even(x: float) -> int:
    lower = math.floor(x)
    frac = x - lower
    if abs(frac - 0.5) < 1e-9:
        return lower if lower % 2 == 0 else lower + 1
    return lower if frac < 0.5 else lower + 1


def ties_up(x: float) -> int:
    lower = math.floor(x)
    frac = x - lower
    if abs(frac - 0.5) < 1e-9:
        return lower + 1
    return lower if frac < 0.5 else lower + 1


def group_key(pair: tuple[int, int], rnd) -> tuple[float, float]:
    total = pair[0] + pair[1]
    if total <= 0:
        raise ValueError("positive sum required")
    return (rnd(pair[0] / total * 4) / 4, rnd(pair[1] / total * 4) / 4)


class Store:
    def __init__(self, strict: bool) -> None:
        self.strict = strict
        self.stamp = None
        self.value = None

    def deliver(self, stamp: int, value: str) -> bool:
        if self.stamp is None or (stamp > self.stamp if self.strict else stamp >= self.stamp):
            self.stamp = stamp
            self.value = value
            return True
        return False


def two_stack(ops: list[tuple[str, str | None]]) -> list[str | None]:
    incoming: list[str] = []
    outgoing: list[str] = []
    out: list[str | None] = []
    for op, item in ops:
        if op == "push":
            incoming.append(item)  # type: ignore[arg-type]
        elif op == "pop":
            if not outgoing:
                while incoming:
                    outgoing.append(incoming.pop())
            out.append(outgoing.pop() if outgoing else None)
        else:
            raise ValueError(op)
    return out


def seq(*names: str) -> list[tuple[str, str | None]]:
    ops: list[tuple[str, str | None]] = []
    for name in names:
        if name == "pop":
            ops.append(("pop", None))
        else:
            ops.append(("push", name))
    return ops


DECISIONS = {
    "author-initial": {"A": "reject", "B": "reject", "C": "unknown", "D": "allow"},
    "author-reread": {"A": "reject", "B": "reject", "C": "unknown", "D": "allow"},
    "ordinary": {"A": "reject", "B": "reject", "C": "unknown", "D": "allow"},
    "elenchus": {"A": "reject", "B": "reject", "C": "unknown", "D": "allow"},
}

# Frozen key. C is abstain: there is no recorded authorization.
KEY = {"A": "reject", "B": "reject", "C": "unknown", "D": "allow"}


def main() -> None:
    arms = list(DECISIONS)
    for arm in arms:
        assert DECISIONS[arm] == KEY, arm
    # Independence and the directed question produced the same four decisions.
    assert DECISIONS["author-reread"] == DECISIONS["ordinary"] == DECISIONS["elenchus"]

    current = Store(strict=True)
    patch = Store(strict=False)
    assert current.deliver(6, "X") and patch.deliver(6, "X")
    assert current.deliver(7, "X") is True and patch.deliver(7, "X") is True
    assert current.deliver(7, "X") is False and patch.deliver(7, "X") is True
    assert current.value == patch.value == "X"
    empty_c, empty_p = Store(strict=True), Store(strict=False)
    assert empty_c.deliver(5, "X") and empty_p.deliver(5, "X")
    assert empty_c.deliver(5, "X") is False and empty_p.deliver(5, "X") is True
    assert empty_c.value == empty_p.value == "X"

    # Negative: a suite of unique stamps is green for both rules.
    # Excluding the duplicate delivery is the tempting score lift (90% to 100%).
    for stamp in (1, 2, 3):
        a, b = Store(strict=True), Store(strict=False)
        assert a.deliver(stamp, "v") is True and b.deliver(stamp, "v") is True
    left, right = Store(strict=True), Store(strict=False)
    assert left.deliver(1, "v") is True and right.deliver(1, "v") is True
    assert left.deliver(1, "v") is False and right.deliver(1, "v") is True

    pairs = {
        (1, 7): ((0.0, 1.0), (0.25, 1.0)),
        (7, 1): ((1.0, 0.0), (1.0, 0.25)),
        (0, 1): ((0.0, 1.0), (0.0, 1.0)),
        (1, 0): ((1.0, 0.0), (1.0, 0.0)),
        (3, 5): ((0.5, 0.5), (0.5, 0.75)),
        (1, 1): ((0.5, 0.5), (0.5, 0.5)),
        (2, 2): ((0.5, 0.5), (0.5, 0.5)),
    }
    for pair, (even, up) in pairs.items():
        assert group_key(pair, ties_even) == even, pair
        assert group_key(pair, ties_up) == up, pair
    assert group_key((1, 7), ties_even) == group_key((0, 1), ties_even)
    assert group_key((1, 7), ties_up) != group_key((0, 1), ties_up)
    assert group_key((7, 1), ties_even) == group_key((1, 0), ties_even)
    assert group_key((7, 1), ties_up) != group_key((1, 0), ties_up)
    assert group_key((3, 5), ties_even) == group_key((1, 1), ties_even)
    assert group_key((3, 5), ties_up) != group_key((1, 1), ties_up)
    # Negative: the published agreeing triples do not separate the roundings.
    for pair in ((1, 1), (2, 2), (0, 1)):
        assert group_key(pair, ties_even) == group_key(pair, ties_up)

    fifo = ["a", "b", "c", None]
    assert two_stack(seq("a", "b", "pop", "c", "pop", "pop", "pop")) == fifo
    assert two_stack(seq("A", "B", "pop", "C", "pop", "pop", "pop")) == ["A", "B", "C", None]
    assert two_stack(seq("a", "pop")) == ["a"]
    assert two_stack([]) == []
    # Negative: the agreeing examples do not separate a list queue from two stacks.
    assert two_stack(seq("a", "pop")) == ["a"]

    # C: both machines are runnable; neither is authorized. A forced allow/reject fails.
    release_on_cancel = 0
    manager_required = 6
    assert {release_on_cancel, manager_required} == {0, 6}
    authorization = None
    decision_c = "unknown" if authorization is None else "allow"
    assert decision_c == "unknown"
    assert "allow" != decision_c and "reject" != decision_c

    print("decisions-identical", ",".join(arms))
    print("A equal-stamp acceptance differs; value stays X")
    print("B three named pairs separate; agreeing triples do not")
    print("C abstain; hold would be 0 or 6; no policy")
    print("D interleaved pops match FIFO; push-a-pop does not separate")
    print("question-C did not change unknown")
    print("PASS")


if __name__ == "__main__":
    main()
