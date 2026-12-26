---
spike_id: transfer
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
time_spent_min: 20
verdict: go
version-pinned: conduit@f52d451518c40e446316c0b5f083face02501ae5
---

# Spike: identity-mapped pickLatest matches held-out latest_edit on the original small-timestamp ASCII lists

## Claim Tested

Given the fresh reader's frozen contract for Conduit `latest_edit`, MetaCoding `pickLatest` reproduces the selected event id and payload on those lists when the event id is the HLC `replicaId`. A rank-only projection, an id-first near miss, and a last-arrival-on-timestamp near miss do not. The same string projection does not match Rust order for a supplementary-plane id.

The contract was supplied by an independent reader and is cited as that reader. This spike did not choose the repository, the revision, the line span, or the cases.

## Minimal Test

`repro-command.sh` checks out nothing. It `git show`s lines 224–230 of `conduit/src/room_content.rs` at `f52d451518c40e446316c0b5f083face02501ae5` from the sibling Conduit checkout, compiles that body with `rustc` against a two-field `Event { event_id, origin_server_ts }` in a temp directory, and runs the same trace file through `probe.ts`. Payload is a side table keyed by id. The temp tree is removed on exit. SHA-256 of the extracted body in this run: `6936f75a2081daec033553c8701f9ede1661953ccdf5e093ec9f960dd9672275`.

`origin_server_ts` on the real `Event` at `conduit/src/event.rs:38` in that pin is `u64`. The stub uses `u64`.

## Evidence

Command: `bash docs/spikes/transfer/repro-command.sh`. Log: `evidence.log`. FAILS 0.

Plain search at the pin (`git grep latest_edit`) returned six lines: the import in `serve.rs:28`, the call at `serve.rs:412`, the definition at `room_content.rs:224`, and the test at `room_content.rs:382` with assertions at 387 and 389. Search names the symbol. The tie-break is in the body, which the grep lines do not show.

The selector replay is independent of the graph. See the separate retrieval control below.

Rust (extracted function) and lawful `pickLatest` (`physical = timestamp`, `logical = 0`, `replicaId = event id`):

| trace | rust id | payload | lawful | rank-only | id-first | last-on-timestamp |
| --- | --- | --- | --- | --- | --- | --- |
| empty | NONE | - | NONE | NONE | NONE | NONE |
| solo `(5,$a)` | `$a` | pa | `$a` | `$a` | `$a` | `$a` |
| tie forward `(5,$a),(5,$b)` | `$b` | pb | `$b` | `$a` | `$b` | `$b` |
| tie reverse | `$b` | pb | `$b` | `$b` | `$b` | `$a` |
| unequal forward `(6,$a),(5,$b)` | `$a` | pa | `$a` | `$a` | `$b` | `$a` |
| unequal reverse | `$a` | pa | `$a` | `$a` | `$b` | `$a` |
| unfiltered later `(5,$a),(9,$z)` | `$z` | pz | `$z` | `$z` | `$z` | `$z` |

`pickLatest` replaces only when `compareHlc` is strictly greater, so a constant `replicaId` keeps the first item on a timestamp tie. That is why rank-only returns `$a` on the forward tie and happens to return `$b` on the reverse tie. Last-on-timestamp (`ts >=`) does the opposite accident: it matches the forward tie and returns `$a` on the reverse tie. Id-first matches the pure id tie and returns `$b` on both unequal traces, where the greater timestamp is `$a`.

Unicode control, same timestamp: id `$` + U+FFFF versus `$` + U+1F600. Rust `str` order (UTF-8 bytes) selected the emoji id and payload `hi`. Lawful `pickLatest` (JavaScript UTF-16 order) selected U+FFFF and payload `lo`. Rank-only and id-first followed the JavaScript order. Last-on-timestamp selected the emoji because it was second, not because of the id. ASCII ids in the frozen cases do not show this split.

The call at `serve.rs:412` sits inside `bundles` after `children` (352–379) and `is_valid_replacement` (410). This run did not execute that async caller, the storage layer, or redaction. It did not observe a parent value before and after. The extracted function returns a reference to an input element; the harness does not write a parent.

`unfiltered-later` is the false substitution. `latest_edit` selects `$z` when that event is already in the list. A later other-sender is excluded only by the caller’s earlier filter. Transferring the fold without that filter accepts an event the bundle path is written to drop.

A same-pin reading, not executed here, finds a different order in `conduit/src/room/state_res.rs:247`: power level descending, then `origin_server_ts` ascending, then event id ascending. That is a second in-domain comparator. The executed near misses are id-first and last-on-timestamp.

## What was supplied by hand

Reader, before this match: revision, file, lines 224–230, caller span 352–414, greatest timestamp then lexicographically greatest id, the five frozen families, and the note that other-sender exclusion is upstream.

This spike added: the two-field stub, the payload side table, the lawful projection (three HLC fields), the rank-only projection (one shared replica id), the id-first procedure, the last-on-timestamp procedure, the trace codec, and the Unicode pair. Proof work discharged: none. No Lean term, no theorem. Review cost of the check that passed: one local command, eight traces, zero failures. Abstention: the graph, the async caller, and parent mutation.

## Verdict: go

On the original small-timestamp ASCII lists, putting the event id in `replicaId` and the timestamp in `physical` makes `pickLatest` return the same id and payload as the extracted `latest_edit`, in both stream orders. That is the decision supported by the held-out function. Rank-only does not support it: the forward tie is a counterexample. Id-first fails both unequal traces. The lawful projection is not lawful for every Unicode id. Empty input is an absent replacement in both implementations.

## Limits

The sibling Conduit checkout must already contain that commit. The script takes no network and adds no dependency. It does not compile the Conduit crate. `private_bounds` and `private_interfaces` are allowed on the stub because the extracted `pub fn` mentions a local `Event`. Production code was not changed. Graph quality beyond the measured lookup remains unknown. A fresh reader’s notes are the reader’s; this file does not add a second reader.

## A second counterexample and the retrieval control

A fresh reader kept ASCII IDs and widened the timestamp. For
`(2^53, $z)` and `(2^53+1, $a)`, the Rust function returns `$a`. Both
timestamps round to the same JavaScript number, so `pickLatest` returns
`$z`. Preserve the timestamp order exactly, for instance by restricting
the adapter to nonnegative safe integers. Both this example and the
Unicode case challenge a general translation. Their reachability in
the original service has not been established.

A separate offline graph run on the pinned workspace used rust-analyzer
1.96.0. Cargo metadata fell back to `--no-deps` and the analyzer reported
unnamed definitions. The raw SCIP lookup reported 147 documents and only
the definition of `latest_edit`. MetaCoding reported 153 matched source
files out of 153, yet the only incoming edge for that name was containment.
The source search in the replay recovered the call at `serve.rs:412`.
Here, file coverage gave no assurance that a call edge was present.
This is one incomplete offline index. It cannot establish a general
difference between search methods.

Repeat from MetaCoding with the indicated tools installed. Diagnostics
and coverage can vary with the cached dependencies.

```bash
d=$(mktemp -d)
mkdir "$d/source"
git -C "${CONDUIT_DIR:-../Conduit}" archive f52d451 Cargo.toml Cargo.lock conduit conduit-server third_party | tar -xf - -C "$d/source"
echo '{"cargo":{"buildScripts":{"enable":false}},"procMacro":{"enable":false}}' > "$d/source/config.json"
CARGO_NET_OFFLINE=true rust-analyzer scip "$d/source" --num-threads 2 --config-path "$d/source/config.json" --exclude-vendored-libraries --output "$d/source/index.scip"
bun src/cli/bin.ts lookup-scip "$d/source/index.scip" latest_edit --limit 8
bun src/cli/bin.ts index "$d/source" --data-dir "$d/graph" --repo Conduit --load-scip "$d/source/index.scip" --scip-language rs
bun src/cli/bin.ts query 'MATCH (s:Symbol)-[r]->(t:Symbol) WHERE t.short_name = "latest_edit" RETURN s.short_name,s.file,label(r) AS edge LIMIT 12' --data-dir "$d/graph"
```
