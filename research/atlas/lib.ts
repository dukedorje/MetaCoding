// The atlas: a checked record of machines, structures and the edges between
// them. Vocabulary is in docs/research/spellbook.md#words. The contract is
// openspec/changes/add-atlas (design.md and specs/atlas/spec.md).
//
// This file holds everything that decides a status. It reads no disk and runs
// no checker, so a test can hand it a whole atlas in memory. `loadWorld` at the
// bottom is the only part that touches files.
//
// WHAT THIS CANNOT SEE. It finds a declaration by name and trusts replay that
// the name was admitted. It never reads what the declaration says. A lemma
// that proves something else satisfies every rule here. The required mutant
// narrows that gap and does not close it; a fresh reader of each new edge is
// still owed.

import { createHash } from "node:crypto";

export type Cite = { file: string; name: string };
export type ProjectWitness = { project: string; message: string };
export type Entry = Record<string, any>;

/** Most urgent first. The first four make `check` exit non-zero. */
export const STATUSES = [
  "incomplete",
  "replay-failed",
  "stale",
  "unreplayed",
  "declared",
  "refuted",
  "model-only",
  "checked",
] as const;
export type Status = (typeof STATUSES)[number];
export const URGENT: readonly Status[] = ["incomplete", "replay-failed", "stale", "unreplayed"];

export type FileSource =
  | { checker: "lean"; toolchain: string }
  | { checker: "antt"; pin: string; project: string };
export type ProjectSource = { checker: "antt"; pin: string };
export interface Sources {
  files: Record<string, FileSource>;
  projects: Record<string, ProjectSource>;
}

export interface Outcome {
  subject: string;
  expect: string;
}
export interface SeenOutcome extends Outcome {
  seen: string;
}
export interface ReplayRecord {
  digest: string;
  blobs: Record<string, string>;
  checkers: Record<string, string>;
  outcomes: SeenOutcome[];
  result: "pass" | "fail";
}

export interface World {
  entries: Record<string, Entry>;
  sources: Sources;
  /** Content of every file an entry refers to, keyed by repo-relative path. */
  files: Record<string, string>;
  /** The files of each project named in `sources.projects`. */
  projectFiles: Record<string, string[]>;
  replay: Record<string, ReplayRecord>;
  /** Problems found while reading an entry from disk, by id. */
  loadProblems?: Record<string, string[]>;
}

// ---------------------------------------------------------------- citations

const esc = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

/**
 * Finds a declaration by name and returns its 1-based line span. The span
 * runs from the declaration line to the line before the next blank line.
 * `axiom` and `opaque` are not declarations here: a citation must point at
 * something the checker had to accept, never at something it was told.
 */
export function findDecl(
  content: string,
  name: string,
  checker: "lean" | "antt",
): { start: number; end: number } | null {
  const lines = content.split("\n");
  const re =
    checker === "lean"
      ? new RegExp(
          `^(?:@\\[[^\\]]*\\]\\s*)*(?:(?:private|protected|noncomputable|partial)\\s+)*` +
            `(?:theorem|lemma|def|abbrev|inductive|structure|class|instance)\\s+${esc(name)}(?![\\w.'!?])`,
        )
      : new RegExp(`^(?:abbrev\\s+)?(?:pub\\s+)?(?:data\\s+)?${esc(name)}\\s+:`);
  const at = lines.findIndex((l) => re.test(l));
  if (at < 0) return null;
  let end = at;
  while (end + 1 < lines.length && lines[end + 1]!.trim() !== "") end++;
  return { start: at + 1, end: end + 1 };
}

export const isCite = (v: unknown): v is Cite =>
  isObj(v) && typeof v.file === "string" && typeof v.name === "string" && Object.keys(v).length === 2;
export const isProjectWitness = (v: unknown): v is ProjectWitness =>
  isObj(v) && typeof v.project === "string" && typeof v.message === "string" && Object.keys(v).length === 2;

function isObj(v: unknown): v is Record<string, any> {
  return typeof v === "object" && v !== null && !Array.isArray(v);
}

function walk(v: unknown, visit: (o: Record<string, any>) => boolean): void {
  if (Array.isArray(v)) for (const x of v) walk(x, visit);
  else if (isObj(v)) {
    if (visit(v)) return;
    for (const x of Object.values(v)) walk(x, visit);
  }
}

export function ownCites(entry: Entry): Cite[] {
  const out = new Map<string, Cite>();
  walk(entry, (o) => {
    if (!isCite(o)) return false;
    out.set(`${o.file}#${o.name}`, o);
    return true;
  });
  return [...out.values()];
}

export function ownProjects(entry: Entry): ProjectWitness[] {
  const out: ProjectWitness[] = [];
  walk(entry, (o) => {
    if (!isProjectWitness(o)) return false;
    out.push(o);
    return true;
  });
  return out;
}

/** A command whose output must equal a committed record: an anchor or a test run. */
export function ownCommands(entry: Entry): { command: string; record: string; source?: string }[] {
  const out: { command: string; record: string; source?: string }[] = [];
  for (const k of ["anchor", "tests"]) {
    const v = entry[k];
    if (isObj(v) && typeof v.command === "string" && typeof v.record === "string")
      out.push({ command: v.command, record: v.record, source: typeof v.source === "string" ? v.source : undefined });
  }
  return out;
}

export function expectedOutcomes(entry: Entry): Outcome[] {
  const out: Outcome[] = [];
  for (const c of ownCites(entry)) out.push({ subject: `decl:${c.file}#${c.name}`, expect: "admitted" });
  for (const p of ownProjects(entry)) out.push({ subject: `project:${p.project}`, expect: `rejected:${p.message}` });
  for (const c of ownCommands(entry)) out.push({ subject: `command:${c.command}`, expect: `output:${c.record}` });
  return out.sort((a, b) => (a.subject < b.subject ? -1 : a.subject > b.subject ? 1 : 0));
}

function ownFiles(entry: Entry, world: World): string[] {
  const out = new Set<string>();
  for (const c of ownCites(entry)) out.add(c.file);
  for (const p of ownProjects(entry)) for (const f of world.projectFiles[p.project] ?? []) out.add(f);
  for (const c of ownCommands(entry)) {
    out.add(c.record);
    if (c.source) out.add(c.source);
  }
  return [...out];
}

// ------------------------------------------------------------------ closure

export function refsOf(entry: Entry): string[] {
  if (entry.type !== "edge") return [];
  const out: string[] = [];
  if (typeof entry.from === "string") out.push(entry.from);
  if (typeof entry.to === "string") out.push(entry.to);
  if (Array.isArray(entry.mutants)) for (const m of entry.mutants) if (typeof m === "string") out.push(m);
  return out;
}

/** The entry and every entry it names, including mutants and their machines. */
export function closure(world: World, id: string): string[] {
  const seen = new Set<string>([id]);
  const queue = [id];
  while (queue.length) {
    const e = world.entries[queue.pop()!];
    if (!e) continue;
    for (const r of refsOf(e))
      if (!seen.has(r)) {
        seen.add(r);
        queue.push(r);
      }
  }
  return [...seen].sort();
}

function canonical(v: unknown): string {
  if (Array.isArray(v)) return `[${v.map(canonical).join(",")}]`;
  if (isObj(v))
    return `{${Object.keys(v)
      .sort()
      .map((k) => `${JSON.stringify(k)}:${canonical(v[k])}`)
      .join(",")}}`;
  return JSON.stringify(v) ?? "null";
}

export function closureDigest(world: World, id: string): string {
  const parts = closure(world, id).map((i) => [i, world.entries[i] ?? null]);
  return createHash("sha256").update(canonical(parts)).digest("hex");
}

export function closureFiles(world: World, id: string): string[] {
  const out = new Set<string>();
  for (const i of closure(world, id)) {
    const e = world.entries[i];
    if (e) for (const f of ownFiles(e, world)) out.add(f);
  }
  return [...out].sort();
}

/** The git blob id of a file's content, computed here so no git call is needed. */
export function blobOf(content: string): string {
  const bytes = Buffer.from(content, "utf8");
  return createHash("sha1").update(`blob ${bytes.length}\0`).update(bytes).digest("hex");
}

export function currentBlobs(world: World, id: string): Record<string, string> {
  const out: Record<string, string> = {};
  for (const f of closureFiles(world, id)) {
    const c = world.files[f];
    out[f] = c === undefined ? "missing" : blobOf(c);
  }
  return out;
}

export function pinOf(world: World, file: string): string {
  const s = world.sources.files[file];
  if (s) return s.checker === "lean" ? `lean:${s.toolchain}` : `antt:${s.pin}`;
  for (const [dir, p] of Object.entries(world.sources.projects))
    if ((world.projectFiles[dir] ?? []).includes(file)) return `${p.checker}:${p.pin}`;
  return "none";
}

export function currentCheckers(world: World, id: string): Record<string, string> {
  const out: Record<string, string> = {};
  for (const f of closureFiles(world, id)) out[f] = pinOf(world, f);
  return out;
}

/**
 * Builds the record replay writes. `seen` gives what was observed for a
 * subject; a subject with no entry in `seen` is recorded as seen exactly as
 * expected. Tests use the default. Replay always passes every subject.
 */
export function makeRecord(world: World, id: string, seen: Record<string, string> = {}): ReplayRecord {
  const entry = world.entries[id] ?? {};
  const outcomes = expectedOutcomes(entry).map((o) => ({ ...o, seen: seen[o.subject] ?? o.expect }));
  return {
    digest: closureDigest(world, id),
    blobs: currentBlobs(world, id),
    checkers: currentCheckers(world, id),
    outcomes,
    result: outcomes.every((o) => o.seen === o.expect) ? "pass" : "fail",
  };
}

type RecordState = { state: "absent" | "pass" | "fail" } | { state: "mismatch"; why: string };

function recordState(world: World, id: string): RecordState {
  const r = world.replay[id];
  if (!r) return { state: "absent" };
  if (r.digest !== closureDigest(world, id))
    return { state: "mismatch", why: "the entry or an entry it names changed since replay" };
  const blobs = currentBlobs(world, id);
  for (const f of new Set([...Object.keys(blobs), ...Object.keys(r.blobs ?? {})]))
    if (blobs[f] !== r.blobs?.[f]) return { state: "mismatch", why: `${f} changed since replay` };
  const pins = currentCheckers(world, id);
  for (const f of Object.keys(pins))
    if (pins[f] !== r.checkers?.[f]) return { state: "mismatch", why: `the checker pinned for ${f} changed since replay` };
  const want = expectedOutcomes(world.entries[id] ?? {});
  const got = r.outcomes ?? [];
  if (canonical(want) !== canonical(got.map(({ subject, expect }) => ({ subject, expect }))))
    return { state: "mismatch", why: "the record's outcomes are not the ones this entry expects" };
  const allSeen = got.every((o) => o.seen === o.expect);
  if (r.result === "pass" && !allSeen)
    return { state: "mismatch", why: "the record says pass and one of its outcomes does not match" };
  return { state: r.result === "pass" ? "pass" : "fail" };
}

// ------------------------------------------------------------------- schema

type Check = (v: unknown, where: string, p: string[]) => void;

const str: Check = (v, w, p) => {
  if (typeof v !== "string" || v.trim() === "") p.push(`${w} must be a non-empty string`);
};
const cite: Check = (v, w, p) => {
  if (!isCite(v)) p.push(`${w} must be a citation with exactly file and name`);
};
const witness: Check = (v, w, p) => {
  if (!isCite(v) && !isProjectWitness(v))
    p.push(`${w} must be a citation, or a project with the message it must be rejected with`);
};
const listOf =
  (item: Check, min = 0): Check =>
  (v, w, p) => {
    if (!Array.isArray(v)) return void p.push(`${w} must be a list`);
    if (v.length < min) p.push(`${w} must have at least ${min}`);
    v.forEach((x, i) => item(x, `${w}[${i}]`, p));
  };
const mapOf =
  (item: Check, min = 0): Check =>
  (v, w, p) => {
    if (!isObj(v)) return void p.push(`${w} must be a map`);
    if (Object.keys(v).length < min) p.push(`${w} must have at least ${min}`);
    for (const [k, x] of Object.entries(v)) item(x, `${w}.${k}`, p);
  };
const shape =
  (fields: Record<string, Check>, optional: Record<string, Check> = {}): Check =>
  (v, w, p) => {
    if (!isObj(v)) return void p.push(`${w} must be an object`);
    for (const k of Object.keys(v)) if (!(k in fields) && !(k in optional)) p.push(`${w}.${k} is not a field the checker knows`);
    for (const [k, c] of Object.entries(fields)) {
      if (!(k in v)) p.push(`${w}.${k} is missing`);
      else c(v[k], `${w}.${k}`, p);
    }
    for (const [k, c] of Object.entries(optional)) if (k in v) c(v[k], `${w}.${k}`, p);
  };

const obligation = shape({ to: str, proof: cite });
const common = { type: str, id: str, title: str };
const optionalEdge = { note: str, crossed: mapOf(cite), priced_against: listOf(cite) };
const head = { ...common, kind: str, from: str, to: str };
const mappingHead = { ...head, mapping: cite, start: cite, steps: mapOf(obligation), reads: mapOf(obligation), mutants: listOf(str) };

const MACHINE = shape(
  { ...common, caller: str, state: str, start: cite, steps: mapOf(cite, 1), reads: mapOf(cite, 1), left_out: listOf(str) },
  { note: str, results: mapOf(cite), anchor: shape({ source: str, command: str, record: str }) },
);
const STRUCTURE = shape({ ...common, steps: listOf(str, 1), laws: mapOf(str, 1) }, { note: str, results: mapOf(cite) });
const REFUTED_BLOCK = shape({ obligation: str, witness });
const EDGE: Record<string, Check> = {
  isomorphic: shape(
    { ...mappingHead, inverse: cite, round_trips: shape({ source: cite, target: cite }) },
    { ...optionalEdge, as_equality: listOf(cite, 1) },
  ),
  projection: shape(
    {
      ...mappingHead,
      covers: cite,
      merged: shape({ same_shadow: cite, told_apart: shape({ by: str, proof: cite }) }),
    },
    optionalEdge,
  ),
  embedding: shape({ ...mappingHead, round_trips: shape({ source: cite }), unreached: cite }, { ...optionalEdge, inverse: cite }),
  fits: shape({ ...head, binds: mapOf(str, 1), laws: mapOf(listOf(cite, 1)) }, { note: str }),
  extends: shape(head, { note: str, laws: mapOf(listOf(cite, 1)) }),
  "agrees-on-tests": shape({ ...head, tests: shape({ command: str, record: str }) }, { note: str }),
};
const MAPPING_KINDS = ["isomorphic", "projection", "embedding"];
const REFUTED_MAPPING = shape({ ...head, mapping: cite, refuted: REFUTED_BLOCK }, { note: str });
const REFUTED_VIEW = shape({ ...common, kind: str, from: str, view: str, refuted: REFUTED_BLOCK }, { note: str });

function schemaProblems(id: string, e: Entry): string[] {
  const p: string[] = [];
  if (!isObj(e)) return ["the entry is not an object"];
  if (e.id !== id) p.push(`id is ${JSON.stringify(e.id)} and the entry is filed as ${id}`);
  if (e.type === "machine") MACHINE(e, id, p);
  else if (e.type === "structure") STRUCTURE(e, id, p);
  else if (e.type === "edge") {
    if ("refuted" in e) {
      if (!MAPPING_KINDS.includes(e.kind)) p.push(`${id}.kind: only a mapping can be refuted, and ${JSON.stringify(e.kind)} is not one`);
      else if ("view" in e) {
        if (e.kind !== "projection") p.push(`${id}.kind: a refuted view is a refuted projection`);
        REFUTED_VIEW(e, id, p);
      } else REFUTED_MAPPING(e, id, p);
    } else {
      const s = EDGE[e.kind];
      if (!s) p.push(`${id}.kind ${JSON.stringify(e.kind)} is not one of ${Object.keys(EDGE).join(", ")}`);
      else s(e, id, p);
    }
  } else p.push(`${id}.type must be machine, structure or edge`);
  return p;
}

// ----------------------------------------------------------------- evidence

function names(world: World, id: string, e: Entry): string[] {
  const p: string[] = [];
  for (const c of ownCites(e)) {
    const content = world.files[c.file];
    const src = world.sources.files[c.file];
    if (content === undefined) p.push(`cites ${c.file}, which does not exist`);
    else if (!src) p.push(`cites ${c.file}, which has no checker in sources.json`);
    else if (!findDecl(content, c.name, src.checker)) p.push(`cites ${c.name}, which is not declared in ${c.file}`);
  }
  for (const w of ownProjects(e)) {
    if (!world.sources.projects[w.project]) p.push(`names project ${w.project}, which has no checker in sources.json`);
    else if (!(world.projectFiles[w.project] ?? []).length) p.push(`names project ${w.project}, which has no files`);
  }
  for (const c of ownCommands(e)) {
    if (world.files[c.record] === undefined) p.push(`names the record ${c.record}, which does not exist`);
    if (c.source !== undefined && world.files[c.source] === undefined) p.push(`names the source ${c.source}, which does not exist`);
  }
  return p;
}

function entryOfType(world: World, ref: unknown, type: string, role: string, p: string[]): Entry | null {
  const e = typeof ref === "string" ? world.entries[ref] : undefined;
  if (!e) {
    p.push(`${role} names ${JSON.stringify(ref)}, which is not in the atlas`);
    return null;
  }
  if (e.type !== type) {
    p.push(`${role} names ${ref}, which is a ${e.type} and must be a ${type}`);
    return null;
  }
  return e;
}

const keysOf = (v: unknown): string[] => (isObj(v) ? Object.keys(v) : []);

/** Checks that each obligation points at something the target has, and that every target name is reached. */
function obligations(
  what: "step" | "read",
  have: Record<string, any>,
  sourceNames: string[],
  targetNames: string[],
  opts: { everySource: boolean; everyTarget: boolean; allowUnchanged: boolean },
  p: string[],
): void {
  if (opts.everySource) for (const s of sourceNames) if (!(s in have)) p.push(`no obligation for the source ${what} ${s}`);
  for (const [s, o] of Object.entries(have)) {
    if (!sourceNames.includes(s)) p.push(`an obligation names ${s}, which is not a ${what} of the source`);
    const to = isObj(o) ? o.to : undefined;
    if (to === "unchanged" && opts.allowUnchanged) continue;
    if (!targetNames.includes(to)) p.push(`the ${what} ${s} maps to ${JSON.stringify(to)}, which is not a ${what} of the target`);
  }
  if (opts.everyTarget) {
    const reached = new Set(Object.values(have).map((o) => (isObj(o) ? o.to : undefined)));
    for (const t of targetNames) if (!reached.has(t)) p.push(`the target ${what} ${t} is not reached by any source ${what}`);
  }
}

function failingObligation(o: string, from: Entry, view: boolean): string | null {
  const [head, name] = o.split(":");
  if (head === "step") return name && name in (from.steps ?? {}) ? null : `the refuted obligation names the step ${name}, which the source does not have`;
  if (view) return "a refuted view must name the step it cannot carry, as step:<name>";
  if (head === "read") return name && name in (from.reads ?? {}) ? null : `the refuted obligation names the read ${name}, which the source does not have`;
  if (o === "start" || o === "covers" || o === "round_trip:source" || o === "round_trip:target") return null;
  return `the refuted obligation ${JSON.stringify(o)} is not start, covers, step:<name>, read:<name> or round_trip:source|target`;
}

function evidence(world: World, id: string, e: Entry): string[] {
  const p: string[] = [];
  if (e.type !== "edge") return p;

  if ("refuted" in e) {
    const from = entryOfType(world, e.from, "machine", "from", p);
    const view = "view" in e;
    if (!view) entryOfType(world, e.to, "machine", "to", p);
    if (from) {
      if (view && !(e.view in (from.reads ?? {}))) p.push(`the view ${e.view} is not a read of ${e.from}`);
      const bad = failingObligation(e.refuted.obligation, from, view);
      if (bad) p.push(bad);
    }
    return p;
  }

  if (e.kind === "fits") {
    const m = entryOfType(world, e.from, "machine", "from", p);
    const s = entryOfType(world, e.to, "structure", "to", p);
    if (m && s) {
      for (const step of s.steps as string[]) if (!(step in e.binds)) p.push(`the structure step ${step} is not bound`);
      for (const [step, to] of Object.entries(e.binds as Record<string, string>)) {
        if (!(s.steps as string[]).includes(step)) p.push(`binds ${step}, which is not a step of ${e.to}`);
        if (to !== "start" && !(to in m.steps)) p.push(`binds ${step} to ${to}, which is not a step of ${e.from} or start`);
      }
      for (const law of keysOf(s.laws)) if (!(law in e.laws)) p.push(`no proof for the law ${law}`);
      for (const law of keysOf(e.laws)) if (!(law in s.laws)) p.push(`proves ${law}, which is not a law of ${e.to}`);
    }
    return p;
  }

  if (e.kind === "extends") {
    const strong = entryOfType(world, e.from, "structure", "from", p);
    const weak = entryOfType(world, e.to, "structure", "to", p);
    if (strong && weak)
      for (const law of keysOf(weak.laws))
        if (!(law in strong.laws) && !(law in (e.laws ?? {})))
          p.push(`the law ${law} of ${e.to} is neither a law of ${e.from} by that name nor proved here`);
    return p;
  }

  const from = entryOfType(world, e.from, "machine", "from", p);
  const to = entryOfType(world, e.to, "machine", "to", p);
  if (e.kind === "agrees-on-tests" || !from || !to) return p;

  const iso = e.kind === "isomorphic";
  const projection = e.kind === "projection";
  obligations("step", e.steps, keysOf(from.steps), keysOf(to.steps), { everySource: true, everyTarget: iso || projection, allowUnchanged: projection }, p);
  obligations("read", e.reads, keysOf(from.reads), keysOf(to.reads), { everySource: !projection, everyTarget: iso || projection, allowUnchanged: false }, p);

  if (projection) {
    const by = e.merged.told_apart.by;
    if (by !== "state") {
      if (!(by in from.reads)) p.push(`the merged pair is told apart by ${by}, which is not a read of ${e.from} or the word state`);
      else if (by in e.reads)
        p.push(`the merged pair is told apart by ${by}, a read the shadow keeps. A kept read that separates a merged pair refutes the projection.`);
    }
  }

  if (!e.mutants.length) p.push("no mutant: nothing shows this mapping can fail");
  for (const m of e.mutants as string[]) {
    const mu = world.entries[m];
    if (!mu) p.push(`the mutant ${m} is not in the atlas`);
    else if (mu.type !== "edge" || !("refuted" in mu) || "view" in mu) p.push(`the mutant ${m} is not a refuted mapping`);
    else if (mu.from !== e.from || mu.to !== e.to) p.push(`the mutant ${m} is not between ${e.from} and ${e.to}`);
  }
  return p;
}

// ------------------------------------------------------------------- status

export interface Cost {
  mapping: number;
  obligations: number;
  crossed: number;
  priced_against: number;
}
export interface EntryReport {
  id: string;
  type: string;
  kind?: string;
  status: Status;
  reasons: string[];
  cost?: Cost;
  /** True when an isomorphic edge cites the mapping used as an equality. */
  as_equality?: boolean;
}
export interface Report {
  entries: EntryReport[];
  counts: Record<Status, number>;
  exit: 0 | 1;
}

function lines(world: World, cites: unknown[]): number {
  const seen = new Set<string>();
  let n = 0;
  walk(cites, (o) => {
    if (!isCite(o)) return false;
    const key = `${o.file}#${o.name}`;
    const src = world.sources.files[o.file];
    const content = world.files[o.file];
    if (!seen.has(key) && src && content !== undefined) {
      const span = findDecl(content, o.name, src.checker);
      if (span) n += span.end - span.start + 1;
    }
    seen.add(key);
    return true;
  });
  return n;
}

function costOf(world: World, e: Entry): Cost {
  return {
    mapping: lines(world, [e.mapping, e.inverse]),
    obligations: lines(world, [e.start, e.steps, e.reads, e.round_trips, e.covers, e.merged, e.unreached, e.laws]),
    crossed: lines(world, [e.crossed]),
    priced_against: lines(world, [e.priced_against]),
  };
}

const moreUrgent = (a: Status, b: Status) => (STATUSES.indexOf(a) <= STATUSES.indexOf(b) ? a : b);

export function evaluate(world: World): Report {
  const done = new Map<string, EntryReport>();
  const open = new Set<string>();

  const one = (id: string): EntryReport => {
    const cached = done.get(id);
    if (cached) return cached;
    const e = world.entries[id]!;
    const r: EntryReport = { id, type: String(e?.type), status: "incomplete", reasons: [] };
    if (isObj(e) && typeof e.kind === "string") r.kind = e.kind;
    done.set(id, r);
    if (open.has(id)) {
      r.reasons.push("names itself through the entries it names");
      return r;
    }
    open.add(id);
    try {
      // 1 to 3: schema, names, evidence.
      r.reasons.push(...(world.loadProblems?.[id] ?? []), ...schemaProblems(id, e));
      if (!r.reasons.length) r.reasons.push(...names(world, id, e), ...evidence(world, id, e));
      if (r.reasons.length) return r;
      if (e.type === "edge" && MAPPING_KINDS.includes(e.kind) && !("view" in e)) {
        r.cost = costOf(world, e);
        if (e.as_equality) r.as_equality = true;
      } else if (e.type === "edge" && e.kind === "fits") r.cost = costOf(world, e);

      // 4: dependencies.
      const deps = refsOf(e).map(one);
      for (const d of deps) if (d.status === "incomplete") r.reasons.push(`depends on ${d.id}, which is incomplete`);
      if (r.reasons.length) return r;

      // 5 and 6: nothing cited, then the replay record.
      let own: Status | "pass";
      if (expectedOutcomes(e).length === 0) own = "declared";
      else {
        const s = recordState(world, id);
        if (s.state === "absent") {
          own = "unreplayed";
          r.reasons.push("no replay record");
        } else if (s.state === "mismatch") {
          own = "stale";
          r.reasons.push(s.why);
        } else if (s.state === "fail") {
          own = "replay-failed";
          const bad = world.replay[id]!.outcomes.filter((o) => o.seen !== o.expect);
          for (const o of bad) r.reasons.push(`${o.subject}: expected ${o.expect}, saw ${o.seen}`);
        } else own = "pass";
      }
      let worst: Status | null = own !== "pass" && URGENT.includes(own) ? own : null;
      for (const d of deps)
        if (URGENT.includes(d.status)) {
          r.reasons.push(`depends on ${d.id}, which is ${d.status}`);
          worst = worst ? moreUrgent(worst, d.status) : d.status;
        }
      if (worst) {
        r.status = worst;
        return r;
      }
      if (own === "declared") {
        r.status = "declared";
        return r;
      }

      // 7: the refuted block, then the anchor.
      if ("refuted" in e) {
        r.status = "refuted";
        return r;
      }
      const unanchored = closure(world, id).filter((i) => world.entries[i]?.type === "machine" && !world.entries[i]!.anchor);
      if (unanchored.length) {
        r.status = "model-only";
        r.reasons.push(`no anchor: ${unanchored.join(", ")}`);
      } else r.status = "checked";
      return r;
    } finally {
      open.delete(id);
    }
  };

  const entries = Object.keys(world.entries).sort().map(one);
  const counts = Object.fromEntries(STATUSES.map((s) => [s, 0])) as Record<Status, number>;
  for (const e of entries) counts[e.status]++;
  return { entries, counts, exit: entries.some((e) => URGENT.includes(e.status)) ? 1 : 0 };
}

// --------------------------------------------------------------------- disk

const DIRS = ["machines", "structures", "edges"] as const;

/** Sorted matches, or none when the directory is not there. */
function scan(pattern: string, cwd: string): string[] {
  try {
    return [...new Bun.Glob(pattern).scanSync({ cwd, onlyFiles: true })].sort();
  } catch {
    return [];
  }
}

/** Reads the atlas under `<root>/research/atlas`. Every path in a world is relative to `root`. */
export async function loadWorld(root: string, atlasDir = "research/atlas"): Promise<World> {
  const world: World = {
    entries: {},
    sources: { files: {}, projects: {} },
    files: {},
    projectFiles: {},
    replay: {},
    loadProblems: {},
  };
  const readJson = async (rel: string): Promise<unknown> => {
    const f = Bun.file(`${root}/${rel}`);
    return (await f.exists()) ? JSON.parse(await f.text()) : undefined;
  };
  const sources = (await readJson(`${atlasDir}/sources.json`)) as Partial<Sources> | undefined;
  world.sources = { files: sources?.files ?? {}, projects: sources?.projects ?? {} };
  world.replay = ((await readJson(`${atlasDir}/replay.json`)) as Record<string, ReplayRecord> | undefined) ?? {};

  for (const dir of DIRS) {
    const paths = scan("*.json", `${root}/${atlasDir}/${dir}`);
    for (const name of paths) {
      const id = name.replace(/\.json$/, "");
      const problems: string[] = [];
      let entry: Entry = {};
      try {
        entry = JSON.parse(await Bun.file(`${root}/${atlasDir}/${dir}/${name}`).text());
      } catch (err) {
        problems.push(`not valid JSON: ${(err as Error).message}`);
      }
      const want = dir === "machines" ? "machine" : dir === "structures" ? "structure" : "edge";
      if (isObj(entry) && entry.type !== undefined && entry.type !== want) problems.push(`a ${entry.type} filed under ${dir}`);
      if (id in world.entries) problems.push(`the id ${id} is used by more than one entry`);
      world.entries[id] = entry;
      if (problems.length) world.loadProblems![id] = problems;
    }
  }

  for (const dir of Object.keys(world.sources.projects)) {
    world.projectFiles[dir] = scan("**/*", `${root}/${dir}`).map((f) => `${dir}/${f}`);
  }
  const wanted = new Set<string>();
  for (const e of Object.values(world.entries)) {
    for (const c of ownCites(e)) wanted.add(c.file);
    for (const c of ownCommands(e)) {
      wanted.add(c.record);
      if (c.source) wanted.add(c.source);
    }
  }
  for (const fs of Object.values(world.projectFiles)) for (const f of fs) wanted.add(f);
  for (const rel of wanted) {
    const f = Bun.file(`${root}/${rel}`);
    if (await f.exists()) world.files[rel] = await f.text();
  }
  return world;
}
