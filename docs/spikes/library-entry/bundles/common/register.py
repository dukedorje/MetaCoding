"""Two integer registers. No imports. Start empty.

strict accepts a write when the store is empty or the new rank is greater.
tie accepts a write when the store is empty or the new rank is greater or equal.
A rejected write leaves the store unchanged. The flag is whether it was accepted.
"""


def step(rule, state, rank, value):
    if state is None:
        return True, (rank, value)
    current = state[0]
    if rule == "strict":
        ok = rank > current
    elif rule == "tie":
        ok = rank >= current
    else:
        raise ValueError("unknown rule")
    if ok:
        return True, (rank, value)
    return False, state


def run(rule, writes):
    state = None
    flags = []
    seen = []
    for rank, value in writes:
        ok, state = step(rule, state, rank, value)
        flags.append(ok)
        seen.append(state[1])
    return flags, state, seen
