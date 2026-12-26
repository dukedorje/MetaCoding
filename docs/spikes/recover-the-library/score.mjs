import { readFileSync } from "node:fs";

const ref = JSON.parse(readFileSync(new URL("./reference.json", import.meta.url), "utf8"));

function runBaseline(tie, writes) {
  let state = null;
  const flags = [], seen = [];
  for (const [rank, value] of writes) {
    const accepted = state === null ||
      (tie ? rank >= state[0] : rank > state[0]);
    if (accepted) state = [rank, value];
    flags.push(accepted);
    seen.push(state[1]);
  }
  return [flags, state, seen];
}

function runEntry(tie, writes) {
  let state = null;
  const flags = [], values = [];
  for (const [rank, value] of writes) {
    const accepted = state === null ||
      (tie ? rank >= state[0] : rank > state[0]);
    if (accepted) state = [rank, value];
    flags.push(accepted);
    values.push(state[1]);
  }
  return [flags, state, values];
}

function runTieAsStrict(tie, writes) {
  let state = null;
  const flags = [], seen = [];
  for (const [rank, value] of writes) {
    const accepted = state === null || rank > state[0];
    if (accepted) state = [rank, value];
    flags.push(accepted);
    seen.push(state[1]);
  }
  return [flags, state, seen];
}

function runOfferedValue(tie, writes) {
  let state = null;
  const flags = [], seen = [];
  for (const [rank, value] of writes) {
    const accepted = state === null ||
      (tie ? rank >= state[0] : rank > state[0]);
    if (accepted) state = [rank, value];
    flags.push(accepted);
    seen.push(value);
  }
  return [flags, state, seen];
}

function same(got, row) {
  const [flags, state, seen] = got;
  if (!state) return false;
  const flagsOk = flags.length === row.flags.length && flags.every((f, i) => f === row.flags[i]);
  if (row.name === "unsafe") {
    // Decimal strings stay exact. JS Number already rounded the reconstructed pair.
    const stateOk = String(state[0]) === row.state_dec[0] && String(state[1]) === row.state_dec[1];
    const seenOk = seen.length === row.seen_dec.length && seen.every((v, i) => String(v) === row.seen_dec[i]);
    return flagsOk && stateOk && seenOk;
  }
  return flagsOk
    && state[0] === row.state[0]
    && state[1] === row.state[1]
    && seen.length === row.seen.length
    && seen.every((v, i) => v === row.seen[i]);
}

function misses(fn, rows) {
  return rows.filter((row) => !same(fn(row.tie, row.writes), row))
    .map((row) => row.name + (row.tie ? " tie" : " strict"));
}

const finite = ref.filter((row) => row.name !== "unsafe");
const unsafe = ref.filter((row) => row.name === "unsafe");
let failed = 0;
function expect(label, cond) {
  console.log(cond ? "PASS" : "FAIL", label);
  if (!cond) failed += 1;
}

for (const [label, fn] of [["baseline", runBaseline], ["entry", runEntry]]) {
  const bad = misses(fn, finite);
  expect(`${label} matches python on printed and held-out rows`, bad.length === 0);
  const unsafeBad = misses(fn, unsafe);
  expect(`${label} diverges from python past the safe integer (${unsafeBad.join(",")})`, unsafeBad.length === 2);
}

const tieBroken = misses(runTieAsStrict, finite);
expect("tie-as-strict misses retry tie and held1 tie", tieBroken.includes("retry tie") && tieBroken.includes("held1 tie"));
expect(
  "tie-as-strict still matches every strict row",
  finite.filter((row) => !row.tie).every((row) => same(runTieAsStrict(false, row.writes), row)),
);

const offered = misses(runOfferedValue, finite);
expect("offered-value misses hidden strict", offered.includes("hidden strict"));
const retryStrict = finite.find((row) => row.name === "retry" && !row.tie);
expect("offered-value still matches retry strict", same(runOfferedValue(false, retryStrict.writes), retryStrict));

const quoted = [
  ["held1", false, "10010", [0, 2], [2, 2, 2, 2, 2]],
  ["held1", true, "11011", [0, 9], [2, 2, 2, 2, 9]],
  ["held2", false, "1000", [3, 5], [5, 5, 5, 5]],
  ["held2", true, "1001", [3, 5], [5, 5, 5, 5]],
];
for (const [name, tie, bits, state, seen] of quoted) {
  const row = finite.find((item) => item.name === name && item.tie === tie);
  const bitOk = row.flags.map((flag) => (flag ? "1" : "0")).join("") === bits;
  const stateOk = row.state[0] === state[0] && row.state[1] === state[1];
  const seenOk = row.seen.length === seen.length && row.seen.every((value, i) => value === seen[i]);
  expect(`quoted ${name} ${tie ? "tie" : "strict"}`, bitOk && stateOk && seenOk);
}

const pyUnsafe = unsafe.find((row) => !row.tie);
const jsUnsafe = runBaseline(false, pyUnsafe.writes);
console.log("unsafe strict python", JSON.stringify({ flags: pyUnsafe.flags, state: pyUnsafe.state_dec, seen: pyUnsafe.seen_dec }));
console.log("unsafe strict js", JSON.stringify({ flags: jsUnsafe[0], state: jsUnsafe[1], seen: jsUnsafe[2] }));
if (failed) process.exit(1);
console.log("ok");
