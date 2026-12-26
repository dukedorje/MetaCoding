#!/usr/bin/env python3
"""Typed-term enumerator for ordered winner operators.

Not QuickSpec. Every term is evaluated on the same 64 environments
(x, y, z each in {0,1,2,3}), so a term that ignores a variable can
still match a smaller term. Size counts every symbol. Binary
applications have odd size, so the bound is 5: that is the size of
max(max(x,y),z).

Operators in the search: zero, max, min, left(x,y)=x.
right is only a named negative control; it is not in the search.
"""

from __future__ import annotations

import itertools
import json
import sys
from dataclasses import dataclass

RANKS = (0, 1, 2, 3)
VARS = ("x", "y", "z")
MAX_SIZE = 5
OPS = {
    "max": lambda a, b: a if a >= b else b,
    "min": lambda a, b: a if a <= b else b,
    "left": lambda a, b: a,
    "right": lambda a, b: b,
}
ENVS = [dict(zip(VARS, values)) for values in itertools.product(RANKS, repeat=3)]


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


def enumerate_terms(max_size: int) -> list[Term]:
    ops = ("max", "min", "left")
    by_size: dict[int, list[Term]] = {1: [var(v) for v in VARS] + [const(0)]}
    for size in range(2, max_size + 1):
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


def behaviour(term: Term) -> tuple[int, ...]:
    return tuple(term.eval(env) for env in ENVS)


def check_law(label: str, a: Term, b: Term) -> dict:
    counter = None
    for env in ENVS:
        if a.eval(env) != b.eval(env):
            counter = env
            break
    return {
        "law": label,
        "lhs": a.pretty(),
        "rhs": b.pretty(),
        "holds": counter is None,
        "counterexample": counter,
        "source": "named",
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
    ("left ignores right", app("left", var("x"), var("y")), var("x")),
    ("right commutative", app("right", var("x"), var("y")), app("right", var("y"), var("x"))),
    ("absorption max-min", app("max", var("x"), app("min", var("x"), var("y"))), var("x")),
    ("absorption min-max", app("min", var("x"), app("max", var("x"), var("y"))), var("x")),
    ("max has bottom 0", app("max", var("x"), const(0)), var("x")),
    ("min has top? min(x,0)=x", app("min", var("x"), const(0)), var("x")),
    ("min absorbs 0", app("min", var("x"), const(0)), const(0)),
    ("left is not max", app("left", var("x"), var("y")), app("max", var("x"), var("y"))),
    ("min is not max", app("min", var("x"), var("y")), app("max", var("x"), var("y"))),
]

# Prewritten expectations for the named table. Separate from discovery.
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
    "left ignores right": True,
    "right commutative": False,
    "absorption max-min": True,
    "absorption min-max": True,
    "max has bottom 0": True,
    "min has top? min(x,0)=x": False,
    "min absorbs 0": True,
    "left is not max": False,
    "min is not max": False,
}

# Equations the search must actually emit (lhs later than the representative).
MUST_DISCOVER = {
    ("left(x,y)", "x"),
    ("max(x,0)", "x"),
    ("min(x,0)", "0"),
    ("max(x,x)", "x"),
    ("min(x,x)", "x"),
}

# At least one orientation of each pair must appear.
MUST_DISCOVER_EITHER = [
    (("max(y,x)", "max(x,y)"), ("max(x,y)", "max(y,x)")),
    (
        ("max(max(x,y),z)", "max(x,max(y,z))"),
        ("max(x,max(y,z))", "max(max(x,y),z)"),
    ),
    (
        ("min(min(x,y),z)", "min(x,min(y,z))"),
        ("min(x,min(y,z))", "min(min(x,y),z)"),
    ),
]

MUST_NOT_DISCOVER = {
    ("left(x,y)", "max(x,y)"),
    ("left(x,y)", "min(x,y)"),
    ("left(x,y)", "left(y,x)"),
    ("min(x,y)", "max(x,y)"),
}


def class_representatives(terms: list[Term]) -> tuple[int, list[tuple[str, str]]]:
    """First term of each 64-vector is the representative."""
    reps: dict[tuple[int, ...], str] = {}
    conjectures: list[tuple[str, str]] = []
    for term in terms:
        key = behaviour(term)
        pretty = term.pretty()
        rep = reps.get(key)
        if rep is None:
            reps[key] = pretty
        elif pretty != rep:
            conjectures.append((pretty, rep))
    return len(reps), conjectures


def shallow_accepts_commutativity(op: str) -> bool:
    """Samples only x=y. Cannot see argument order."""
    lhs = app(op, var("x"), var("y"))
    rhs = app(op, var("y"), var("x"))
    return all(lhs.eval(env) == rhs.eval(env) for env in ENVS if env["x"] == env["y"])


def main() -> int:
    assert len(ENVS) == 64
    named = [check_law(*row) for row in NAMED]
    terms = enumerate_terms(MAX_SIZE)
    n_behaviours, conjectures = class_representatives(terms)
    found = set(conjectures)
    # Two nonrepresentatives may both reduce to x without being a printed pair.
    representative = {term.pretty(): term.pretty() for term in terms}
    representative.update(conjectures)
    separated = {(a, b) for a, b in MUST_NOT_DISCOVER if representative[a] != representative[b]}

    discovered_hits = sorted(
        [{"lhs": a, "equals": b, "source": "discovered"} for a, b in MUST_DISCOVER if (a, b) in found],
        key=lambda row: row["lhs"],
    )
    either_hits = []
    for options in MUST_DISCOVER_EITHER:
        hit = next((pair for pair in options if pair in found), None)
        if hit is not None:
            either_hits.append({"lhs": hit[0], "equals": hit[1], "source": "discovered"})

    report = {
        "carrier": list(RANKS),
        "environments": 64,
        "max_size": MAX_SIZE,
        "term_count": len(terms),
        "distinct_behaviours": n_behaviours,
        "equation_count": len(conjectures),
        "named_laws": named,
        "discovered_examples": discovered_hits + either_hits,
        "instrument_negative_control": {
            "note": "Sampling only x=y accepts commutativity of left and of right. The 64-environment check rejects both. left(x,y) is not discovered equal to max or min.",
            "shallow_accepts_left_commutative": shallow_accepts_commutativity("left"),
            "shallow_accepts_right_commutative": shallow_accepts_commutativity("right"),
            "exhaustive_left_commutative": next(r for r in named if r["law"] == "left commutative")["holds"],
            "exhaustive_right_commutative": next(r for r in named if r["law"] == "right commutative")["holds"],
            "false_equations_absent": sorted(f"{a}={b}" for a, b in separated),
        },
    }
    json.dump(report, sys.stdout, indent=2)
    sys.stdout.write("\n")

    failed = [r["law"] for r in named if r["holds"] != EXPECTED_HOLDS[r["law"]]]
    missing = sorted(f"{a}={b}" for a, b in MUST_DISCOVER if (a, b) not in found)
    missing_either = [
        " or ".join(f"{a}={b}" for a, b in options)
        for options in MUST_DISCOVER_EITHER
        if not any(pair in found for pair in options)
    ]
    present_false = sorted(f"{a}={b}" for a, b in MUST_NOT_DISCOVER - separated)
    if failed or missing or missing_either or present_false:
        print(
            "ASSERTION FAILURE",
            {"named": failed, "missing": missing, "missing_either": missing_either, "false_present": present_false},
            file=sys.stderr,
        )
        return 1
    if not report["instrument_negative_control"]["shallow_accepts_left_commutative"]:
        print("ASSERTION FAILURE shallow control", file=sys.stderr)
        return 1
    print("ASSERTIONS_OK", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
