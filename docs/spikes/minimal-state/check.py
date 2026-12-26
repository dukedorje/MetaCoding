#!/usr/bin/env python3
"""Least state for one finite last-writer register.

Declared domain: ranks and payloads are {0, 1, 2}. A state and an event are
both a pair (rank, payload). Strict latest keeps the incumbent on a tie.
Replace-on-tie installs the new event on a tie. Higher rank always wins.

Observations are separate:
  snapshot — the caller can read the field before any write
  update   — only the field or the acceptance bit after each write

No imports beyond the standard library. The unseen event family is every
event whose rank is 2. Refinement on the complement must not be treated as
a model of the full family.
"""

from collections import deque

RANKS = (0, 1, 2)
PAYLOADS = (0, 1, 2)
STATES = tuple((r, p) for r in RANKS for p in PAYLOADS)

FAILURES = []


def expect(name, ok, detail):
    print(("ok  " if ok else "FAIL") + "  " + name)
    if detail:
        print("    " + detail)
    if not ok:
        FAILURES.append(name)


def wins(replace, old, new):
    if new[0] > old[0]:
        return True
    if new[0] < old[0]:
        return False
    return replace


def update(replace, old, new):
    return new if wins(replace, old, new) else old


def observe(kind, replace, state, event):
    nxt = update(replace, state, event)
    if kind == "rank":
        return nxt[0]
    if kind == "payload":
        return nxt[1]
    if kind == "accepted":
        return 1 if wins(replace, state, event) else 0
    raise ValueError(kind)


def initial(kind, mode, state):
    if mode == "update":
        return None
    if kind == "rank":
        return state[0]
    if kind == "payload":
        return state[1]
    if kind == "accepted":
        return None
    raise ValueError(kind)


def partition_of(label):
    blocks = {}
    for state, name in label.items():
        blocks.setdefault(name, []).append(state)
    return tuple(tuple(sorted(block)) for block in blocks.values())


def refine(replace, kind, mode, events):
    label = {s: initial(kind, mode, s) for s in STATES}
    rounds = 0
    signatures = 0
    while True:
        rounds += 1
        buckets = {}
        for state in STATES:
            sig = [label[state]]
            for event in events:
                nxt = update(replace, state, event)
                sig.append((observe(kind, replace, state, event), label[nxt]))
                signatures += 1
            buckets.setdefault(tuple(sig), []).append(state)
        nxt_label = {}
        for index, block in enumerate(buckets.values()):
            for state in block:
                nxt_label[state] = index
        if partition_of(nxt_label) == partition_of(label):
            return partition_of(label), rounds, signatures
        label = nxt_label


def blind(replace, kind, mode):
    label = {s: initial(kind, mode, s) for s in STATES}
    return partition_of(label)


def plain_fields():
    return tuple((s,) for s in STATES)


def distinguish(replace, kind, mode, left, right, events):
    """Shortest event word whose observation differs. [] means the snapshot differs."""
    if initial(kind, mode, left) != initial(kind, mode, right):
        return []
    queue = deque([(left, right, ())])
    seen = {(left, right)}
    while queue:
        a, b, word = queue.popleft()
        for event in events:
            word2 = word + (event,)
            out_a = observe(kind, replace, a, event)
            out_b = observe(kind, replace, b, event)
            nxt_a = update(replace, a, event)
            nxt_b = update(replace, b, event)
            if out_a != out_b or initial(kind, mode, nxt_a) != initial(kind, mode, nxt_b):
                return word2
            pair = (nxt_a, nxt_b)
            if pair not in seen:
                seen.add(pair)
                queue.append((nxt_a, nxt_b, word2))
    return None


def class_index(blocks):
    index = {}
    for number, block in enumerate(blocks):
        for state in block:
            index[state] = number
    return index


def verify(replace, kind, mode, events, blocks):
    """Independent of refinement: BFS witnesses across classes, exhaustive inside."""
    index = class_index(blocks)
    covered = tuple(sorted(index))
    expect(
        "coverage " + kind + " " + mode,
        covered == tuple(sorted(STATES)) and sum(len(b) for b in blocks) == len(STATES),
        "blocks " + str(len(blocks)) + " states " + str(len(index)),
    )
    closed = True
    for state in STATES:
        for event in events:
            if update(replace, state, event) not in index:
                closed = False
    expect("transition closure " + kind + " " + mode, closed, "image stays in the 9-state universe")
    sound = True
    sound_detail = ""
    for block in blocks:
        for i, left in enumerate(block):
            for right in block[i + 1 :]:
                word = distinguish(replace, kind, mode, left, right, events)
                if word is not None:
                    sound = False
                    sound_detail = str(left) + " vs " + str(right) + " word " + str(word)
                    break
    expect("retained pairs agree " + kind + " " + mode, sound, sound_detail or "no internal witness")
    separated = True
    witness = None
    for i, left_block in enumerate(blocks):
        for right_block in blocks[i + 1 :]:
            word = distinguish(replace, kind, mode, left_block[0], right_block[0], events)
            if word is None:
                separated = False
            elif witness is None:
                witness = (left_block[0], right_block[0], word)
    expect(
        "classes differ " + kind + " " + mode,
        separated,
        "example " + str(witness),
    )
    # One-step prediction against the full-state reference.
    step_ok = True
    for block in blocks:
        for event in events:
            outs = {observe(kind, replace, s, event) for s in block}
            dests = {index[update(replace, s, event)] for s in block}
            if len(outs) != 1 or len(dests) != 1:
                step_ok = False
    expect("one-step matches full state " + kind + " " + mode, step_ok, "same output and next class")
    return separated and sound


def fmt_blocks(blocks):
    return " | ".join(",".join(str(s) for s in block) for block in blocks)


def run_case(replace, kind, mode, events, title):
    print("")
    print("== " + title + " ==")
    full_events = STATES
    refined, rounds, signatures = refine(replace, kind, mode, events)
    grouped = blind(replace, kind, mode)
    print("plain field list: 9 states, 2 fields, table " + str(len(STATES) * len(full_events)))
    print("blind current output: " + str(len(grouped)) + " blocks")
    print("refined: " + str(len(refined)) + " blocks in " + str(rounds) + " rounds, signatures " + str(signatures))
    print("table cells " + str(len(refined) * len(events)) + " on the alphabet used to refine")
    print("blind: " + fmt_blocks(grouped))
    print("refined: " + fmt_blocks(refined))
    verify(replace, kind, mode, events, refined)
    # A merge blind grouping accepted and refinement rejected.
    rejected = None
    refined_index = class_index(refined)
    for block in grouped:
        classes = {refined_index[s] for s in block}
        if len(classes) > 1:
            members = {}
            for state in block:
                members.setdefault(refined_index[state], state)
            pair = list(members.values())[:2]
            word = distinguish(replace, kind, mode, pair[0], pair[1], events)
            rejected = (pair[0], pair[1], word)
            break
    if rejected:
        print(
            "rejected merge "
            + str(rejected[0])
            + " vs "
            + str(rejected[1])
            + " shortest "
            + str(rejected[2])
        )
    else:
        print("no rejected merge: refinement did not split a blind block")
    return refined, grouped


def main():
    print("domain ranks " + str(RANKS) + " payloads " + str(PAYLOADS))
    print("states " + str(len(STATES)) + " reference table " + str(len(STATES) * len(STATES)))
    seen = tuple(e for e in STATES if e[0] != 2)
    unseen = tuple(e for e in STATES if e[0] == 2)
    print("seen events (rank < 2): " + str(len(seen)) + " held-out rank 2: " + str(len(unseen)))

    run_case(False, "payload", "snapshot", STATES, "strict payload snapshot")
    run_case(False, "payload", "update", STATES, "strict payload update-only")
    run_case(False, "rank", "snapshot", STATES, "strict rank snapshot")
    run_case(False, "accepted", "update", STATES, "strict acceptance update-only")
    run_case(True, "payload", "update", STATES, "replace-on-tie payload update-only")
    run_case(True, "accepted", "update", STATES, "replace-on-tie acceptance update-only")

    print("")
    print("== orchestrator pair, strict payload snapshot ==")
    same_read = ((1, 0), (2, 0))
    word = distinguish(False, "payload", "snapshot", same_read[0], same_read[1], STATES)
    print("identical payload reads " + str(same_read) + " word " + str(word))
    expect(
        "higher incumbent rank separates equal payloads",
        word == ((2, 1),),
        "want the single write (2, 1)",
    )
    merged = ((1, 0), (1, 1))
    rank_word = distinguish(False, "rank", "snapshot", merged[0], merged[1], STATES)
    accept_word = distinguish(False, "accepted", "update", merged[0], merged[1], STATES)
    payload_word = distinguish(False, "payload", "snapshot", merged[0], merged[1], STATES)
    print("same rank different payload " + str(merged))
    print("rank witness " + str(rank_word) + " acceptance witness " + str(accept_word))
    print("payload witness " + str(payload_word))
    expect("rank-only merges different payloads", rank_word is None and accept_word is None, "")
    expect("payload snapshot keeps that pair", payload_word == [], "empty word is the current read")

    print("")
    print("== held-out rank-2 family ==")
    partial, _, _ = refine(False, "payload", "snapshot", seen)
    index = class_index(partial)
    print("strict payload snapshot refined on seen only: " + str(len(partial)) + " blocks")
    print(fmt_blocks(partial))
    leaked = index[(1, 0)] == index[(2, 0)]
    print("seen alphabet merges (1, 0) and (2, 0): " + str(leaked))
    held = observe("payload", False, (1, 0), (2, 1))
    held_other = observe("payload", False, (2, 0), (2, 1))
    print("held-out (2, 1) payloads " + str(held) + " vs " + str(held_other))
    expect("seen quotient is unsound on held-out rank 2", leaked and held != held_other, "")
    full, _, _ = refine(False, "payload", "snapshot", STATES)
    expect("full alphabet restores 9", len(full) == 9, "blocks " + str(len(full)))

    print("")
    print("== negative controls ==")
    # A predictor that keeps only the payload mis-predicts the challenge pair.
    bad = observe("payload", False, (1, 0), (2, 1)) != observe("payload", False, (2, 0), (2, 1))
    expect("payload-only memory mis-predicts", bad, "(1, 0) and (2, 0) share a payload and diverge")
    # Forcing a merge of two ranks breaks acceptance closure.
    rank_blocks, _, _ = refine(False, "accepted", "update", STATES)
    expect("acceptance quotient is the three ranks", len(rank_blocks) == 3, fmt_blocks(rank_blocks))
    smashed = (STATES,)
    word = distinguish(False, "accepted", "update", (0, 0), (2, 2), STATES)
    expect("one-block acceptance model is separated", word is not None, "word " + str(word))
    # Replace-on-tie update-only drops payload at rank 0 only.
    replaced, _, _ = refine(True, "payload", "update", STATES)
    rep_index = class_index(replaced)
    expect(
        "replace-on-tie merges rank-0 payloads",
        rep_index[(0, 0)] == rep_index[(0, 1)] == rep_index[(0, 2)],
        "",
    )
    expect(
        "replace-on-tie keeps rank-1 payloads apart",
        rep_index[(1, 0)] != rep_index[(1, 1)],
        "",
    )
    expect("replace-on-tie payload update-only has 7 classes", len(replaced) == 7, str(len(replaced)))
    # Strict update-only does not get that saving.
    strict_update, _, _ = refine(False, "payload", "update", STATES)
    expect("strict payload update-only stays at 9", len(strict_update) == 9, str(len(strict_update)))
    # Rank snapshot is already minimal at the blind grouping.
    rank_blind = blind(False, "rank", "snapshot")
    rank_refined, _, _ = refine(False, "rank", "snapshot", STATES)
    expect(
        "rank snapshot: refinement adds nothing",
        len(rank_blind) == len(rank_refined) == 3,
        "blind " + str(len(rank_blind)) + " refined " + str(len(rank_refined)),
    )
    # Executing the rank quotient: one step from every payload at rank 1.
    rank_index = class_index(rank_refined)
    outs = {observe("rank", False, (1, p), (2, 0)) for p in PAYLOADS}
    dest = {rank_index[update(False, (1, p), (2, 0))] for p in PAYLOADS}
    expect("rank execution ignores payload", outs == {2} and len(dest) == 1, str(outs))

    print("")
    if FAILURES:
        print("FAILED " + str(len(FAILURES)))
        for name in FAILURES:
            print("  " + name)
        raise SystemExit(1)
    print("all checks passed")


if __name__ == "__main__":
    main()
