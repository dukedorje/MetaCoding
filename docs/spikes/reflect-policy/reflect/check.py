#!/usr/bin/env python3
"""Recompute host coverage counts and check the quoted Reflect promoter.

The binary is the sibling homoiconic host runner. Its build provenance is
not checked. This file does not read a holdout.
"""
import hashlib
import os
import json
import re
import subprocess
import sys
from pathlib import Path

PROBES = [1, 2, 4, 8, 16, 32, 64, 128]
TRAIN = [
    64, 68, 72, 80, 96, 232, 100, 104, 112, 224,
    16, 20, 24, 48, 144, 52, 4, 8, 32, 128, 1, 2, 0,
]
BUDGET = "5000000"

HERE = Path(__file__).resolve().parent
SPIKE = HERE.parent
RUN = Path(os.environ.get("HOMOICONIC", SPIKE.parents[2].parent / "homoiconic")).resolve() / "host" / "out" / "run"
HOM = HERE / "promote.hom"


def coverage(order, masks, generation):
    prefix, rest = order[:generation], order[generation:]
    counts = []
    eligible = 0
    for mask in masks:
        if any(mask & probe for probe in prefix):
            continue
        eligible += 1
        counts_row = {probe: 0 for probe in rest}
        for probe in rest:
            if mask & probe:
                counts_row[probe] += 1
        if not counts:
            counts = [0 for _ in rest]
        for index, probe in enumerate(rest):
            counts[index] += counts_row[probe]
    if not counts:
        counts = [0 for _ in rest]
    return counts, eligible


def promote_index(counts):
    best = 0
    for index, count in enumerate(counts):
        if count > counts[best]:
            best = index
    return best


def main():
    if not RUN.is_file():
        print("reflect-runner-missing", RUN)
        return 2
    order0 = list(PROBES)
    counts0, eligible0 = coverage(order0, TRAIN, 0)
    assert promote_index(counts0) == order0.index(64)
    order1 = [64] + [probe for probe in order0 if probe != 64]
    counts1, eligible1 = coverage(order1, TRAIN, 1)
    text = HOM.read_text()
    for label, counts in (("counts0", counts0), ("counts1", counts1)):
        if f"let {label} = {counts}" not in text.replace(" ", ""):
            # source has spaces after commas; compare parsed literals
            found = re.search(rf"let {label} = \[([0-9, ]+)\]", text)
            parsed = [int(part) for part in found.group(1).split(",")] if found else None
            if parsed != counts:
                print("count-literal-mismatch", label, parsed, counts)
                return 1
    held = [mask for mask in TRAIN if not mask & 64]
    counterfactual, _ = coverage(order0, held, 0)
    if f"{counterfactual}" not in text.replace(" ", ""):
        found = "1, 1, 3, 2, 6, 3, 0, 2" in text
        if not found or counterfactual != [1, 1, 3, 2, 6, 3, 0, 2]:
            print("counterfactual-mismatch", counterfactual)
            return 1
    proc = subprocess.run(
        [str(RUN), "--interp=0", str(HOM), BUDGET],
        check=False,
        capture_output=True,
        text=True,
    )
    if proc.returncode != 0 or proc.stderr.strip():
        print(proc.stdout)
        print(proc.stderr)
        print("reflect-exit", proc.returncode)
        return 1
    got = json.loads(proc.stdout.strip())
    orders = json.loads((SPIKE / "orders.json").read_text())
    expect = [
        orders[1],
        orders[2],
        [1, 2, 4],
        [2, 1, 4],
        [4, 1, 2],
        [16, 1, 2, 4, 8, 32, 64, 128],
    ]
    if got != expect or orders[0] != order0:
        print("order-mismatch")
        print(got)
        return 1
    if got[2] == got[4]:
        print("tie-control-failed")
        return 1
    digest = hashlib.sha256(HOM.read_bytes()).hexdigest()
    print(json.dumps({
        "orders": [orders[0], got[0], got[1]],
        "counts0": counts0,
        "counts1": counts1,
        "eligible": [eligible0, eligible1],
        "tie_keeps_earliest": got[2],
        "later_max_moves": got[3],
        "tie_takes_last": got[4],
        "counterfactual_without_bit_64": got[5],
        "hom_sha256": digest,
        "budget": int(BUDGET),
        "runner_exit": proc.returncode,
        "holdout_read": False,
    }, separators=(",", ":")))
    return 0


if __name__ == "__main__":
    sys.exit(main())
