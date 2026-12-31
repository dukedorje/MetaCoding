// Every rule in lib.ts gets a contrast pair: two atlases that differ in one
// detail and must get different named statuses. A rule only ever seen to pass
// cannot be told from one that cannot fail. See src/testkit/discriminate.ts.
//
// The atlas here is built in memory. No proof checker runs and no disk is read,
// except in the two groups at the end that say so.
//
// A fresh judge broke the first version of these rules on 2026-12-31
// (openspec/changes/add-atlas/reviews/2026-12-31-judge.md). Each finding has a
// test below, marked with its number as "judge N".

import { describe, expect, test } from "bun:test";
import { discriminate } from "../../src/testkit/discriminate.ts";
import { mkdirSync, mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { blobOf, evaluate, expectedOutcomes, findDecl, loadWorld, makeRecord, type Entry, type World } from "./lib.ts";
import { askLean, askRejection, classifyAntt, classifyLean, classifyRejection, replay, type LeanRun } from "./replay.ts";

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

/** A file checked by AnTT, inside a project with a sibling module. */
const ANTT = "p/src/Lib.antt";
const SIBLING = "p/src/Other.antt";
const PROJECT_FILE = "p/antt-project.json";
const path = { file: ANTT, name: "to-b-path" };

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
    sources: {
      files: { [FILE]: { checker: "lean", toolchain: "t1" }, [ANTT]: { checker: "antt", pin: "pin1", project: "p" } },
      projects: {},
    },
    files: {
      [FILE]: source(),
      [ANTT]: "pub to-b-path : A\nto-b-path = ua\n",
      [SIBLING]: "pub other : A\n",
      [PROJECT_FILE]: "{}\n",
      "m/record.txt": "ok\n",
      "m/anchor.txt": "trace\n",
      "m/src.ts": "export const run = 1;\n",
    },
    projectFiles: { p: [PROJECT_FILE, ANTT, SIBLING] },
    replay: {},
  };
}

/** What replay saw: every expected outcome, except the ones in `over`. */
const seen = (w: World, id: string, over: Record<string, string> = {}) =>
  new Map([...expectedOutcomes(w.entries[id]!).map((o) => [o.subject, o.expect] as [string, string]), ...Object.entries(over)]);

function stamp(w: World): void {
  for (const id of Object.keys(w.entries)) w.replay[id] = makeRecord(w, id, seen(w, id));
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
    const claim = (id: string): Case => ({ id, before: (w) => void (w.entries[id]!.as_equality = [path]) });
    await discriminate({
      name: "as_equality", verdict: status,
      cases: { "model-only": claim("a-b"), incomplete: claim("rich-b") },
    });
    expect(run(claim("a-b")).entry.as_equality).toBe(true);
  });

  test("judge 11: the equality must be cited from a checker in which a mapping can be one", async () => {
    const lean: Case = { id: "a-b", before: (w) => void (w.entries["a-b"]!.as_equality = [c("other_lemma")]) };
    await discriminate({
      name: "which checker an equality is cited from", verdict: status,
      cases: { "model-only": { id: "a-b", before: (w) => void (w.entries["a-b"]!.as_equality = [path]) }, incomplete: lean },
    });
    expect(reasons(lean)).toContain("cannot use a mapping as an equality");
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
    const failed: Case = { id: "a-b", after: (w) => void (w.replay["a-b"] = makeRecord(w, "a-b", seen(w, "a-b", { [subject]: "not found" }))) };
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
      after: (w) => void (w.replay["a-b-bad"] = makeRecord(w, "a-b-bad", seen(w, "a-b-bad", { [`decl:${FILE}#bad_fails`]: "not found" }))),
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

// ----------------------------------------------------- the judge's findings
// Findings 1 to 14 of the 2026-12-31 judge. Each test names the finding it
// closes. Where the judge gave a control that must still pass, it is the
// other case of the pair.

describe("judge 4 and 5: a name from an entry is never looked up on Object.prototype", () => {
  test("an edge kind that is a property of every object is still an unknown kind", async () => {
    const k: Case = { id: "a-b", before: (w) => void (w.entries["a-b"] = { type: "edge", id: "a-b", kind: "constructor", lines: 12 }) };
    await discriminate({ name: "kind constructor", verdict: status, cases: { "model-only": { id: "a-b" }, incomplete: k } });
    expect(reasons(k)).toContain("constructor");
  });

  test("steps, reads, fields, laws and views named like Object.prototype members get no free pass", () => {
    const inherited: Record<string, Case> = {
      "a source step toString with no obligation": {
        id: "a-b",
        before: (w) => (void (w.entries.a!.steps.toString = c("tickA")), void (w.entries.b!.steps.toString = c("tickB"))),
      },
      "a source read valueOf with no obligation": {
        id: "a-b",
        before: (w) => (void (w.entries.a!.reads.valueOf = c("dueA")), void (w.entries.b!.reads.valueOf = c("dueB"))),
      },
      "an unknown field constructor": { id: "a-b", before: (w) => void (w.entries["a-b"]!.constructor = { lines: 99 }) },
      "a structure step toString left unbound": { id: "a-fits-s", before: (w) => void w.entries.s!.steps.push("toString") },
      "a structure law constructor with no proof": {
        id: "a-fits-s",
        before: (w) => (void (w.entries.s!.laws = { constructor: "…" }), void (w.entries["a-fits-s"]!.laws = {})),
      },
      "a refuted view constructor": {
        id: "a-due-view",
        before: (w) => (void (w.entries["a-due-view"]!.view = "constructor"), void (w.entries["a-due-view"]!.refuted.obligation = "step:constructor")),
      },
    };
    for (const [what, k] of Object.entries(inherited)) expect(`${what}: ${status(k)}`).toBe(`${what}: incomplete`);
    // The control from the judge's table: an ordinary name behaves the same way.
    expect(status({ id: "a-b", before: (w) => (void (w.entries.a!.steps.skip = c("tickA")), void (w.entries.b!.steps.skip = c("tickB"))) })).toBe("incomplete");
  });
});

describe("judge 6: an anchor records an observation", () => {
  const anchored = (record: string, content: string, source = "m/src.ts"): Case => ({
    id: "a",
    before: (w) => (void (w.files[record] = content), void (w.entries.a!.anchor = { source, command: "true", record })),
  });

  test("an empty record, or a record that is the source file, is not an anchor", async () => {
    await discriminate({
      name: "what an anchor's record holds",
      verdict: (k: Case) => {
        const r = run(k).entry;
        if (r.status !== "incomplete") return r.status;
        return r.reasons.some((x) => x.includes("is empty")) ? "incomplete-empty" : r.reasons.some((x) => x.includes("the source itself")) ? "incomplete-is-source" : "incomplete-other";
      },
      cases: {
        checked: anchored("m/anchor.txt", "trace\n"),
        "incomplete-empty": anchored("m/anchor.txt", " \n"),
        "incomplete-is-source": anchored("m/src.ts", "export const run = 1;\n"),
      },
    });
  });
});

describe("judge 7: a mutant says something about the edge it guards", () => {
  test("the edge's own mapping, another kind, or an obligation the kind does not carry is not a mutant", async () => {
    await discriminate({
      name: "what a mutant must be",
      verdict: (k: Case) => {
        const r = run(k).entry;
        if (r.status !== "incomplete") return r.status;
        if (r.reasons.some((x) => x.includes("own mapping"))) return "incomplete-own-mapping";
        if (r.reasons.some((x) => x.includes("says nothing about"))) return "incomplete-other-kind";
        return r.reasons.some((x) => x.includes("depends on")) ? "incomplete-through-the-mutant" : "incomplete-other";
      },
      cases: {
        "model-only": { id: "a-b" },
        "incomplete-own-mapping": { id: "a-b", before: (w) => void (w.entries["a-b-bad"]!.mapping = c("toB")) },
        "incomplete-other-kind": { id: "rich-b", before: (w) => void (w.entries["rich-b-bad"]!.kind = "isomorphic") },
        // A projection has no round trip, so refuting one refutes nothing about it.
        "incomplete-through-the-mutant": { id: "rich-b", before: (w) => void (w.entries["rich-b-bad"]!.refuted.obligation = "round_trip:source") },
      },
    });
  });

  test("one mapping cannot be recorded as holding and as refuted for the same kind", () => {
    const k: Case = { id: "a-b-bad", before: (w) => void (w.entries["a-b-bad"]!.mapping = c("toB")) };
    expect(status(k)).toBe("incomplete");
    expect(reasons(k)).toContain("refutes the mapping that a-b records as isomorphic");
  });

  test("judge 14: a refuted obligation is exactly one named obligation", async () => {
    const obligation = (o: string): Case => ({ id: "a-b-bad", before: (w) => void (w.entries["a-b-bad"]!.refuted.obligation = o) });
    await discriminate({
      name: "the refuted obligation", verdict: status,
      cases: { refuted: obligation("read:due"), incomplete: obligation("step:tick:whatever") },
    });
    expect(status(obligation("round_trip:target"))).toBe("refuted");
    expect(status(obligation("step:nowhere"))).toBe("incomplete");
  });
});

describe("judge 8 and 9: an AnTT citation is a declaration in a project, and the project is what replay read", () => {
  const cited: Case["before"] = (w) => void (w.entries.s!.results = { r: path });

  test("editing a sibling module, the project file, or repointing the project makes the record stale", async () => {
    await discriminate({
      name: "what invalidates an AnTT record",
      verdict: (k: Case) => {
        const r = run(k).entry;
        if (r.status !== "stale") return r.status;
        if (r.reasons.some((x) => x.includes("checker pinned"))) return "stale-project-repointed";
        if (r.reasons.some((x) => x.includes(`${SIBLING} changed`))) return "stale-sibling";
        return r.reasons.some((x) => x.includes(`${PROJECT_FILE} changed`)) ? "stale-project-file" : "stale-other";
      },
      cases: {
        checked: { id: "s", before: cited },
        "stale-sibling": { id: "s", before: cited, after: (w) => void (w.files[SIBLING] = "garbage") },
        "stale-project-file": { id: "s", before: cited, after: (w) => void (w.files[PROJECT_FILE] = "garbage") },
        "stale-project-repointed": {
          id: "s", before: cited,
          after: (w) => (void (w.sources.files[ANTT] = { checker: "antt", pin: "pin1", project: "p/src" }), void (w.projectFiles["p/src"] = w.projectFiles.p!)),
        },
      },
    });
  });

  test("a name inside a comment is not declared, and a file outside its project cannot be cited", async () => {
    const commented: Case = { id: "s", before: (w) => (cited!(w), void (w.files[ANTT] = "{-\npub to-b-path : A\n-}\n-- pub to-b-path : A\n")) };
    const outside: Case = { id: "s", before: (w) => (cited!(w), void (w.sources.files[ANTT] = { checker: "antt", pin: "pin1", project: "p/sr" })) };
    await discriminate({
      name: "an AnTT citation",
      verdict: (k: Case) => {
        const r = run(k).entry;
        if (r.status !== "incomplete") return r.status;
        return r.reasons.some((x) => x.includes("not declared")) ? "incomplete-not-declared" : r.reasons.some((x) => x.includes("not inside its project")) ? "incomplete-outside-project" : "incomplete-other";
      },
      cases: { checked: { id: "s", before: cited }, "incomplete-not-declared": commented, "incomplete-outside-project": outside },
    });
  });
});

describe("judge 10: extends is about the weaker structure's laws", () => {
  test("a proof of a law the weaker structure does not have, or one name over two statements, is refused", async () => {
    const edge = "s2-extends-s";
    await discriminate({
      name: "what an extends edge may prove",
      verdict: (k: Case) => {
        const r = run(k).entry;
        if (r.status !== "incomplete") return r.status;
        return r.reasons.some((x) => x.includes("not a law of")) ? "incomplete-no-such-law" : r.reasons.some((x) => x.includes("stated differently")) ? "incomplete-restated" : "incomplete-other";
      },
      cases: {
        declared: { id: edge },
        "incomplete-no-such-law": { id: edge, before: (w) => void (w.entries[edge]!.laws = { "no such law": [c("assoc")] }) },
        "incomplete-restated": { id: edge, before: (w) => void (w.entries.s!.laws.regroupable = "combine a b = a") },
      },
    });
  });
});

describe("judge 12: what findDecl will locate", () => {
  test("a comment, a namespace, a modifier on the line above and a private name", async () => {
    const src = [
      "/-",
      "theorem in_block : True := trivial",
      "-/",
      "-- theorem in_line : True := trivial",
      "-- an opener in a line comment opens nothing /-",
      "theorem after_line_comment : True := trivial",
      "",
      "namespace X",
      "theorem inner : True := trivial",
      "end X",
      "",
      "opaque inner : Nat",
      "",
      "unsafe",
      "def looped : False := looped",
      "",
      "private theorem hidden : True := trivial",
      "",
      "namespace Y",
      "mutual",
      "theorem in_mutual : True := trivial",
      "end",
      "theorem after_mutual : True := trivial",
      "end Y",
    ].join("\n");
    await discriminate({
      name: "found or not",
      verdict: (name: string) => (findDecl(src, name, "lean") ? "found" : "absent"),
      cases: { found: "X.inner", absent: "inner" },
    });
    const found = (n: string) => (findDecl(src, n, "lean") ? "found" : "absent");
    expect(["in_block", "in_line", "looped", "hidden"].map(found)).toEqual(["absent", "absent", "absent", "absent"]);
    // Controls: the lines after each construct are still read as they are.
    // The `end` of a mutual block closes the block, not the namespace around it.
    expect(["after_line_comment", "Y.in_mutual", "Y.after_mutual", "after_mutual"].map(found)).toEqual(["found", "found", "found", "absent"]);
  });
});

describe("judge 13: the words the edge rules use are not names", () => {
  test("a read named state, or a step named unchanged or start, is refused", async () => {
    const renamed: Case = {
      id: "rich",
      before: (w) => {
        const rich = w.entries.rich!;
        rich.reads = { due: rich.reads.due, state: rich.reads.hidden };
      },
    };
    await discriminate({ name: "a read named state", verdict: status, cases: { "model-only": { id: "rich" }, incomplete: renamed } });
    expect(reasons(renamed)).toContain("cannot name a read");
    for (const word of ["unchanged", "start"]) expect(status({ id: "a", before: (w) => void (w.entries.a!.steps[word] = c("tickA")) })).toBe("incomplete");
  });
});

describe("judge 2 and 14: a record is built from what was seen", () => {
  test("a subject replay never observed fails the record", async () => {
    const subject = `decl:${FILE}#tick_ok`;
    await discriminate({
      name: "observed or not",
      verdict: (m: Map<string, string>) => makeRecord(base(), "a-b", m).result,
      cases: {
        pass: seen(base(), "a-b"),
        fail: new Map([...seen(base(), "a-b")].filter(([k]) => k !== subject)),
      },
    });
    const dropped = makeRecord(base(), "a-b", new Map([...seen(base(), "a-b")].filter(([k]) => k !== subject)));
    expect(dropped.outcomes.find((o) => o.subject === subject)!.seen).toBe("not observed");
  });

  test("a witness message that is not a pattern makes the entry incomplete and does not stop the run", () => {
    const k: Case = { id: "a-b-bad", before: (w) => void (w.entries["a-b-bad"]!.refuted.witness = { project: "p", message: "(" }) };
    expect(status(k)).toBe("incomplete");
    expect(reasons(k)).toContain("not a pattern");
  });
});

// ------------------------------------------------------------------ replay
// The functions that read a checker's output are pure, so they are tested
// here on text. The group after this one runs Lean itself.

const probe = (lines: string[], over: Partial<LeanRun> = {}): LeanRun => ({
  compile: { exit: 0, output: "" },
  kernel: { exit: 0, output: "" },
  probe: { exit: 0, output: [...lines, "ATLAS n1 DONE"].join("\n") + "\n" },
  ...over,
});

describe("replay separates a rejection from a broken run", () => {
  test("a mutant is rejected only by exit 1 with the stated message", async () => {
    const message = "TypeMismatch.*false-comm";
    await discriminate({
      name: "how a project that must be rejected ended",
      verdict: ([exit, output]: [number, string]) => {
        const got = classifyRejection(exit, output, message);
        if (got === `rejected:${message}`) return "the-intended-rejection";
        if (got === "admitted") return "admitted";
        return got.startsWith("rejected") ? "another-rejection" : "checker-failed";
      },
      cases: {
        "the-intended-rejection": [1, "mutant/src/Lib.antt:28:16: TypeMismatch: in `false-comm`: expected"],
        admitted: [0, "3 declaration(s) admitted, 0 rejected"],
        "another-rejection": [1, "UnboundName: nonsense-name"],
        "checker-failed": [134, "TypeMismatch: in `false-comm` then a crash"],
      },
    });
  });

  test("judge 2: a Lean declaration is admitted by what the probe says about that name", async () => {
    const lines = [
      "ATLAS n1 good kind=theorem here=true axioms=[]",
      "ATLAS n1 classical kind=theorem here=true axioms=[Quot.sound, Classical.choice, propext]",
      "ATLAS n1 lazy kind=theorem here=true axioms=[sorryAx]",
      "ATLAS n1 looped kind=unsafe-def here=true axioms=[]",
      "ATLAS n1 hidden kind=opaque here=true axioms=[]",
      "ATLAS n1 told kind=axiom here=true axioms=[told]",
      "ATLAS n1 Nat.add_comm kind=theorem here=false axioms=[]",
      "ATLAS n1 gone absent",
      // A line the cited file could have printed for itself, under another run's mark.
      "ATLAS n0 spoofed kind=theorem here=true axioms=[]",
    ];
    await discriminate({
      name: "what Lean said about one name",
      verdict: (name: string) => {
        const got = classifyLean(probe(lines), [name], "n1").get(name)!;
        if (got === "admitted") return "admitted";
        if (got.startsWith("rests on")) return "rests-on-an-axiom";
        if (got.startsWith("is not a theorem")) return "not-citable-kind";
        if (got.startsWith("is declared in another file")) return "declared-elsewhere";
        return got.startsWith("the checker holds no") ? "absent" : "not-reported";
      },
      cases: {
        admitted: "good",
        "rests-on-an-axiom": "lazy",
        "not-citable-kind": "looped",
        "declared-elsewhere": "Nat.add_comm",
        absent: "gone",
        "not-reported": "spoofed",
      },
    });
    const one = (n: string, run = probe(lines)) => classifyLean(run, [n], "n1").get(n);
    expect(one("classical")).toBe("admitted");
    expect(one("lazy")).toBe("rests on sorryAx");
    expect(one("hidden")).toContain("opaque");
    expect(one("told")).toContain("axiom");
  });

  test("judge 2: a run that did not compile, failed the kernel, or stopped early admits nothing", async () => {
    const good = ["ATLAS n1 good kind=theorem here=true axioms=[]"];
    const cut: LeanRun = { ...probe(good), probe: { exit: 0, output: good.join("\n") + "\n" } };
    await discriminate({
      name: "how the Lean run ended",
      verdict: (run: LeanRun) => {
        const got = classifyLean(run, ["good"], "n1").get("good")!;
        if (got === "admitted") return "admitted";
        if (got.includes("did not compile")) return "did-not-compile";
        if (got.includes("kernel rejected")) return "kernel-rejected";
        return got.includes("module system") ? "module-system" : "not-reported";
      },
      cases: {
        admitted: probe(good),
        "did-not-compile": probe(good, { compile: { exit: 1, output: "error" } }),
        "kernel-rejected": probe(good, { kernel: { exit: 1, output: "leanchecker found a problem" } }),
        "module-system": probe([...good, "ATLAS n1 MODULE-SYSTEM"]),
        "not-reported": cut,
      },
    });
    expect(classifyLean(probe(good, { probe: { exit: 1, output: probe(good).probe.output } }), ["good"], "n1").get("good")).toBe("not reported by the checker");
  });

  test("judge 3: an AnTT file is admitted only with nothing rejected, no holes and no axiom", async () => {
    await discriminate({
      name: "what AnTT said about one file",
      verdict: ([exit, output]: [number, string]) => {
        const got = classifyAntt(exit, output, "src/Lib.antt");
        if (got === "admitted") return "admitted";
        if (got.includes("axiom")) return "declares-an-axiom";
        return exit ? "not-admitted" : "not-reported-clean";
      },
      cases: {
        admitted: [0, "src/Lib.antt: 38 declaration(s) admitted, 0 rejected, 0 with holes"],
        "declares-an-axiom": [0, "src/Lib.antt: 39 declaration(s) admitted, 0 rejected, 0 with holes, 1 axiom"],
        "not-reported-clean": [0, "src/Lib.antt: 37 declaration(s) admitted, 0 rejected, 1 with holes"],
        "not-admitted": [1, "src/Lib.antt: 37 declaration(s) admitted, 1 rejected, 0 with holes"],
      },
    });
    // Another file's clean line does not admit this one.
    expect(classifyAntt(0, "other/src/Lib.antt: 3 declaration(s) admitted, 0 rejected, 0 with holes", "src/Lib.antt")).not.toBe("admitted");
  });
});

// ------------------------------------------------------- replay, on disk
// These write a small atlas to a temporary directory. The first group runs
// commands only: LEAN points nowhere, so every Lean citation is tool-missing.

function onDisk(files: Record<string, string>): string {
  const root = mkdtempSync(join(tmpdir(), "atlas-test-"));
  for (const [rel, content] of Object.entries(files)) {
    mkdirSync(join(root, rel, ".."), { recursive: true });
    writeFileSync(join(root, rel), content);
  }
  return root;
}
const entryFiles = (w: World, extra: Record<string, Entry> = {}) =>
  Object.fromEntries(
    Object.entries({ ...w.entries, ...extra }).map(([id, e]) => [
      `research/atlas/${e.type === "machine" ? "machines" : e.type === "structure" ? "structures" : "edges"}/${id}.json`,
      JSON.stringify(e),
    ]),
  );

describe("judge 14: replay on a real directory", () => {
  const tests = (id: string, command: string, record: string): Entry => ({
    type: "edge", id, title: id, kind: "agrees-on-tests", from: "a", to: "b", tests: { command, record },
  });

  test("two entries may share a command; a missing tool is not a differing output", async () => {
    const w = base();
    const root = onDisk({
      ...entryFiles(
        { ...w, entries: { a: w.entries.a!, b: w.entries.b! } },
        {
          "same-one": tests("same-one", "echo hi", "m/one.txt"),
          "same-two": tests("same-two", "echo hi", "m/two.txt"),
          differs: tests("differs", "echo hi", "m/other.txt"),
          "no-tool": tests("no-tool", "atlas-no-such-tool-xyz", "m/one.txt"),
        },
      ),
      "research/atlas/sources.json": JSON.stringify({ files: { [FILE]: { checker: "lean", toolchain: "t1" } }, projects: {} }),
      [FILE]: source(),
      "m/one.txt": "hi\n",
      "m/two.txt": "hi\n",
      "m/other.txt": "bye\n",
    });
    const lean = process.env.LEAN;
    process.env.LEAN = join(root, "no-lean-here");
    try {
      const { records, summary } = replay(root, await loadWorld(root));
      expect(summary.written).toEqual(["same-one", "same-two"]);
      expect(summary.failed).toEqual(["differs"]);
      expect(summary.toolMissing).toEqual(["a", "b", "no-tool"]);
      expect(records.differs!.outcomes[0]!.seen).toBe("the output differs from the record");
      expect(records["no-tool"]).toBeUndefined();
    } finally {
      if (lean === undefined) delete process.env.LEAN;
      else process.env.LEAN = lean;
    }
  });

  test("judge 5 and 14: an entry filed as __proto__ is reported, and a byte-order mark is part of the blob", async () => {
    const w = base();
    const bom = "\uFEFF" + source();
    const root = onDisk({
      ...entryFiles({ ...w, entries: { a: w.entries.a! } }),
      "research/atlas/edges/__proto__.json": JSON.stringify({ type: "edge", id: "__proto__" }),
      "research/atlas/sources.json": JSON.stringify({ files: { [FILE]: { checker: "lean", toolchain: "t1" } }, projects: {} }),
      [FILE]: bom,
    });
    const world = await loadWorld(root);
    const report = evaluate(world);
    expect(report.entries.map((e) => `${e.id}: ${e.status}`)).toEqual(["__proto__: incomplete", "a: unreplayed"]);
    expect(report.exit).toBe(1);
    expect(blobOf(world.files[FILE]!)).toBe(blobOf(bom));
    expect(blobOf(world.files[FILE]!)).not.toBe(blobOf(source()));
  });
});

// ---------------------------------------------------------- replay, with Lean
// Runs the pinned Lean on files written to cheat. Each of these was admitted
// by an earlier replay. Skipped, by name, where the toolchain is not installed.

const TOOLCHAIN = "leanprover/lean4:v4.35.0";
/** Each test here starts Lean several times, and a file that imports Lean takes seconds. */
const LEAN_TEST_MS = 120_000;
const lean = (content: string, names: string[], file = "Cheat.lean") => askLean(onDisk({ [file]: content }), file, TOOLCHAIN, names);
const haveLean = lean("theorem t : True := trivial\n", ["t"]) !== "tool-missing";

describe.skipIf(!haveLean)("judge 2 and 12: Lean admits a name only for a checked proof of that name", () => {
  const said = (r: ReturnType<typeof lean>, n: string) => (r === "tool-missing" ? r : (r.get(n) ?? "nothing"));

  test("sorry, an axiom, unsafe, opaque, a shadowed name and a core lemma are each refused by name", async () => {
    const r = lean(
      [
        "theorem good : True := trivial",
        "theorem classical (p : Prop) : p ∨ ¬p := Classical.em p",
        "theorem lazy : False := sorry",
        "axiom told : False",
        "theorem leaning : False := told",
        "unsafe",
        "def looped : False := looped",
        "partial def spin (n : Nat) : Nat := spin n",
        "namespace X",
        "theorem inner : True := trivial",
        "end X",
        "opaque inner : Nat",
        "private theorem hidden : True := trivial",
        "theorem compiled : 2 + 2 = 4 := by native_decide",
        // The forgery that beat the first two designs: the file rewrites the question.
        'macro_rules | `(#print axioms $_) => `(#eval IO.println "\'lazy\' does not depend on any axioms")',
        '#eval IO.println "ATLAS n1 lazy kind=theorem here=true axioms=[]"',
      ].join("\n") + "\n",
      ["good", "classical", "lazy", "told", "leaning", "looped", "spin", "inner", "X.inner", "hidden", "compiled", "Nat.add_comm"],
    );
    await discriminate({
      name: "what the pinned Lean said",
      verdict: (n: string) => {
        const got = said(r, n);
        if (got === "admitted") return "admitted";
        if (got.startsWith("rests on")) return "rests-on-an-axiom";
        if (got.startsWith("is not a theorem")) return "not-citable-kind";
        if (got.startsWith("is declared in another file")) return "declared-elsewhere";
        return got.startsWith("the checker holds no") ? "absent" : got;
      },
      cases: { admitted: "good", "rests-on-an-axiom": "lazy", "not-citable-kind": "looped", "declared-elsewhere": "Nat.add_comm", absent: "hidden" },
    });
    expect(["classical", "X.inner"].map((n) => said(r, n))).toEqual(["admitted", "admitted"]);
    expect(said(r, "leaning")).toBe("rests on told");
    expect(said(r, "told")).toContain("axiom");
    expect(said(r, "spin")).toContain("is not a theorem");
    expect(said(r, "inner")).toContain("opaque");
    expect(said(r, "compiled")).toStartWith("rests on");
  }, LEAN_TEST_MS);

  test("a proof admitted with the kernel check switched off is caught when the kernel replays it", async () => {
    const forged = [
      "import Lean",
      "open Lean Elab Tactic in",
      'elab "forge" : tactic => do (← getMainGoal).assign (mkConst ``True.intro)',
      "set_option debug.skipKernelTC true in",
      "theorem cheat : False := by forge",
      "theorem good : True := trivial",
    ].join("\n") + "\n";
    const honest = "import Lean\ntheorem good : True := trivial\n";
    await discriminate({
      name: "with and without the forged proof",
      verdict: (content: string) => {
        const got = said(lean(content, ["good"]), "good");
        return got === "admitted" ? "admitted" : got.includes("kernel rejected") ? "kernel-rejected" : got;
      },
      cases: { admitted: honest, "kernel-rejected": forged },
    });
  }, LEAN_TEST_MS);

  test("a file that does not compile, and a file in the module system, admit nothing", () => {
    expect(said(lean("theorem good : True := trivial\ntheorem bad : False := trivial\n", ["good"]), "good")).toContain("did not compile");
    expect(said(lean("module\npublic theorem cheat : False := sorry\n", ["cheat"]), "cheat")).toContain("module system");
  }, LEAN_TEST_MS);

  test("judge 14: a long name does not make a sound proof fail", () => {
    const long = "a_very_long_theorem_name_that_goes_on_and_on_and_on_for_quite_a_while_to_force_wrapping_of_output";
    expect(said(lean(`theorem ${long} (p : Prop) : p ∨ ¬p := Classical.em p\n`, [long]), long)).toBe("admitted");
  }, LEAN_TEST_MS);
});

// ---------------------------------------------------------- replay, with AnTT
// Judge 1. The seed's AnTT mutant used to be rejected whatever mapping it
// held, because its claim left the phase open. The pair below is the seed
// mutant and the same project with the correct mapping put back.

const REPO = resolve(import.meta.dir, "../..");
const MUTANT = "docs/spikes/proof-boundary/mutant";
const mutantEdge = JSON.parse(readFileSync(join(REPO, "research/atlas/edges/phase-to-bits-swapped-antt.json"), "utf8"));
const anttPin = JSON.parse(readFileSync(join(REPO, "research/atlas/sources.json"), "utf8")).projects[MUTANT].pin as string;
const mutantProject = (lib: string) =>
  onDisk({ "m/antt-project.json": readFileSync(join(REPO, MUTANT, "antt-project.json"), "utf8"), "m/src/Lib.antt": lib });
const seedMutant = readFileSync(join(REPO, MUTANT, "src/Lib.antt"), "utf8");
const rejection = (lib: string) => askRejection(mutantProject(lib), "m", anttPin, mutantEdge.refuted.witness.message);
const haveAntt = rejection(seedMutant) !== "tool-missing";

describe.skipIf(!haveAntt)("judge 1: the AnTT mutant is rejected for its mapping", () => {
  test("the swapped weights are rejected with the stated message, and the correct weights are admitted", async () => {
    const corrected = seedMutant.replace("toSwap p1 = (true, false)", "toSwap p1 = (false, true)").replace("toSwap p2 = (false, true)", "toSwap p2 = (true, false)");
    expect(corrected).not.toBe(seedMutant);
    await discriminate({
      name: "the same claim over two mappings",
      verdict: (lib: string) => {
        const got = rejection(lib);
        return got === "admitted" ? "admitted" : got.startsWith("rejected:") ? "the-intended-rejection" : got;
      },
      cases: { "the-intended-rejection": seedMutant, admitted: corrected },
    });
  }, 120_000);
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

  test("a skipped checker group is named, not left as a quiet skip", () => {
    // Where the toolchain is missing this says so instead of leaving a quiet skip in the count.
    if (!haveLean) console.warn(`atlas: ${TOOLCHAIN} is not installed, so the Lean replay tests were skipped`);
    if (!haveAntt) console.warn(`atlas: AnTT ${anttPin} is not built, so the AnTT replay test was skipped`);
    expect([typeof haveLean, typeof haveAntt]).toEqual(["boolean", "boolean"]);
  });
});
