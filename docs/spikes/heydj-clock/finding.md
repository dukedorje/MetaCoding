---
spike_id: heydj-clock
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
verdict: no-go
version-pinned: HeyDJ commit 828b175, deck-state blob 006d40f0244535439baf5438cbbcc9d3e7e32b68, svelte 5.57.3, bun 1.3.14
---

# Spike: coalescing a transport update leaves the next DJ action unchanged

## Claim Tested

Replacing two calls to the deck transport update with one call of the same total sample count does not change the next DJ-visible position. Compared with a fixed 512-sample stream.

## Replay

From MetaCoding, set `HEYDJ_ROOT` to the local HeyDJ checkout with installed Svelte and run `sh docs/spikes/heydj-clock/repro-command.sh`. The four working blob IDs are in [the original account](../../research/proving-grounds.md#heydj). The script needs the uncommitted clock module. A checkout at the HEAD alone is insufficient.

## Minimal Test

The readable HeyDJ working tree at commit `828b175` was loaded in memory. `deck-state.svelte.ts` was passed through `Bun.Transpiler` and Svelte `compileModule` (`generate: "client"`). Each case resets the deck fields, loads the row, seeks, sets a 1/32-beat loop, and presses play. Direct paths call `advanceTransport`. Frame paths call `createTransportStream(advanceTransport)`. No audio device, window, or binary was used.

Two row sources were run in separate processes. `published120` is the 120 BPM, 44,100 Hz fixture named in `docs/research/proving-grounds.md` (it is not a row in the HeyDJ tree). `shipped` is the checkout's own `browserRows`.

## Evidence

Pinned inputs, read-only. HeyDJ HEAD `828b1752602ff72a50384302d9cda34690c2d0c7`. Working-tree blob ids matched the December note for the four named files: `deck-state.svelte.ts` `006d40f0…`, `transport-clock.ts` `05a44f97…` (untracked at HEAD), `loop-state.spec.ts` `3578480f…`, `slip-state.spec.ts` `25a8eb48…`. `deck-state.svelte.ts` at HEAD is a different blob (`8ed57b80…`). This run used the working blob.

`published120`, start sample 1, loop in 1, loop out 690. Source-sample positions:

| Path | Position after the calls |
| --- | ---: |
| `advanceTransport(1378)` | 689.9999999999998 |
| `advanceTransport(689)` twice | 1 |
| one frame of 1378 | 335.9999999999999 |
| two frames of 689 | 335.9999999999999 |

Slip shadow was 1379 on both direct paths and 1025 on both frame paths. The visible coordinate moved; the shadow did not distinguish the direct split.

Next action, still on `published120`: `pressLoopDouble`, then 100 more samples on the same kind of path.

| Path | At the double | After 100 |
| --- | ---: | ---: |
| one direct call | 689.9999999999998 | 789.9999999999998 |
| two direct calls | 1 | 101 |
| either frame delivery | 335.9999999999999 | 335.9999999999999 |

The frame playhead did not move on those 100 samples. A remainder probe explains that: after a frame of 1378, 157 further frame samples left the position at 335.9999999999999, and one more sample moved it to 158.99999999999986. The stream is holding 354 samples (1378 − 2×512). That hold is the clock remainder. It is not the loop phase and not the raw coordinate.

Scheduler control, `published120`: for totals 1, 511, 512, 513, 689, 1024, 1378, and 1536, one frame versus a two-part frame split (cuts at 1, 511, 512, half, and total−1, when those cuts exist) produced no position mismatch. The same control on `shipped` also produced none.

Direct-split grid on `published120` (starts 0, 1, 2, 512, 688, 689, 690; totals 2, 511, 512, 689, 690, 1378; cuts at 1 and half, tolerance 1e-4): one hit, the published pair. The other 83 cells agreed.

`shipped` first row, same script: loop out is 679, not 690. Direct 1378 and two calls of 689 both land near sample 23 (they differ by about 7e-14). The grid found no hit. A later double-plus-100 also stays together (123 versus 123.00000000000007).

## Fresh challenge · change the tempo, change the test

The original negative result for the first shipped row applies to the **fixed 1378-sample input**. A fresh reader asked what happens when the test tracks the actual period. The follow-up enumerated every positive two-part cut across two periods from sample 1, doubled the loop and delivered 100 further samples. Count a difference above one millionth of a sample on the final coordinate.

| Fixture | Period | Direct calls differing from one call | Frame splits differing from one frame |
| --- | ---: | ---: | ---: |
| Synthetic 120 BPM | 689 | 386 of 1,377 | 0 |
| Shipped 122 BPM | 678 | 28 of 1,355 | 0 |

On the shipped row, 1,356 direct samples in one call led to 101 after the gesture. Splitting them as 705 and 651 led to approximately 779. This expands the direct-call counterexample without establishing a defect in the real-time scheduler. Each frame run keeps its remainder across the gesture. These are exhaustive cuts at one start and total per fixture, not frequencies of failures during use.

## Counterexamples and controls

The direct 1378 versus 689+689 case on `published120` is the counterexample to "the merged call is the same action." It survives `pressLoopDouble` and another 100 direct samples (about 790 versus 101). `pressLoopHalf` after that same split differs at the gesture (about 690 versus 1) and then meets after 100 samples (about 101). Half is not a stable witness; double-plus-100 is.

These did not separate a merged direct call from a split, on `published120`:

- Pause, then the same 1378 versus 689+689. Both stay at sample 1, not playing.
- No loop, play from sample 1, same totals. Both end at 1378.9999999999998.
- Pitch −1 (the sign `wrapLoopMotion` treats as reverse) for 1378 versus 689+689. Both end at 690.0000000000001. The frame path ends at 355, since only 1024 samples have been dispatched. Reversing the pitch did not reproduce the forward split.
- One-sample regroupings of 689, 690, 1378, and 1379 (a leading 1, or a trailing 1). No separation above 1e-4. The published split is not "any nearby cut."

Frame delivery agreeing with itself is the scheduler control. A difference that appears only when the test calls `advanceTransport` with a non-512 size is not evidence of a control-surface bug.

## Verdict: no-go

Merging the underlying update is not behavior-preserving for a direct caller on the published 120 BPM, 1/32-beat loop. The minimized distinguishing continuation in the grid is: seek sample 1, engage that loop, play, apply 1378 samples as one call or as two calls of 689, then double the loop and advance 100 direct samples. Positions stay about a loop apart (790 versus 101). The same numbers through `createTransportStream` agree with each other, because both emit two blocks of 512 and keep the rest.

The TypeScript UI path found in this tree is `ProLayout`: `onMount` builds `createTransportStream(advanceTransport)` and feeds it `requestAnimationFrame` deltas. Specs call `advanceTransport` directly. This run did not execute that frame callback, so it does not show what a performer would see. The missing bridge to native behavior is an observation of that mounted callback (or of the native process the model was compared with), not another direct call.

The shipped 122 BPM row does not reproduce the fixed 1378 vs 689+689 split, but does split at its own period. The December table depends on the 120 BPM fixture, not on the rows file in the tree.

## Why the Hypothesis Is Wrong

The safe-coalescing claim treats sample count as the state. On this loop, a single direct call of 1378 samples from sample 1 stops just short of a wrap (about 690), while two calls of 689 each wrap. A later resize reads that coordinate. The 512-sample stream never makes that merged call. Shadow sample, loop phase inside a wrap, and the unprocessed remainder are different numbers; only the visible source sample distinguished the direct paths.

## Recommended Replan

Keep block-sized updates on any path a performer can reach. Do not treat a direct-call mismatch as a UI defect until the frame callback is the thing under test. If the promise is about the next audible beat rather than the stored coordinate, this position trace does not answer it.

## Limits

The grid is not an exhaustive search of starts, sizes, or pitches. Remainder is inferred by feeding the real stream, not read from a field. Reset is an in-process field reset, one fresh process per fixture mode. Reverse is pitch −1, not a separate transport flag. No claim is made about a native DJ binary.
