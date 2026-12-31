// Every rule in lib.ts gets a contrast pair: two atlases that differ in one
// detail and must get different named statuses. A rule only ever seen to pass
// cannot be told from one that cannot fail. See src/testkit/discriminate.ts.
//
// The atlas here is built in memory. No proof checker runs and no disk is read.

import { describe, expect, test } from "bun:test";
import { discriminate } from "../../src/testkit/discriminate.ts";
import { resolve } from "node:path";
import { evaluate, findDecl, loadWorld, makeRecord, type Entry, type World } from "./lib.ts";
import { classifyAntt, classifyLean, classifyRejection } from "./replay.ts";

const FILE = "m/M.lean";
const c = (name: string) => ({ file: FILE, name });
const DECLS = [
  "startA", "tickA", "resetA", "dueA",
  "startB", "tickB", "resetB", "dueB",
  "startR", "tickR", "resetR", "flushR", "dueR", "hiddenR",
  "toB", "fromB", "start_ok", "tick_ok", "reset_ok", "due_ok", "there", "back",
  "toBad", "bad_fails", "other_lemma",
  "shadow", "shadow_start", "shadow_tick", "shadow_reset", "shadow_flush", "shadow_due",
  "shadow_covers", "same_shadow", "apart", "shadow_bad", "shadow_bad_fails",
  "embed", "embed_start", "embed_tick", "embed_reset", "embed_due", "embed_back", "unreached",
  "embed_bad", "embed_bad_fails",
  "assoc", "unit", "due_fails",
];
const source = () => DECLS.map((d) => `theorem ${d} : True := trivial\n`).join("\n");

const machine = (id: string, sfx: string, extra: Entry = {}): Entry => ({
  type: "machine",
  id,
  title: id,
  caller: "the test",
  state: "Nat",
  start: c(`start${sfx}`),
  steps: { tick: c(`tick${sfx}`), reset: c(`reset${sfx}`) },
  reads: { due: c(`due${sfx}`) },
  left_out: [],
  ...extra,
});

const refuted = (id: string, kind: string, from: string, to: string, mapping: string, witness: string): Entry => ({
  type: "edge",
  id,
  title: id,
  kind,
  from,
  to,
  mapping: c(mapping),
  refuted: { obligation: "step:tick", witness: c(witness) },
});

/** A small atlas in which every entry is sound. */
function base(): World {
  const rich = machine("rich", "R");
  rich.steps.flush = c("flushR");
  rich.reads.hidden = c("hiddenR");
  const entries: Record<string, Entry> = {
    a: machine("a", "A"),
    b: machine("b", "B"),
    rich,
    "a-b": {
      type: "edge", id: "a-b", title: "a to b", kind: "isomorphic", from: "a", to: "b",
      mapping: c("toB"), inverse: c("fromB"), start: c("start_ok"),
      steps: { tick: { to: "tick", proof: c("tick_ok") }, reset: { to: "reset", proof: c("reset_ok") } },
      reads: { due: { to: "due", proof: c("due_ok") } },
      round_trips: { source: c("there"), target: c("back") },
      mutants: ["a-b-bad"],
    },
    "a-b-bad": refuted("a-b-bad", "isomorphic", "a", "b", "toBad", "bad_fails"),
    "rich-b": {
      type: "edge", id: "rich-b", title: "rich to b", kind: "projection", from: "rich", to: "b",
      mapping: c("shadow"), start: c("shadow_start"),
      steps: {
        tick: { to: "tick", proof: c("shadow_tick") },
        reset: { to: "reset", proof: c("shadow_reset") },
        flush: { to: "unchanged", proof: c("shadow_flush") },
      },
      reads: { due: { to: "due", proof: c("shadow_due") } },
      covers: c("shadow_covers"),
      merged: { same_shadow: c("same_shadow"), told_apart: { by: "hidden", proof: c("apart") } },
      mutants: ["rich-b-bad"],
    },
    "rich-b-bad": refuted("rich-b-bad", "projection", "rich", "b", "shadow_bad", "shadow_bad_fails"),
    "a-rich": {
      type: "edge", id: "a-rich", title: "a in rich", kind: "embedding", from: "a", to: "rich",
      mapping: c("embed"), start: c("embed_start"),
      steps: { tick: { to: "tick", proof: c("embed_tick") }, reset: { to: "reset", proof: c("embed_reset") } },
      reads: { due: { to: "due", proof: c("embed_due") } },
      round_trips: { source: c("embed_back") },
      unreached: c("unreached"),
      mutants: ["a-rich-bad"],
    },
    "a-rich-bad": refuted("a-rich-bad", "embedding", "a", "rich", "embed_bad", "embed_bad_fails"),
    s: { type: "structure", id: "s", title: "s", steps: ["combine", "empty"], laws: { regroupable: "…", "has-an-empty": "…" } },
    s2: {
      type: "structure", id: "s2", title: "s2", steps: ["combine", "empty"],
      laws: { regroupable: "…", "has-an-empty": "…", reorderable: "…" },
    },
    "a-fits-s": {
      type: "edge", id: "a-fits-s", title: "a fits s", kind: "fits", from: "a", to: "s",
      binds: { combine: "tick", empty: "start" },
      laws: { regroupable: [c("assoc")], "has-an-empty": [c("unit")] },
    },
    "s2-extends-s": { type: "edge", id: "s2-extends-s", title: "s2 extends s", kind: "extends", from: "s2", to: "s" },
    "a-due-view": {
      type: "edge", id: "a-due-view", title: "due is not enough state", kind: "projection", from: "a", view: "due",
      refuted: { obligation: "step:tick", witness: c("due_fails") },
    },
    "a-tests-b": {
      type: "edge", id: "a-tests-b", title: "a agrees with b on tests", kind: "agrees-on-tests", from: "a", to: "b",
      tests: { command: "true", record: "m/record.txt" },
    },
  };
  return {
    entries,
    sources: { files: { [FILE]: { checker: "lean", toolchain: "t1" } }, projects: {} },
    files: { [FILE]: source(), "m/record.txt": "", "m/anchor.txt": "", "m/src.ts": "" },
    projectFiles: {},
    replay: {},
  };
}

function stamp(w: World): void {
  for (const id of Object.keys(w.entries)) w.replay[id] = makeRecord(w, id);
}

type Case = { id: string; before?: (w: World) => void; after?: (w: World) => void };
/** `before` runs ahead of replay, `after` follows it. */
function run(k: Case) {
  const w = base();
  k.before?.(w);
  stamp(w);
  k.after?.(w);
  const report = evaluate(w);
  return { report, entry: report.entries.find((e) => e.id === k.id)! };
}
const status = (k: Case) => run(k).entry.status;
const reasons = (k: Case) => run(k).entry.reasons.join("\n");
const anchor = (w: World) => {
  for (const m of ["a", "b", "rich"]) w.entries[m]!.anchor = { source: "m/src.ts", command: "true", record: "m/anchor.txt" };
};

describe("the base atlas is sound, so each pair below differs by its one detail", () => {
  test("every status in the base atlas is named and none is urgent", () => {
    const { report } = run({ id: "a" });
    const by = Object.fromEntries(report.entries.map((e) => [e.id, e.status]));
    expect(by).toEqual({
      a: "model-only", b: "model-only", rich: "model-only",
      "a-b": "model-only", "rich-b": "model-only", "a-rich": "model-only",
      "a-b-bad": "refuted", "rich-b-bad": "refuted", "a-rich-bad": "refuted", "a-due-view": "refuted",
      "a-fits-s": "model-only", "a-tests-b": "model-only",
      s: "declared", s2: "declared", "s2-extends-s": "declared",
    });
    expect(report.exit).toBe(0);
  });
});

describe("three kinds of entry", () => {
  test("an edge that names a machine not in the atlas is incomplete, and the id is named", async () => {
    const missing: Case = { id: "a-b", before: (w) => void (w.entries["a-b"]!.from = "nowhere") };
    await discriminate({ name: "edge names a missing machine", verdict: status, cases: { "model-only": { id: "a-b" }, incomplete: missing } });
    expect(reasons(missing)).toContain("nowhere");
  });

  test("an unknown field is refused, and the field is named", async () => {
    const extra: Case = { id: "a-b", before: (w) => void (w.entries["a-b"]!.lines = 12) };
    await discriminate({ name: "hand-written count", verdict: status, cases: { "model-only": { id: "a-b" }, incomplete: extra } });
    expect(reasons(extra)).toContain("a-b.lines");
  });

  test("an entry filed under another id is incomplete", async () => {
    await discriminate({
      name: "id mismatch", verdict: status,
      cases: { "model-only": { id: "a" }, incomplete: { id: "a", before: (w) => void (w.entries.a!.id = "z") } },
    });
  });
});

describe("a citation names a declaration", () => {
  test("a renamed lemma makes the edge incomplete, and the lemma is named", async () => {
    const renamed: Case = { id: "a-b", before: (w) => void (w.files[FILE] = w.files[FILE]!.replace("theorem tick_ok", "theorem tick_fine")) };
    await discriminate({ name: "renamed lemma", verdict: status, cases: { "model-only": { id: "a-b" }, incomplete: renamed } });
    expect(reasons(renamed)).toContain("tick_ok");
  });

  test("a file with no checker in sources.json cannot be cited", async () => {
    await discriminate({
      name: "no checker for the cited file", verdict: status,
      cases: { "model-only": { id: "a" }, incomplete: { id: "a", before: (w) => void delete w.sources.files[FILE] } },
    });
  });

  test("findDecl tells a proof from an axiom, and a name from its prefix", async () => {
    const src = "theorem tick_ok : True := trivial\n\naxiom tick_free : False\n\ntheorem tick_okay :\n    True := by\n  trivial\n";
    await discriminate({
      name: "what counts as a declaration",
      verdict: (name: string) => {
        const s = findDecl(src, name, "lean");
        return s ? `lines-${s.start}-to-${s.end}` : "absent";
      },
      cases: { "lines-1-to-1": "tick_ok", "lines-5-to-7": "tick_okay", absent: "tick_free" },
    });
    expect(findDecl("pub tick-hom : (p : Phase) → A\ntick-hom p0 = refl\n\nabbrev pub toBits : Phase\n", "tick-hom", "antt")).toEqual({ start: 1, end: 2 });
    expect(findDecl("pub tick-hom : A\n", "tick", "antt")).toBeNull();
  });
});

describe("a machine states its anchor", () => {
  test("with no anchor an edge is model-only; with every machine anchored it is checked", async () => {
    await discriminate({
      name: "anchor", verdict: status,
      cases: { "model-only": { id: "a-b" }, checked: { id: "a-b", before: anchor } },
    });
  });

  test("one unanchored machine in the closure is enough to withhold checked", async () => {
    const oneLeft: Case = { id: "a-b", before: (w) => (anchor(w), void delete w.entries.b!.anchor) };
    expect(status(oneLeft)).toBe("model-only");
    expect(reasons(oneLeft)).toContain("no anchor: b");
  });
});

describe("an edge's kind is bounded by its evidence", () => {
  const drop = (id: string, path: string[]): Case => ({
    id,
    before: (w) => {
      let o = w.entries[id]!;
      for (const k of path.slice(0, -1)) o = o[k];
      delete o[path.at(-1)!];
    },
  });

  test("an isomorphic edge that omits one step is incomplete, and the step is named", async () => {
    const k = drop("a-b", ["steps", "reset"]);
    await discriminate({ name: "isomorphic omits a step", verdict: status, cases: { "model-only": { id: "a-b" }, incomplete: k } });
    expect(reasons(k)).toContain("reset");
  });

  test("two source steps onto one target step leave a target step unreached", async () => {
    const k: Case = { id: "a-b", before: (w) => void (w.entries["a-b"]!.steps.reset.to = "tick") };
    await discriminate({ name: "target step unreached", verdict: status, cases: { "model-only": { id: "a-b" }, incomplete: k } });
    expect(reasons(k)).toContain("the target step reset is not reached");
  });

  test("an isomorphic edge needs both round trips", async () => {
    await discriminate({
      name: "one round trip is not isomorphic", verdict: status,
      cases: { "model-only": { id: "a-b" }, incomplete: drop("a-b", ["round_trips", "target"]) },
    });
  });

  test("a merging map with no proof of coverage is not a projection, and covers is named", async () => {
    const k = drop("rich-b", ["covers"]);
    await discriminate({ name: "projection without coverage", verdict: status, cases: { "model-only": { id: "rich-b" }, incomplete: k } });
    expect(reasons(k)).toContain("covers");
  });

  test("a projection must map every source step, though it may map one to unchanged", async () => {
    await discriminate({
      name: "projection omits a source step", verdict: status,
      cases: { "model-only": { id: "rich-b" }, incomplete: drop("rich-b", ["steps", "flush"]) },
    });
  });

  test("unchanged is a projection's word: an isomorphic edge may not use it", async () => {
    await discriminate({
      name: "unchanged outside a projection", verdict: status,
      cases: {
        "model-only": { id: "a-b" },
        incomplete: { id: "a-b", before: (w) => void (w.entries["a-b"]!.steps.reset.to = "unchanged") },
      },
    });
  });

  test("an embedding needs an unreached state of the whole", async () => {
    await discriminate({
      name: "embedding without an unreached state", verdict: status,
      cases: { "model-only": { id: "a-rich" }, incomplete: drop("a-rich", ["unreached"]) },
    });
  });

  test("only an isomorphic edge may claim use as an equality", async () => {
    const claim = (id: string): Case => ({ id, before: (w) => void (w.entries[id]!.as_equality = [c("other_lemma")]) });
    await discriminate({
      name: "as_equality", verdict: status,
      cases: { "model-only": claim("a-b"), incomplete: claim("rich-b") },
    });
    expect(run(claim("a-b")).entry.as_equality).toBe(true);
  });

  test("a fits edge needs a proof for every law, and the law is named", async () => {
    const k = drop("a-fits-s", ["laws", "has-an-empty"]);
    await discriminate({ name: "fits omits a law", verdict: status, cases: { "model-only": { id: "a-fits-s" }, incomplete: k } });
    expect(reasons(k)).toContain("has-an-empty");
  });

  test("extends holds by law name or by proof, and fails on a law with neither", async () => {
    const lost: Case = { id: "s2-extends-s", before: (w) => void delete w.entries.s2!.laws.regroupable };
    await discriminate({
      name: "extends", verdict: status,
      cases: {
        declared: { id: "s2-extends-s" },
        incomplete: lost,
        // A proof between two structures involves no machine, so there is nothing to anchor.
        checked: { id: "s2-extends-s", before: (w) => (lost.before!(w), void (w.entries["s2-extends-s"]!.laws = { regroupable: [c("assoc")] })) },
      },
    });
  });

  test("agrees-on-tests carries no crossing results", async () => {
    await discriminate({
      name: "tests move no proof", verdict: status,
      cases: {
        "model-only": { id: "a-tests-b" },
        incomplete: { id: "a-tests-b", before: (w) => void (w.entries["a-tests-b"]!.crossed = { r: c("other_lemma") }) },
      },
    });
  });
});

describe("a merged pair is told apart outside the shadow", () => {
  const by = (who: string): Case => ({ id: "rich-b", before: (w) => void (w.entries["rich-b"]!.merged.told_apart.by = who) });

  test("a hidden read or the state may tell the pair apart; a kept read or an unknown read may not", async () => {
    await discriminate({
      name: "the observer of a merged pair",
      verdict: (k: Case) => {
        const r = run(k).entry;
        if (r.status !== "incomplete") return r.status;
        return r.reasons.some((x) => x.includes("refutes the projection")) ? "incomplete-kept-read" : "incomplete-not-a-read";
      },
      cases: { "model-only": by("hidden"), "incomplete-kept-read": by("due"), "incomplete-not-a-read": by("nothing") },
    });
    expect(status(by("state"))).toBe("model-only");
  });
});

describe("a mapping is shown to be able to fail", () => {
  test("an edge with no mutant, a missing mutant, or a mutant between other machines is incomplete", async () => {
    await discriminate({
      name: "the mutant",
      verdict: (k: Case) => {
        const r = run(k).entry;
        if (r.status !== "incomplete") return r.status;
        if (r.reasons.some((x) => x.includes("no mutant"))) return "incomplete-none";
        if (r.reasons.some((x) => x.includes("not in the atlas"))) return "incomplete-missing";
        if (r.reasons.some((x) => x.includes("not between"))) return "incomplete-other-machines";
        return "incomplete-not-refuted";
      },
      cases: {
        "model-only": { id: "a-b" },
        "incomplete-none": { id: "a-b", before: (w) => void (w.entries["a-b"]!.mutants = []) },
        "incomplete-missing": { id: "a-b", before: (w) => void (w.entries["a-b"]!.mutants = ["gone"]) },
        "incomplete-other-machines": { id: "a-b", before: (w) => void (w.entries["a-b"]!.mutants = ["rich-b-bad"]) },
        "incomplete-not-refuted": { id: "a-b", before: (w) => void (w.entries["a-b"]!.mutants = ["a-due-view"]) },
      },
    });
  });

  test("a refuted mapping and a refuted view are kept and reported as refuted", () => {
    expect(status({ id: "a-b-bad" })).toBe("refuted");
    expect(status({ id: "a-due-view" })).toBe("refuted");
  });

  test("a refuted view must name a read of the source and a step it cannot carry", async () => {
    await discriminate({
      name: "the refuted view", verdict: status,
      cases: {
        refuted: { id: "a-due-view" },
        incomplete: { id: "a-due-view", before: (w) => void (w.entries["a-due-view"]!.view = "colour") },
      },
    });
    expect(status({ id: "a-due-view", before: (w) => void (w.entries["a-due-view"]!.refuted.obligation = "start") })).toBe("incomplete");
  });

  test("a refuted entry may not shelter behind mutants of its own", () => {
    expect(status({ id: "a-b-bad", before: (w) => void (w.entries["a-b-bad"]!.mutants = ["a-b-bad"]) })).toBe("incomplete");
  });
});

describe("checked means replayed and unchanged", () => {
  test("the same anchored edge is checked with a record and unreplayed without one", async () => {
    await discriminate({
      name: "replay record present or absent", verdict: status,
      cases: {
        checked: { id: "a-b", before: anchor },
        unreplayed: { id: "a-b", before: anchor, after: (w) => void delete w.replay["a-b"] },
      },
    });
  });

  test("repointing an obligation, editing a cited file, or changing the pin makes the record stale", async () => {
    await discriminate({
      name: "what invalidates a replay record",
      verdict: (k: Case) => {
        const r = run(k).entry;
        if (r.status !== "stale") return r.status;
        if (r.reasons.some((x) => x.includes("the entry or an entry it names changed"))) return "stale-entry";
        if (r.reasons.some((x) => x.includes("checker pinned"))) return "stale-pin";
        return r.reasons.some((x) => x.includes(`${FILE} changed`)) ? "stale-file" : "stale-other";
      },
      cases: {
        "model-only": { id: "a-b" },
        "stale-entry": { id: "a-b", after: (w) => void (w.entries["a-b"]!.steps.tick.proof = c("other_lemma")) },
        "stale-file": { id: "a-b", after: (w) => void (w.files[FILE] += "\n-- edited\n") },
        "stale-pin": { id: "a-b", after: (w) => void (w.sources.files[FILE] = { checker: "lean", toolchain: "t2" }) },
      },
    });
  });

  test("changing a machine makes every edge that names it stale", () => {
    expect(status({ id: "a-b", after: (w) => void w.entries.b!.left_out.push("payload") })).toBe("stale");
  });

  test("a record whose outcomes are not this entry's is stale, even with the right digest", () => {
    const k: Case = { id: "a-b", after: (w) => void w.replay["a-b"]!.outcomes.pop() };
    expect(status(k)).toBe("stale");
    expect(reasons(k)).toContain("not the ones this entry expects");
  });

  test("a record that says pass over a failed outcome is stale, not checked", () => {
    const k: Case = { id: "a-b", before: anchor, after: (w) => void (w.replay["a-b"]!.outcomes[0]!.seen = "compile failed") };
    expect(status(k)).toBe("stale");
  });

  test("a failed replay is replay-failed, and the outcome is named", async () => {
    const subject = `decl:${FILE}#tick_ok`;
    const failed: Case = { id: "a-b", after: (w) => void (w.replay["a-b"] = makeRecord(w, "a-b", { [subject]: "not found" })) };
    await discriminate({ name: "replay passed or failed", verdict: status, cases: { "model-only": { id: "a-b" }, "replay-failed": failed } });
    expect(reasons(failed)).toContain("tick_ok");
  });

  test("a refuted entry is refuted while fresh and stale after its witness file changes, and so is the edge that names it", async () => {
    const edited = (id: string): Case => ({ id, after: (w) => void (w.files[FILE] += "\n-- edited\n") });
    await discriminate({ name: "freshness before refuted", verdict: status, cases: { refuted: { id: "a-b-bad" }, stale: edited("a-b-bad") } });
    expect(status(edited("a-b"))).toBe("stale");
  });

  test("a mutant whose replay failed makes the edge replay-failed, by name", () => {
    const k: Case = {
      id: "a-b",
      after: (w) => void (w.replay["a-b-bad"] = makeRecord(w, "a-b-bad", { [`decl:${FILE}#bad_fails`]: "not found" })),
    };
    expect(status(k)).toBe("replay-failed");
    expect(reasons(k)).toContain("a-b-bad");
  });

  test("an edge takes the most urgent status among the entries it names", async () => {
    await discriminate({
      name: "urgency through dependencies", verdict: status,
      cases: {
        "model-only": { id: "a-b" },
        unreplayed: { id: "a-b", after: (w) => void delete w.replay.b },
        stale: { id: "a-b", after: (w) => (delete w.replay.b, void (w.replay.a!.digest = "0")) },
        incomplete: { id: "a-b", before: (w) => void delete w.entries.b!.caller },
      },
    });
  });
});

describe("status is a named tag", () => {
  test("an entry that cites nothing is declared; a structure with a proved result is checked, having no machine to anchor", async () => {
    await discriminate({
      name: "declared", verdict: status,
      cases: { declared: { id: "s" }, checked: { id: "s", before: (w) => void (w.entries.s!.results = { r: c("assoc") }) } },
    });
  });

  test("the exit code is 1 exactly when some entry is urgent, and every tag is counted", async () => {
    await discriminate({
      name: "exit code",
      verdict: (k: Case) => `exit-${run(k).report.exit}`,
      cases: { "exit-0": { id: "a" }, "exit-1": { id: "a", after: (w) => void delete w.replay.rich } },
    });
    const { report } = run({ id: "a" });
    expect(Object.values(report.counts).reduce((x, y) => x + y, 0)).toBe(report.entries.length);
    expect(Object.keys(report.counts).sort()).toEqual(
      ["checked", "declared", "incomplete", "model-only", "refuted", "replay-failed", "stale", "unreplayed"],
    );
  });

  test("line counts come from the cited declarations", () => {
    const { entry } = run({ id: "a-b" });
    expect(entry.cost).toEqual({ mapping: 2, obligations: 6, crossed: 0, priced_against: 0 });
    const longer = run({ id: "a-b", before: (w) => void (w.files[FILE] = w.files[FILE]!.replace("theorem tick_ok : True := trivial", "theorem tick_ok :\n    True := trivial")) });
    expect(longer.entry.cost!.obligations).toBe(7);
  });
});

// ------------------------------------------------------------------ replay
// The three functions that read a checker's output are pure, so they are
// tested here. Running Lean and AnTT themselves is replay.ts, not this suite.


describe("replay separates a rejection from a broken run", () => {
  test("a mutant is rejected only by exit 1 with the stated message", async () => {
    const message = "TypeMismatch.*false-comm";
    await discriminate({
      name: "how a project that must be rejected ended",
      verdict: ([exit, output]: [number, string]) => {
        const seen = classifyRejection(exit, output, message);
        if (seen === `rejected:${message}`) return "the-intended-rejection";
        if (seen === "admitted") return "admitted";
        return seen.startsWith("rejected") ? "another-rejection" : "checker-failed";
      },
      cases: {
        "the-intended-rejection": [1, "mutant/src/Lib.antt:28:16: TypeMismatch: in `false-comm`: expected"],
        admitted: [0, "3 declaration(s) admitted, 0 rejected"],
        "another-rejection": [1, "UnboundName: nonsense-name"],
        "checker-failed": [134, "TypeMismatch: in `false-comm` then a crash"],
      },
    });
  });

  test("a Lean declaration is admitted by name, never by the file compiling alone", async () => {
    const out = [
      "'tick_comm' does not depend on any axioms",
      "'join_sent' depends on axioms: [propext]",
      "'lazy' depends on axioms: [sorryAx]",
      "'leaning' depends on axioms: [propext, cheat]",
    ].join("\n");
    await discriminate({
      name: "what Lean said about one name",
      verdict: ([exit, name]: [number, string]) => {
        const seen = classifyLean(exit, out, [name])[name]!;
        if (seen === "admitted") return "admitted";
        if (seen.startsWith("rests on")) return seen.replace("rests on ", "rests-on-").replace(/[^\w-]/g, "");
        return seen.startsWith("not reported") ? "not-reported" : "did-not-compile";
      },
      cases: {
        admitted: [0, "tick_comm"],
        "rests-on-sorryAx": [0, "lazy"],
        "rests-on-cheat": [0, "leaning"],
        "not-reported": [0, "never_printed"],
        "did-not-compile": [1, "tick_comm"],
      },
    });
    expect(classifyLean(0, out, ["join_sent"]).join_sent).toBe("admitted");
  });

  test("an AnTT file is admitted only when the checker says that file has nothing rejected and no holes", async () => {
    await discriminate({
      name: "what AnTT said about one file",
      verdict: ([exit, output]: [number, string]) => (classifyAntt(exit, output, "src/Lib.antt") === "admitted" ? "admitted" : exit ? "not-admitted" : "not-reported-clean"),
      cases: {
        admitted: [0, "src/Lib.antt: 38 declaration(s) admitted, 0 rejected, 0 with holes"],
        "not-reported-clean": [0, "src/Lib.antt: 37 declaration(s) admitted, 0 rejected, 1 with holes"],
        "not-admitted": [1, "src/Lib.antt: 37 declaration(s) admitted, 1 rejected, 0 with holes"],
      },
    });
  });
});

// --------------------------------------------------------------- the atlas
// The entries in this repository. This fails with `stale` when a cited file
// changes and replay.ts has not been run since. That is its purpose.

describe("the atlas in this repository", () => {
  test("nothing is urgent, and each seed entry has the status its evidence earns", async () => {
    const report = evaluate(await loadWorld(resolve(import.meta.dir, "../..")));
    const urgent = report.entries.filter((e) => ["incomplete", "replay-failed", "stale", "unreplayed"].includes(e.status));
    expect(urgent.map((e) => `${e.id}: ${e.status}: ${e.reasons.join("; ")}`)).toEqual([]);
    const by = Object.fromEntries(report.entries.map((e) => [e.id, e.status]));
    expect(by["phase-to-bits"]).toBe("model-only");
    expect(by["phase-to-bits-antt"]).toBe("model-only");
    expect(by["rank-to-sentinel"]).toBe("model-only");
    expect(by["rank-to-raw"]).toBe("model-only");
    expect(by["phase-to-bits-swapped"]).toBe("refuted");
    expect(by["phase-to-bits-swapped-antt"]).toBe("refuted");
    expect(by["phase-due-view"]).toBe("refuted");
    expect(by["regroupable-with-empty"]).toBe("declared");
    // No machine here is anchored to running code, so nothing may claim checked.
    expect(report.counts.checked).toBe(0);
    expect(report.entries.find((e) => e.id === "phase-to-bits-antt")!.as_equality).toBe(true);
  });
});
