/**
 * Live kernel probe. Imports real selectors. Does not edit them.
 * Classifies folds by outputs, not by names.
 */
import { pickLatest, LwwRegister } from "../../../src/kernel/lww.ts";
import { pickEarliest, GuardedFirstWrite } from "../../../src/kernel/fww.ts";
import { compareHlc, type Hlc } from "../../../src/kernel/hlc.ts";
import { profileBucketKey } from "../../../src/ctkr/homProfile.ts";

type Ev = { hlc: Hlc; payload: number };

function h(physical: number, logical: number, replicaId: string): Hlc {
  return { physical, logical, replicaId };
}

const ops: Record<string, (items: Ev[]) => number | undefined> = {
  pickLatest: (items) => pickLatest(items, (e) => e.hlc)?.payload,
  pickEarliest: (items) => pickEarliest(items, (e) => e.hlc)?.payload,
  lwwFold: (items) => {
    const r = new LwwRegister<number>();
    for (const e of items) r.set(e.payload, e.hlc);
    return r.value;
  },
  gfwFold: (items) => {
    const r = new GuardedFirstWrite<number>();
    for (const e of items) r.set(e.payload, e.hlc);
    return r.value;
  },
  // Biased control: prefers replica "A" on any physical tie, else later physical.
  biasedReplicaA: (items) => {
    let best: Ev | undefined;
    for (const e of items) {
      if (!best) {
        best = e;
        continue;
      }
      if (e.hlc.physical !== best.hlc.physical) {
        if (e.hlc.physical > best.hlc.physical) best = e;
      } else if (e.hlc.replicaId === "A" && best.hlc.replicaId !== "A") {
        best = e;
      }
    }
    return best?.payload;
  },
  // Near miss: equal stamp overwrites (compare >= 0).
  nearMissGe: (items) => {
    let best: Ev | undefined;
    for (const e of items) {
      if (!best || compareHlc(e.hlc, best.hlc) >= 0) best = e;
    }
    return best?.payload;
  },
};

function histories(): Ev[][] {
  const out: Ev[][] = [[]];
  const stamps = [
    h(1, 0, "A"),
    h(1, 0, "B"),
    h(1, 1, "A"),
    h(2, 0, "B"),
    h(2, 0, "A"),
  ];
  // Singletons and pairs, payloads distinct from index.
  stamps.forEach((hlc, i) => {
    out.push([{ hlc, payload: 10 + i }]);
  });
  for (let i = 0; i < stamps.length; i++) {
    for (let j = 0; j < stamps.length; j++) {
      if (i === j) continue;
      out.push([
        { hlc: stamps[i]!, payload: 10 + i },
        { hlc: stamps[j]!, payload: 20 + j },
      ]);
    }
  }
  // Full-stamp duplicate, conflicting payloads. Violates unique-stamp convention.
  const dup = h(5, 0, "A");
  out.push([
    { hlc: dup, payload: 1 },
    { hlc: dup, payload: 2 },
  ]);
  out.push([
    { hlc: dup, payload: 2 },
    { hlc: dup, payload: 1 },
  ]);
  return out;
}

function signature(fn: (items: Ev[]) => number | undefined, hs: Ev[][]): string {
  return hs.map((items) => String(fn(items))).join(",");
}

const hs = histories();
const sigs = new Map<string, string[]>();
for (const [name, fn] of Object.entries(ops)) {
  const sig = signature(fn, hs);
  const list = sigs.get(sig) ?? [];
  list.push(name);
  sigs.set(sig, list);
}
console.log("CLASSES");
let classId = 0;
for (const names of sigs.values()) {
  console.log(`class ${classId}: ${names.join(" ")}`);
  classId++;
}

const latestSig = signature(ops.pickLatest!, hs);
const lwwSig = signature(ops.lwwFold!, hs);
const earliestSig = signature(ops.pickEarliest!, hs);
const gfwSig = signature(ops.gfwFold!, hs);
const biasedSig = signature(ops.biasedReplicaA!, hs);
const nearSig = signature(ops.nearMissGe!, hs);
if (latestSig !== lwwSig) {
  console.error("pickLatest and LwwRegister diverged");
  process.exit(1);
}
if (earliestSig !== gfwSig) {
  console.error("pickEarliest and GuardedFirstWrite diverged");
  process.exit(1);
}
if (latestSig === earliestSig || latestSig === biasedSig || latestSig === nearSig) {
  console.error("classifier failed to separate latest from a control");
  process.exit(1);
}

// Duplicate full HLC: order changes the winner. compareHlc is 0.
const dup = h(5, 0, "A");
const order1 = pickLatest(
  [
    { hlc: dup, payload: 1 },
    { hlc: dup, payload: 2 },
  ],
  (e) => e.hlc,
);
const order2 = pickLatest(
  [
    { hlc: dup, payload: 2 },
    { hlc: dup, payload: 1 },
  ],
  (e) => e.hlc,
);
console.log(
  `dup_compare=${compareHlc(dup, dup)} dup_payloads=${order1?.payload},${order2?.payload}`,
);
if (order1?.payload === order2?.payload) {
  console.error("duplicate stamp did not split payloads");
  process.exit(1);
}

// Equal current values, unequal stamps. Search a bounded extension set.
function accepts(incumbent: Hlc, incoming: Hlc, latest: boolean): boolean {
  const c = compareHlc(incoming, incumbent);
  return latest ? c > 0 : c < 0;
}

const left = h(10, 0, "A");
const right = h(10, 1, "A");
// Both registers can hold payload 7.
let sep: Hlc | undefined;
const grid: Hlc[] = [];
for (const physical of [9, 10, 11]) {
  for (const logical of [0, 1, 2]) {
    for (const replicaId of ["A", "B"]) {
      grid.push(h(physical, logical, replicaId));
    }
  }
}
for (const ext of grid) {
  const a = accepts(left, ext, true);
  const b = accepts(right, ext, true);
  if (a !== b) {
    sep = ext;
    break;
  }
}
if (!sep) {
  console.error("no separating continuation");
  process.exit(1);
}
const regA = new LwwRegister<number>();
const regB = new LwwRegister<number>();
regA.set(7, left);
regB.set(7, right);
const wonA = regA.set(9, sep);
const wonB = regB.set(9, sep);
console.log(
  `equal_value=7 stamps=${left.physical}:${left.logical}:${left.replicaId} vs ${right.physical}:${right.logical}:${right.replicaId}`,
);
console.log(
  `continuation=${sep.physical}:${sep.logical}:${sep.replicaId} accept=${wonA},${wonB} values=${regA.value},${regB.value}`,
);
if (wonA === wonB || regA.value === 7 && regB.value === 7) {
  console.error("continuation did not separate registers");
  process.exit(1);
}

// Aliases test output grouping on chosen examples. This is not an independent holdout.
// Reject near miss when it disagrees, and bound the witness size.
const blinded: Record<string, (items: Ev[]) => number | undefined> = {
  cand_alpha: ops.pickLatest!,
  cand_beta: ops.nearMissGe!,
  cand_gamma: ops.biasedReplicaA!,
};
// Train is bounded: empty, one replica-bias pair, and full-stamp duplicates (compare === 0).
const dups = hs.filter(
  (items) =>
    items.length === 2 &&
    compareHlc(items[0]!.hlc, items[1]!.hlc) === 0 &&
    items[0]!.payload !== items[1]!.payload,
);
const biasPair: Ev[] = [
  { hlc: h(1, 0, "B"), payload: 1 },
  { hlc: h(1, 0, "A"), payload: 2 },
];
const train = [hs[0]!, biasPair, ...dups];
const target = signature(ops.lwwFold!, train);
const accepted: string[] = [];
const rejected: string[] = [];
for (const [name, fn] of Object.entries(blinded)) {
  if (signature(fn, train) === target) accepted.push(name);
  else rejected.push(name);
}
console.log(`train_n=${train.length} dup_in_train=${dups.length} blinded_accept=${accepted.join(",")} blinded_reject=${rejected.join(",")}`);
if (accepted.join(",") !== "cand_alpha" || !rejected.includes("cand_beta")) {
  console.error("blinded test failed");
  process.exit(1);
}

// Bounded evidence that near miss differs: first disagreeing history, length cap 2.
let witness: Ev[] | undefined;
for (const items of hs) {
  if (items.length > 2) continue;
  if (ops.lwwFold!(items) !== ops.nearMissGe!(items)) {
    witness = items;
    break;
  }
}
if (!witness) {
  console.error("near miss was not rejected by a short history");
  process.exit(1);
}
console.log(
  `near_miss_witness=${JSON.stringify(witness)} lww=${ops.lwwFold!(witness)} near=${ops.nearMissGe!(witness)}`,
);

// Rounding: TS profileBucketKey, k=4, coordinates 0..8. Python keys arrive on stdin
// as lines "a,b key" if present; this process only emits TS keys.
const tsKeys: string[] = [];
for (let a = 0; a <= 8; a++) {
  for (let b = 0; b <= 8; b++) {
    tsKeys.push(`${a},${b} ${profileBucketKey([a, b], 4)}`);
  }
}
console.log("TS_KEYS_BEGIN");
for (const line of tsKeys) console.log(line);
console.log("TS_KEYS_END");
console.log("probe_ok");
