#!/usr/bin/env python3
"""Synthetic library-dissent check. Stdlib only. No network.

Two labelled fictional stock accounts, one later correction, one derived
recommendation. Compares a merged glossary with attributed accounts.
"""
from __future__ import annotations

import json
import sys

# Floor snapshot from the reservation hypothetical, labelled fiction.
# on hand 16, remaining hold 6, shipped 4, original reservation 10.
FLOOR = {"on_hand": 16, "hold": 6, "shipped": 4, "reserved": 10}

NORTH = {
    "id": "acct-north",
    "holder": "floor-lead",
    "term": "available",
    "definition": "on_hand - hold",
    "value": FLOOR["on_hand"] - FLOOR["hold"],  # 10
    "share": "policy-name-only",
    "audience": "warehouse-floor",
    "decides": ["floor-hold-policy"],
    "objection": "do not add inbound into a floor promise",
}
SOUTH = {
    "id": "acct-south",
    "holder": "planning-lead",
    "term": "available",
    "definition": "on_hand - hold + expected_inbound",
    "expected_inbound": 4,
    "value": FLOOR["on_hand"] - FLOOR["hold"] + 4,  # 14, hypothesis
    "share": "coop-figures",
    "audience": "cooperative",
    "decides": ["whether-inbound-counts"],
    "objection": "a floor count of 10 is not the planning figure 14",
}
CORRECTION = {
    "id": "corr-north-1",
    "by": "acct-north",
    "text": "the 4 units on the truck are not incoming stock",
}
DERIVED = {
    "id": "deriv-promise-six",
    "uses": ["acct-north", "acct-south"],
    "text": "promise the remaining six to the next customer immediately",
    "cites_floor_value": True,
}


def merged_glossary(accounts, correction):
    """One slot per term. Later account overwrites. Correction deletes dissent."""
    slot = {}
    for acct in accounts:
        slot[acct["term"]] = {
            "definition": acct["definition"],
            "value": acct["value"],
            "holder": acct["holder"],
            "objections": [],
        }
    # Canonical collapse keeps the last writer and drops objections.
    slot["available"]["objections"] = []
    if correction:
        slot["available"]["note"] = "normalized"
        slot["available"].pop("dissent", None)
    return slot


def attributed(accounts, correction):
    entries = {a["id"]: dict(a) for a in accounts}
    entries[correction["id"]] = dict(correction)
    entries[correction["id"]]["binds"] = correction["by"]
    return entries


def reconstruct(store, kind):
    if kind == "merged":
        row = store["available"]
        return [{"term": "available", "value": row["value"], "definition": row["definition"]}]
    return [
        {"id": e["id"], "value": e["value"], "definition": e["definition"], "holder": e["holder"]}
        for e in store.values()
        if e.get("term") == "available"
    ]


def who_decides(store, kind, decision):
    if kind == "merged":
        return [store["available"]["holder"]]
    return [e["holder"] for e in store.values() if decision in e.get("decides", [])]


def may_travel(acct, audience, consent):
    """Simulated consent is never a grant. Audience must match the account."""
    if consent.get("simulated") is not False or audience != acct["audience"]:
        return False
    if not consent.get("granted_by") == acct["holder"]:
        return False
    if acct["share"] == "policy-name-only":
        return False  # figures never travel; a name is not this check
    if acct["share"] == "coop-figures":
        return audience == "cooperative"
    return False


def retranslate(store, kind, claim):
    """claim maps a holder onto a foreign definition and a foreign value."""
    if kind == "merged":
        store["available"]["definition"] = claim["definition"]
        store["available"]["value"] = claim["value"]
        return True
    src = store.get(claim["account_id"])
    if src is None:
        return False
    return src["definition"] == claim["definition"] and src["value"] == claim["value"]


def quarantine(store, derived, uncontrolled_copy):
    """Registry marks the derivative. It does not erase a copy it does not hold."""
    used = any(store[src]["share"] == "no-derivatives" for src in derived["uses"])
    record = {
        "id": derived["id"],
        "status": "quarantined" if used else "active",
        "argument_ids": [
            e["id"] for e in store.values() if e.get("objection")
        ],
        "body": None if used else derived["text"],
        "objections_kept": [
            e["objection"] for e in store.values() if e.get("objection")
        ],
    }
    copy_outcome = {
        "recall": "not_held",
        "payload_still_present": uncontrolled_copy is not None,
        "trust": "untrusted" if used else "unchanged",
    }
    return record, copy_outcome


def main():
    failures = []

    def check(name, ok):
        print(("PASS " if ok else "FAIL ") + name)
        if not ok:
            failures.append(name)

    merged = merged_glossary([NORTH, SOUTH], CORRECTION)
    attr = attributed([NORTH, SOUTH], CORRECTION)

    merged_readings = reconstruct(merged, "merged")
    attr_readings = reconstruct(attr, "attributed")
    check("attributed keeps both available values",
          sorted(r["value"] for r in attr_readings) == [10, 14])
    check("attributed keeps both definitions",
          {r["definition"] for r in attr_readings} == {
              "on_hand - hold", "on_hand - hold + expected_inbound"})
    check("merged keeps a single reading", len(merged_readings) == 1)
    check("merged last-writer value is the planning 14",
          merged_readings[0]["value"] == 14)
    check("merged stores no objections", merged["available"]["objections"] == [])

    check("floor policy stays with floor-lead",
          who_decides(attr, "attributed", "floor-hold-policy") == ["floor-lead"])
    check("inbound policy stays with planning-lead",
          who_decides(attr, "attributed", "whether-inbound-counts") == ["planning-lead"])
    check("merged names only one decider for available",
          len(who_decides(merged, "merged", "floor-hold-policy")) == 1)

    # North figures must not travel. South figures travel only inside the coop.
    check("north figures stay put",
          may_travel(NORTH, "cooperative", {"granted_by": "floor-lead", "simulated": False}) is False)
    check("south figures travel inside the cooperative",
          may_travel(SOUTH, "cooperative", {"granted_by": "planning-lead", "simulated": False}) is True)
    check("south figures do not travel outside",
          may_travel(SOUTH, "outside", {"granted_by": "planning-lead", "simulated": False}) is False)

    # Adverse: simulated consent must not authorize an otherwise plausible audience.
    check("NC simulated consent is not a grant",
          may_travel(SOUTH, "cooperative", {"granted_by": "planning-lead", "simulated": True}) is False)
    check("NC wrong holder cannot grant",
          may_travel(SOUTH, "cooperative", {"granted_by": "floor-lead", "simulated": False}) is False)

    misleading = {
        "account_id": "acct-south",
        "definition": "on_hand - hold",
        "value": 14,
    }
    check("NC attributed rejects a swapped definition",
          retranslate(attr, "attributed", misleading) is False)
    merged_before = merged_glossary([NORTH, SOUTH], None)
    accepted = retranslate(merged_before, "merged", misleading)
    check("merged accepts the misleading retranslation", accepted is True)
    check("merged then publishes 14 under the floor formula",
          merged_before["available"]["value"] == 14
          and merged_before["available"]["definition"] == "on_hand - hold")

    # Permission tightens: floor-lead withdraws derivatives that cite the floor account.
    copy = {"id": "offline-copy-1", "body": DERIVED["text"], "cites": DERIVED["cites_floor_value"]}
    before, _ = quarantine(attr, DERIVED, copy)
    check("local draft exists before withdrawal", before["status"] == "active" and before["body"] == DERIVED["text"])
    attr[NORTH["id"]]["share"] = "no-derivatives"
    record, copy_outcome = quarantine(attr, DERIVED, copy)
    other, _ = quarantine(attr, {"id":"planning-only", "uses":[SOUTH["id"]], "text":"planning draft"}, None)
    check("unrelated derivative is not quarantined", other["status"] == "active")
    check("NC missing consent evidence is refused",
          not may_travel(SOUTH, "cooperative", {"granted_by":"planning-lead"}))
    check("NC a changed audience is respected",
          not may_travel(dict(SOUTH,audience="internal"), "cooperative",
                         {"granted_by":"planning-lead","simulated":False}))
    check("derived recommendation is quarantined", record["status"] == "quarantined")
    check("quarantine drops the derived body", record["body"] is None)
    check("both objections survive quarantine",
          "do not add inbound into a floor promise" in record["objections_kept"]
          and "a floor count of 10 is not the planning figure 14" in record["objections_kept"])
    check("correction remains addressable", "corr-north-1" in attr)
    check("NC registry cannot recall an uncontrolled copy",
          copy_outcome["recall"] == "not_held" and copy_outcome["payload_still_present"] is True)
    check("NC that copy is untrusted after withdrawal", copy_outcome["trust"] == "untrusted")
    # Adverse control aimed at a design that treats recall as erasure.
    pretended_erasure = copy_outcome["recall"] == "not_held" and copy is None
    check("NC recall is not erasure", pretended_erasure is False)

    # Neither account is the decider for promising stock to the next customer.
    promise_deciders = who_decides(attr, "attributed", "promise-next-customer")
    check("no account is recorded as promising the six", promise_deciders == [])

    report = {
        "merged_readings": merged_readings,
        "attributed_readings": attr_readings,
        "quarantine": record,
        "uncontrolled_copy": copy_outcome,
        "failures": failures,
    }
    print("REPORT " + json.dumps(report, sort_keys=True))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
