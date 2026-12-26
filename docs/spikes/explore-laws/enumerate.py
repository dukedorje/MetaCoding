#!/usr/bin/env python3
"""Exhaustive typed-term enumerator for ordered winner operators.

Fallback for QuickSpec: no GHC was available in this spike (see finding.md).
This is not QuickSpec. It enumerates well-typed terms over a finite rank
carrier and keeps equations that hold for every environment. A named law is
accepted only when the two sides match everywhere, and rejected with one
concrete counterexample otherwise.

Carrier: ranks {0,1,2,3}. 0 is the least rank.
Operators:
  max, min                         — order winners
  left(x, y) = x                   — biased choice (always the left argument)
  right(x, y) = y                  — the other projection (negative control twin)
"""

from __future__ import annotations

import itertools
import json
import sys
from dataclasses import dataclass

RANKS = (0, 1, 2, 3)
VARS = ("x", "y", "z")
OPS = {
    "max": lambda a, b: a if a >= b else b,
    "min": lambda a, b: a if a <= b else b,
    "left": lambda a, b: a,
    "right": lambda a, b: b,
}


@dataclass(frozen=True)
class Term:
    kind: str  # "var" | "const" | "app"
    name: str
    left: "Term | None" = None
    right: "Term | None" = None

    def size(self) -> int:
        if self.kind != "app":
            return 1
        assert self.left and self.right
        return 1 + self.left.size() + self.right.size()

    def variables(self) -> frozenset[str]:
        if self.kind == "var":
            return frozenset({self.name})
        if self.kind == "const":
            return frozenset()
        assert self.left and self.right
        return self.left.variables() | self.right.variables()

    def eval(self, env: dict[str, int]) -> int:
        if self.kind == "var":
            return env[self.name]
        if self.kind == "const":
            return int(self.name)
        assert self.left and self.right
        return OPS[self.name](self.left.eval(env), self.right.eval(env))

    def pretty(self) -> str:
        if self.kind != "app":
            return self.name
        assert self.left and self.right
        return f"{self.name}({self.left.pretty()},{self.right.pretty()})"


def var(name: str) -> Term:
    return Term("var", name)


def const(n: int) -> Term:
    return Term("const", str(n))


def app(op: str, left: Term, right: Term) -> Term:
    return Term("app", op, left, right)


def enumerate_terms(max_size: int, ops: tuple[str, ...], with_zero: bool) -> list[Term]:
    """All terms of size <= max_size. Size counts every symbol."""
    by_size: dict[int, list[Term]] = {1: [var(v) for v in VARS]}
    if with_zero:
        by_size[1].append(const(0))
    for size in range(3, max_size + 1):
        found: list[Term] = []
        for op in ops:
            for left_size in range(1, size - 1):
                right_size = size - 1 - left_size
                if right_size < 1:
                    continue
                for left in by_size.get(left_size, []):
                    for right in by_size.get(right_size, []):
                        found.append(app(op, left, right))
        by_size[size] = found
    out: list[Term] = []
    for size in range(1, max_size + 1):
        out.extend(by_size.get(size, []))
    return out


def environments(names: frozenset[str]) -> list[dict[str, int]]:
    ordered = [v for v in VARS if v in names]
    return [dict(zip(ordered, values)) for values in itertools.product(RANKS, repeat=len(ordered))]


def distinguish(a: Term, b: Term) -> dict[str, int] | None:
    names = a.variables() | b.variables()
    for env in environments(names):
        if a.eval(env) != b.eval(env):
            return env
    return None


def check_law(label: str, a: Term, b: Term) -> dict:
    counter = distinguish(a, b)
    return {
        "law": label,
        "lhs": a.pretty(),
        "rhs": b.pretty(),
        "holds": counter is None,
        "counterexample": counter,
    }


NAMED = [
    ("max commutative", app("max", var("x"), var("y")), app("max", var("y"), var("x"))),
    ("max associative", app("max", app("max", var("x"), var("y")), var("z")), app("max", var("x"), app("max", var("y"), var("z")))),
    ("max idempotent", app("max", var("x"), var("x")), var("x")),
    ("min commutative", app("min", var("x"), var("y")), app("min", var("y"), var("x"))),
    ("min associative", app("min", app("min", var("x"), var("y")), var("z")), app("min", var("x"), app("min", var("y"), var("z")))),
    ("min idempotent", app("min", var("x"), var("x")), var("x")),
    ("left commutative", app("left", var("x"), var("y")), app("left", var("y"), var("x"))),
    ("left associative", app("left", app("left", var("x"), var("y")), var("z")), app("left", var("x"), app("left", var("y"), var("z")))),
    ("left idempotent", app("left", var("x"), var("x")), var("x")),
    ("right commutative", app("right", var("x"), var("y")), app("right", var("y"), var("x"))),
    ("absorption max-min", app("max", var("x"), app("min", var("x"), var("y"))), var("x")),
    ("absorption min-max", app("min", var("x"), app("max", var("x"), var("y"))), var("x")),
    ("max has bottom 0", app("max", var("x"), const(0)), var("x")),
    ("min has top? min(x,0)=x", app("min", var("x"), const(0)), var("x")),
    ("min absorbs 0", app("min", var("x"), const(0)), const(0)),
    ("left ignores right", app("left", var("x"), var("y")), var("x")),
    ("left is not max", app("left", var("x"), var("y")), app("max", var("x"), var("y"))),
    ("min is not max", app("min", var("x"), var("y")), app("max", var("x"), var("y"))),
]


def class_representatives(terms: list[Term]) -> tuple[list[Term], list[tuple[str, str]]]:
    """One smallest term per observable function. Equations are to that rep."""
    reps: list[tuple[Term, list[tuple[frozenset[str], tuple[int, ...]]]]] = []
    conjectures: list[tuple[str, str]] = []

    def table(term: Term):
        names = term.variables()
        envs = environments(names)
        return [(names, tuple(term.eval(env) for env in envs))]

    for term in terms:
        behaviour = table(term)
        matched = None
        for rep, rep_behaviour in reps:
            if rep.variables() != term.variables():
                continue
            if rep_behaviour == behaviour:
                matched = rep
                break
        if matched is None:
            reps.append((term, behaviour))
        else:
            conjectures.append((term.pretty(), matched.pretty()))
    return [rep for rep, _ in reps], conjectures


def shallow_sample_accepts_commutativity(op: str) -> bool:
    """Negative control for the instrument: sampling only x=y cannot see order."""
    for n in RANKS:
        env = {"x": n, "y": n}
        if OPS[op](env["x"], env["y"]) != OPS[op](env["y"], env["x"]):
            return False
    return True


def main() -> int:
    named = [check_law(*row) for row in NAMED]
    ops = ("max", "min", "left")
    terms = enumerate_terms(4, ops, with_zero=True)
    reps, conjectures = class_representatives(terms)
    # Keep the report small: equations whose lhs is a single application.
    head_laws = [
        {"lhs": lhs, "equals": rhs}
        for lhs, rhs in conjectures
        if lhs.split("(", 1)[0] in OPS and lhs.count("(") == 1
    ]
    report = {
        "carrier": list(RANKS),
        "term_count_size_le_4": len(terms),
        "distinct_behaviours": len(reps),
        "equations_to_smaller_rep": len(conjectures),
        "named_laws": named,
        "single_application_equations": head_laws,
        "instrument_negative_control": {
            "note": "A tester that only samples x=y accepts commutativity of left and right. The exhaustive tester does not.",
            "shallow_accepts_left_commutative": shallow_sample_accepts_commutativity("left"),
            "shallow_accepts_right_commutative": shallow_sample_accepts_commutativity("right"),
            "exhaustive_left_commutative": next(r for r in named if r["law"] == "left commutative"),
            "exhaustive_right_commutative": next(r for r in named if r["law"] == "right commutative"),
        },
    }
    json.dump(report, sys.stdout, indent=2)
    sys.stdout.write("\n")
    failed = [r["law"] for r in named if r["holds"] != EXPECTED_HOLDS[r["law"]]]
    if failed:
        print("ASSERTION FAILURE", failed, file=sys.stderr)
        return 1
    print("ASSERTIONS_OK", file=sys.stderr)
    return 0


# What this carrier and these definitions must show. The script exits 1 if a
# run disagrees, so a green run is the measurement, not a comment.
EXPECTED_HOLDS = {
    "max commutative": True,
    "max associative": True,
    "max idempotent": True,
    "min commutative": True,
    "min associative": True,
    "min idempotent": True,
    "left commutative": False,
    "left associative": True,
    "left idempotent": True,
    "right commutative": False,
    "absorption max-min": True,
    "absorption min-max": True,
    "max has bottom 0": True,
    "min has top? min(x,0)=x": False,
    "min absorbs 0": True,
    "left ignores right": True,
    "left is not max": False,
    "min is not max": False,
}


if __name__ == "__main__":
    raise SystemExit(main())
