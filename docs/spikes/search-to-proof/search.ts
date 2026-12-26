/**
 * Bounded search over one grammar. The rank oracle is `pickLatest` on a
 * projection: physical = the natural rank, logical = 0, one replica.
 * Empty is null. Training histories use ranks 0..2. Saturation at 3
 * (one past the training alphabet) agrees there and fails on a generated
 * history that uses the next rank. Lean is emitted from the same terms.
 */
import { expect, test } from "bun:test";
import { pickLatest } from "../../../src/kernel/lww.ts";

const RANKS = [0, 1, 2] as const;
const SAT = RANKS[RANKS.length - 1]! + 1;
const DIRS = ["L", "R"] as const;
const COMBS = ["max", "min"] as const;
const ENCS = ["raw", "plus", "sat"] as const;
const DECS = ["id", "sent"] as const;
type Dir = (typeof DIRS)[number];
type Comb = (typeof COMBS)[number];
type Enc = (typeof ENCS)[number];
type Dec = (typeof DECS)[number];
type Cand = { dir: Dir; comb: Comb; enc: Enc; dec: Dec };

const name = (c: Cand) => `${c.dir} ${c.comb} ${c.enc} ${c.dec}`;

function histories(alphabet: readonly number[], maxLen: number): number[][] {
  let layer: number[][] = [[]];
  const out = [[] as number[]];
  for (let n = 0; n < maxLen; n++) {
    const next: number[][] = [];
    for (const xs of layer) for (const r of alphabet) next.push([...xs, r]);
    out.push(...next);
    layer = next;
  }
  return out;
}

function oracle(xs: number[]): number | null {
  const winner = pickLatest(
    xs.map((physical) => ({ physical, logical: 0, replicaId: "r" })),
    (e) => e,
  );
  return winner ? winner.physical : null;
}

const apply = (comb: Comb, a: number, b: number) => (comb === "max" ? Math.max(a, b) : Math.min(a, b));
const encode = (enc: Enc, n: number) => (enc === "raw" ? n : enc === "plus" ? n + 1 : Math.min(n + 1, SAT));
const decode = (dec: Dec, n: number): number | null => (dec === "id" ? n : n === 0 ? null : n - 1);

function evalCand(xs: number[], c: Cand): number | null {
  const ys = xs.map((n) => encode(c.enc, n));
  let acc = 0;
  if (c.dir === "L") for (const y of ys) acc = apply(c.comb, acc, y);
  else for (let i = ys.length - 1; i >= 0; i--) acc = apply(c.comb, ys[i]!, acc);
  return decode(c.dec, acc);
}

function leanEnc(enc: Enc): string {
  if (enc === "raw") return "rank";
  if (enc === "plus") return "(rank + 1)";
  return `(Nat.min (rank + 1) ${SAT})`;
}

/** Fold expression in the same grammar the enumerator runs. `xs` is free. */
export function leanFold(c: Cand): string {
  const op = c.comb === "max" ? "Nat.max" : "Nat.min";
  const step = c.dir === "L"
    ? `List.foldl (fun acc rank => ${op} acc ${leanEnc(c.enc)}) 0 xs`
    : `List.foldr (fun rank acc => ${op} ${leanEnc(c.enc)} acc) 0 xs`;
  const body = c.dec === "sent" ? `fromSent (${step})` : step;
  return body;
}

const train = histories(RANKS, 3);
const nextRank = SAT;
const holdout = histories([...RANKS, nextRank], 2).filter((xs) => xs.includes(nextRank));
const cands: Cand[] = DIRS.flatMap((dir) => COMBS.flatMap((comb) => ENCS.flatMap((enc) => DECS.map((dec) => ({ dir, comb, enc, dec })))));

export function counterexample(c: Cand) {
  return holdout.find(xs => evalCand(xs, c) !== oracle(xs));
}

export function classify() {
  const survivors = cands.filter((c) => train.every((xs) => evalCand(xs, c) === oracle(xs)));
  const refuted = survivors.filter((c) => counterexample(c) !== undefined);
  const held = survivors.filter((c) => !refuted.includes(c));
  return { survivors, refuted, held, holdout };
}

if (process.env.SEARCH_LIB !== "1") test("search ranks against pickLatest", () => {
  expect(new Set(cands.map(name)).size).toBe(24);
  const distinct = (histories: number[][]) => new Set(histories.map(xs => JSON.stringify(xs))).size;
  expect(distinct(train)).toBe(40);
  expect(distinct(holdout)).toBe(8);
  expect(distinct([...train, ...holdout])).toBe(48);
  for (const xs of train) {
    const flipped = oracle([...xs].reverse());
    expect(flipped).toBe(oracle(xs));
  }
  const { survivors, refuted, held } = classify();
  const tags = (xs: Cand[]) => xs.map(name).sort();
  expect(tags(survivors)).toEqual([
    "L max plus sent",
    "L max sat sent",
    "R max plus sent",
    "R max sat sent",
  ]);
  expect(tags(refuted)).toEqual(["L max sat sent", "R max sat sent"]);
  expect(tags(held)).toEqual(["L max plus sent", "R max plus sent"]);
  const impostor = refuted.find((c) => c.dir === "L")!;
  const selected = held.find((c) => c.dir === "L")!;
  expect(leanFold(selected)).toBe("fromSent (List.foldl (fun acc rank => Nat.max acc (rank + 1)) 0 xs)");
  expect(leanFold(impostor)).toContain(`Nat.min (rank + 1) ${SAT}`);
  expect(counterexample(impostor)).toEqual([3]);
  console.log("TRAIN", tags(survivors).join(" | "));
  console.log("REFUTED", tags(refuted).join(" | "));
  console.log("HELD", tags(held).join(" | "));
  console.log("NO-PROOF", cands.filter((c) => !survivors.includes(c)).length, "train failures are not certified");
});
