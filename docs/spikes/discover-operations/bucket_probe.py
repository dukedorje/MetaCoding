"""Extract profile_bucket_key via AST, compare pair co-membership to TS keys."""
from __future__ import annotations

import ast
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SRC = ROOT / "ctkr" / "ctkr" / "label_roles.py"
NAMES = {"_l1_normalize", "_discretize", "profile_bucket_key"}


def extract(path: Path) -> str:
    tree = ast.parse(path.read_text())
    kept = [
        node
        for node in tree.body
        if isinstance(node, ast.FunctionDef) and node.name in NAMES
    ]
    found = {node.name for node in kept}
    missing = NAMES - found
    if missing:
        raise SystemExit(f"AST missed {sorted(missing)}")
    return "\n\n".join(ast.unparse(node) for node in kept)


ns: dict = {}
exec(extract(SRC), ns)
profile_bucket_key = ns["profile_bucket_key"]

# Mutation of the extracted discretizer: floor instead of round.
# Used only to show the disagreement is load-bearing on round.
src_floor = extract(SRC).replace(
    "return [round(v * k) / k for v in normalised]",
    "return [int(v * k) / k for v in normalised]",
)
ns_floor: dict = {}
exec(src_floor, ns_floor)
floor_key = ns_floor["profile_bucket_key"]


def py_keys() -> dict[tuple[int, int], str]:
    return {
        (a, b): profile_bucket_key([a, b], 4)
        for a in range(9)
        for b in range(9)
    }


def read_ts(text: str) -> dict[tuple[int, int], str]:
    lines = text.splitlines()
    try:
        start = lines.index("TS_KEYS_BEGIN") + 1
        end = lines.index("TS_KEYS_END")
    except ValueError:
        raise SystemExit("TS key block missing")
    out: dict[tuple[int, int], str] = {}
    for line in lines[start:end]:
        coord, key = line.split(" ", 1)
        a, b = coord.split(",")
        out[(int(a), int(b))] = key
    if len(out) != 81:
        raise SystemExit(f"expected 81 TS keys, got {len(out)}")
    return out


def pairs(keys: dict[tuple[int, int], str]) -> set[tuple[tuple[int, int], tuple[int, int]]]:
    vecs = sorted(keys)
    same = set()
    for i, u in enumerate(vecs):
        for v in vecs[i + 1 :]:
            if keys[u] == keys[v]:
                same.add((u, v))
    return same


def main() -> None:
    ts_text = sys.stdin.read()
    py = py_keys()
    ts = read_ts(ts_text)
    py_pairs = pairs(py)
    ts_pairs = pairs(ts)
    only_py = py_pairs - ts_pairs
    only_ts = ts_pairs - py_pairs
    disagree = only_py | only_ts
    universe = 81 * 80 // 2
    print(f"vectors=81 pairs={universe}")
    print(f"co_member_py={len(py_pairs)} co_member_ts={len(ts_pairs)}")
    print(f"disagree_pairs={len(disagree)} only_py={len(only_py)} only_ts={len(only_ts)}")

    def buckets(key: str) -> tuple[float, ...]:
        return tuple(float(part) for part in key.split("|"))

    # String form also differs by formatting (Python f"{v:.6f}" vs JS default).
    # The rounding witness is the first vector whose numeric buckets differ.
    format_only = sum(1 for v in py if py[v] != ts[v] and buckets(py[v]) == buckets(ts[v]))
    witness_vec = next(v for v in sorted(py) if buckets(py[v]) != buckets(ts[v]))
    print(f"format_only_key_mismatches={format_only}")
    print(f"rounding_witness_vec={witness_vec} py={py[witness_vec]} ts={ts[witness_vec]}")
    if disagree:
        u, v = sorted(disagree)[0]
        print(
            f"pair_witness={u}&{v} py_same={py[u]==py[v]} ts_same={ts[u]==ts[v]}"
        )

    # Mutation: floor discretizer must not reproduce the live disagreement count.
    floor = {(a, b): floor_key([a, b], 4) for a in range(9) for b in range(9)}
    floor_disagree = len(pairs(floor) ^ ts_pairs)
    print(f"floor_mutation_disagree_vs_ts={floor_disagree}")
    if floor_disagree == len(disagree):
        raise SystemExit("floor mutation did not move the disagreement count")

    # Non-negative Math.round is floor(x + 0.5). Re-bucket with that rule
    # through the extracted normalizer. Agreement here ties the 75 to round mode.
    def js_style_key(vec: list[int]) -> str:
        s = sum(vec)
        norm = [0.0] * len(vec) if s == 0 else [v / s for v in vec]
        stepped = [math.floor(v * 4 + 0.5) / 4 for v in norm]
        return "|".join(f"{v:.6f}" for v in stepped)

    js_style = {(a, b): js_style_key([a, b]) for a in range(9) for b in range(9)}
    js_style_disagree = len(pairs(js_style) ^ ts_pairs)
    print(f"js_round_mutation_disagree_vs_ts={js_style_disagree}")
    if js_style_disagree != 0:
        raise SystemExit("JS-style round did not erase the co-membership gap")

    # The claim 'languages always co-member the same pairs' must fail.
    claim_always_agree = len(disagree) == 0
    print(f"claim_always_agree={claim_always_agree}")
    if claim_always_agree:
        raise SystemExit("expected a discovered disagreement")
    if universe != 3240:
        raise SystemExit(f"pair universe {universe} is not C(81,2)")


if __name__ == "__main__":
    main()
