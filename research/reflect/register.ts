// Collect aligned traces from the production register under controlled inputs.
// Witness mode simulates a caller bypassing set. The register itself is unmodified.
import { LwwRegister } from "../../src/kernel/lww.ts";
import { hlcToString, type Hlc } from "../../src/kernel/hlc.ts";

function stamp(physical: number, logical = 0, replicaId = "a"): Hlc {
  return { physical, logical, replicaId };
}

function trial(value: string, clock: Hlc, skipSame = false) {
  const reg = new LwwRegister<string>();
  reg.set("A", stamp(10));
  const accepted = skipSame && reg.value === value ? false : reg.set(value, clock);
  const visible = reg.value!;
  const winner = hlcToString(reg.hlc!);
  const later = reg.set("C", stamp(15, 0, "m"));
  return { visible, accepted, winner, later, final: reg.value };
}

const mode = process.argv[2] ?? "base";
if (mode === "witness") {
  console.log(JSON.stringify({
    ordinary: trial("A", stamp(20)), skipped: trial("A", stamp(20), true),
  }));
} else {
  if (!["base", "challenge", "physical", "clock", "clock-check"].includes(mode))
    throw new Error("Expected base, challenge, physical, clock, clock-check or witness");
  const clocks = [stamp(5), stamp(20)];
  if (mode !== "base")
    clocks.push(stamp(12), stamp(15), stamp(15, 0, "z"), stamp(15, 1));
  // An additional stale delivery must leave the same incumbent as stamp(5).
  if (mode === "clock-check") clocks.push(stamp(7));
  const rows = ["A","B"].flatMap(value => clocks.map(clock => {
    const t = trial(value, clock);
    let right = t.accepted ? "accepted" : "ignored";
    if (mode === "physical") right = String(t.accepted ? clock.physical : 10);
    if (mode === "clock" || mode === "clock-check") right = t.winner;
    return {
      id: value + "@" + hlcToString(clock),
      context: value === "A" ? "repeat" : "different",
      left: t.visible, right,
      answer: t.later ? "wins" : "loses",
    };
  }));
  console.log(JSON.stringify(rows));
}
