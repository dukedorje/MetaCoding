#!/usr/bin/env python3
"""Score frozen orders on a holdout file this spike did not read.

Usage: python3 judge.py holdout.json
holdout.json is a JSON list of integer masks. The orchestrator supplies it
after orders.json is frozen. This file does not open a default holdout.
"""
import json
import sys
from pathlib import Path

from policy import PROBES, judge_cost, total_cost


def main():
    if len(sys.argv) != 2:
        print("usage: python3 judge.py holdout.json", file=sys.stderr)
        return 2
    root = Path(__file__).resolve().parent
    orders = json.loads((root / "orders.json").read_text(encoding="utf-8"))
    masks = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    if not isinstance(masks, list) or not all(isinstance(m, int) for m in masks):
        print("holdout must be a JSON list of integers", file=sys.stderr)
        return 2
    for order in orders:
        if sorted(order) != PROBES:
            print("malformed order", file=sys.stderr)
            return 1
    names = ("frozen", "successor", "second")
    costs = {name: total_cost(order, masks) for name, order in zip(names, orders)}
    print(json.dumps({"n": len(masks), "cost": costs, "orders": orders}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
