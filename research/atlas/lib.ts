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
//
// Every lookup by a name that comes from an entry goes through `get` or `has`.
// A plain `in` or `[]` would find `constructor` and `toString` on any object,
// and a fresh judge used exactly that to walk past the schema (2026-12-31).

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
  /** Files that exist and are not UTF-8 text. The atlas reads text only, so these cannot be cited or recorded. */
  notText?: string[];
  /** The files of each project named in `sources.projects`. */
  projectFiles: Record<string, string[]>;
  replay: Record<string, ReplayRecord>;
  /** Problems found while reading an entry from disk, by id. */
  loadProblems?: Record<string, string[]>;
}

// ---------------------------------------------------------------- citations

const esc = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

/** Own-property lookup. Never finds anything inherited from Object.prototype. */
export function get<T>(o: Record<string, T> | undefined | null, k: unknown): T | undefined {
  return o && typeof k === "string" && Object.hasOwn(o, k) ? o[k] : undefined;
}
const MODIFIERS = ["unsafe", "partial", "private", "protected", "noncomputable"];
const has = (o: unknown, k: unknown): boolean => isObj(o) && typeof k === "string" && Object.hasOwn(o, k);

/** Replaces comments with spaces, keeping every line break, so nothing inside one can be cited. */
function blankComments(content: string, open: string, close: string, dashesInNames = false): string {
  let out = "";
  let depth = 0;
  for (let i = 0; i < content.length; ) {
    // In AnTT `a--b` is a name, so two dashes start a comment only after a space or at the start of a line.
    if (depth === 0 && content.startsWith("--", i) && (!dashesInNames || i === 0 || /\s/.test(content[i - 1]!))) {
      // A line comment. A block opener inside it opens nothing.
      const stop = content.indexOf("\n", i);
      const to = stop < 0 ? content.length : stop;
      out += " ".repeat(to - i);
      i = to;
    } else if (content.startsWith(open, i)) {
      depth++;
      out += " ".repeat(open.length);
      i += open.length;
    } else if (depth > 0 && content.startsWith(close, i)) {
      depth--;
      out += " ".repeat(close.length);
      i += close.length;
    } else {
      const ch = content[i]!;
      out += depth > 0 && ch !== "\n" ? " " : ch;
      i++;
    }
  }
  return out;
}

/**
 * Finds a declaration by name and returns its 1-based line span. The span
 * runs from the declaration line to the line before the next blank line.
 *
 * This reads text. It is how a citation is located and counted, and it is a
 * first refusal: text inside a comment is not a declaration, a Lean name is
 * the full one (`theorem cheat` inside `namespace X` is `X.cheat`), and an
 * `axiom`, `opaque`, `unsafe`, `partial` or `private` declaration is not
 * found. What the checker actually holds under that name is replay's
 * question, answered by Probe.lean.
 */
export function findDecl(
  content: string,
  name: string,
  checker: "lean" | "antt",
): { start: number; end: number } | null {
  let at = -1;
  if (checker === "antt") {
    const lines = blankComments(content, "{-", "-}", true).split("\n");
    const re = new RegExp(`^(?:abbrev\\s+)?(?:pub\\s+)?(?:data\\s+)?${esc(name)}\\s+:`);
    at = lines.findIndex((l) => re.test(l));
  } else {
    const lines = blankComments(content, "/-", "-/").split("\n");
    const decl =
      /^\s*(?:@\[[^\]]*\]\s*)*(?:(?:protected|noncomputable)\s+)*(?:theorem|lemma|def|abbrev|inductive|structure|class|instance)\s+([^\s:({\[]+)/;
    const scope: (string | null)[] = [];
    for (let i = 0; i < lines.length && at < 0; i++) {
      const l = lines[i]!;
      const ns = l.match(/^\s*namespace\s+(\S+)/);
      if (ns) scope.push(ns[1]!);
      else if (/^\s*(?:section|mutual)\b/.test(l)) scope.push(null);
      else if (/^\s*end\b/.test(l)) scope.pop();
      else {
        const d = l.match(decl);
        // A modifier may sit on an earlier line: `unsafe`, perhaps a comment, then `def cheat`.
        let j = i - 1;
        while (j >= 0 && lines[j]!.trim() === "") j--;
        const above = j >= 0 ? lines[j]!.trim().split(/\s+/) : [];
        const refused = above.some((w) => ["unsafe", "partial", "private"].includes(w)) && above.every((w) => MODIFIERS.includes(w));
        if (d && !refused && [...scope.filter((x): x is string => x !== null), d[1]!].join(".") === name) at = i;
      }
    }
  }
  if (at < 0) return null;
  const raw = content.split("\n");
  let end = at;
  while (end + 1 < raw.length && raw[end + 1]!.trim() !== "") end++;
  return { start: at + 1, end: end + 1 };
}

/**
 * A path inside the repository, written one way only: no `..`, no `.`, no
 * doubled or leading slash. Two citations of one file are then the same
 * text, which the mutant rules rely on. `#` is refused because a file and a
 * name are joined with it to name an outcome.
 */
export const plainPath = (p: unknown): p is string =>
  typeof p === "string" && !/[#\\]/.test(p) && p.split("/").every((seg) => seg !== "" && seg !== "." && seg !== "..");

export const isCite = (v: unknown): v is Cite =>
  isObj(v) && plainPath(v.file) && typeof v.name === "string" && /^\S+$/.test(v.name) && Object.keys(v).length === 2;
export const isProjectWitness = (v: unknown): v is ProjectWitness =>
  isObj(v) && plainPath(v.project) && typeof v.message === "string" && Object.keys(v).length === 2;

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
    out.set(JSON.stringify([o.file, o.name]), o);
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
  for (const c of ownCites(entry)) {
    out.add(c.file);
    // AnTT checks a file together with its whole project, so the project is what replay read.
    const src = get(world.sources.files, c.file);
    if (src?.checker === "antt") for (const f of get(world.projectFiles, src.project) ?? []) out.add(f);
  }
  for (const p of ownProjects(entry)) for (const f of get(world.projectFiles, p.project) ?? []) out.add(f);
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
    const e = get(world.entries, queue.pop()!);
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
  const parts = closure(world, id).map((i) => [i, get(world.entries, i) ?? null]);
  return createHash("sha256").update(canonical(parts)).digest("hex");
}

export function closureFiles(world: World, id: string): string[] {
  const out = new Set<string>();
  for (const i of closure(world, id)) {
    const e = get(world.entries, i);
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
    const c = get(world.files, f);
    out[f] = c === undefined ? "missing" : blobOf(c);
  }
  return out;
}

/** Every AnTT project the atlas knows, with its pin: the ones cited files belong to and the ones that must be rejected. */
function anttProjects(world: World): Map<string, string> {
  const out = new Map<string, string>();
  for (const src of Object.values(world.sources.files)) if (isObj(src) && src.checker === "antt" && plainPath(src.project)) out.set(src.project, src.pin);
  for (const [dir, p] of Object.entries(world.sources.projects)) if (isObj(p) && plainPath(dir)) out.set(dir, p.pin);
  return out;
}

/** The checker a file was read by. For AnTT the project is part of it, so repointing a file to another project shows. */
export function pinOf(world: World, file: string): string {
  const s = get(world.sources.files, file);
  if (isObj(s)) return s.checker === "lean" ? `lean:${s.toolchain}` : `antt:${s.pin}:${s.project}`;
  for (const [dir, pin] of anttProjects(world))
    if ((get(world.projectFiles, dir) ?? []).includes(file)) return `antt:${pin}:${dir}`;
  return "none";
}

export function currentCheckers(world: World, id: string): Record<string, string> {
  const out: Record<string, string> = {};
  for (const f of closureFiles(world, id)) out[f] = pinOf(world, f);
  return out;
}

/**
 * Builds the record replay writes. `seen` is what was observed for each
 * subject. A subject that was never observed is recorded as such and fails:
 * silence from a checker is not an admission.
 */
export function makeRecord(world: World, id: string, seen: ReadonlyMap<string, string>): ReplayRecord {
  const entry = get(world.entries, id) ?? {};
  const outcomes = expectedOutcomes(entry).map((o) => ({ ...o, seen: seen.get(o.subject) ?? "not observed" }));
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
  const r = get(world.replay, id);
  if (!r) return { state: "absent" };
  if (r.digest !== closureDigest(world, id))
    return { state: "mismatch", why: "the entry or an entry it names changed since replay" };
  const blobs = currentBlobs(world, id);
  for (const f of new Set([...Object.keys(blobs), ...Object.keys(r.blobs ?? {})]))
    if (get(blobs, f) !== get(r.blobs, f)) return { state: "mismatch", why: `${f} changed since replay` };
  const pins = currentCheckers(world, id);
  for (const f of Object.keys(pins))
    if (get(pins, f) !== get(r.checkers, f)) return { state: "mismatch", why: `the checker pinned for ${f} changed since replay` };
  const want = expectedOutcomes(get(world.entries, id) ?? {});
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
  if (isProjectWitness(v)) {
    try {
      new RegExp(v.message);
    } catch {
      p.push(`${w}.message is not a pattern the checker can match`);
    }
  } else if (!isCite(v)) p.push(`${w} must be a citation, or a project with the message it must be rejected with`);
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
    for (const k of Object.keys(v)) if (!has(fields, k) && !has(optional, k)) p.push(`${w}.${k} is not a field the checker knows`);
    for (const [k, c] of Object.entries(fields)) {
      if (!has(v, k)) p.push(`${w}.${k} is missing`);
      else c(v[k], `${w}.${k}`, p);
    }
    for (const [k, c] of Object.entries(optional)) if (has(v, k)) c(v[k], `${w}.${k}`, p);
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
  "agrees-on-tests": shape({ ...head, tests: shape({ command: str, record: str }, { source: str }) }, { note: str }),
};
const MAPPING_KINDS = ["isomorphic", "projection", "embedding"];
/** `state` is the observer that is the whole state, `unchanged` is a step a projection ignores, `start` is what a structure step may bind to. */
const RESERVED = ["state", "unchanged", "start"];
const REFUTED_MAPPING = shape({ ...head, mapping: cite, refuted: REFUTED_BLOCK }, { note: str });
const REFUTED_VIEW = shape({ ...common, kind: str, from: str, view: str, refuted: REFUTED_BLOCK }, { note: str });

function schemaProblems(id: string, e: Entry): string[] {
  const p: string[] = [];
  if (!isObj(e)) return ["the entry is not an object"];
  if (!/^[a-z0-9][a-z0-9-]*$/.test(id)) p.push(`the id ${JSON.stringify(id)} must be lower-case letters, digits and hyphens`);
  if (e.id !== id) p.push(`id is ${JSON.stringify(e.id)} and the entry is filed as ${id}`);
  if (e.type === "machine") {
    MACHINE(e, id, p);
    // Words the edge rules give a meaning to. A step or read with one of these names would be read as that meaning.
    for (const w of RESERVED) {
      if (has(e.reads, w)) p.push(`${id}.reads.${w}: ${w} is a word the edge rules use and cannot name a read`);
      if (has(e.steps, w)) p.push(`${id}.steps.${w}: ${w} is a word the edge rules use and cannot name a step`);
    }
  }
  else if (e.type === "structure") STRUCTURE(e, id, p);
  else if (e.type === "edge") {
    if (has(e, "refuted")) {
      if (!MAPPING_KINDS.includes(e.kind)) p.push(`${id}.kind: only a mapping can be refuted, and ${JSON.stringify(e.kind)} is not one`);
      else if (has(e, "view")) {
        if (e.kind !== "projection") p.push(`${id}.kind: a refuted view is a refuted projection`);
        REFUTED_VIEW(e, id, p);
      } else REFUTED_MAPPING(e, id, p);
    } else {
      const s = get(EDGE, e.kind);
      if (!s) p.push(`${id}.kind ${JSON.stringify(e.kind)} is not one of ${Object.keys(EDGE).join(", ")}`);
      else s(e, id, p);
    }
  } else p.push(`${id}.type must be machine, structure or edge`);
  return p;
}

// ----------------------------------------------------------------- evidence

/** A commit id. A pin is joined into the path of the checker to run, so it may be nothing else. */
const COMMIT = /^[0-9a-f]{40}$/;
/** An official Lean release. The toolchain is handed to elan, which would fetch any repository named. */
const TOOLCHAIN = /^leanprover\/lean4:v\d+\.\d+\.\d+(?:-rc\d+)?$/;

/** What is wrong with a `sources.json` entry, or null. Replay runs what this names. */
export function sourceProblem(src: unknown, role: "file" | "project"): string | null {
  if (!isObj(src)) return "is not an object";
  if (src.checker === "lean" && role === "file") return TOOLCHAIN.test(src.toolchain) ? null : "names a toolchain that is not a Lean release";
  if (src.checker !== "antt") return `names a checker the atlas does not know (${JSON.stringify(src.checker)})`;
  if (!COMMIT.test(src.pin)) return "has a pin that is not a commit id";
  if (role === "file" && !plainPath(src.project)) return "names a project that is not a path in the repository";
  return null;
}

function names(world: World, id: string, e: Entry): string[] {
  const p: string[] = [];
  const absent = (f: string) => ((world.notText ?? []).includes(f) ? "is not UTF-8 text" : "does not exist");
  for (const c of ownCites(e)) {
    const content = get(world.files, c.file);
    const src = get(world.sources.files, c.file);
    if (content === undefined) p.push(`cites ${c.file}, which ${absent(c.file)}`);
    else if (!src) p.push(`cites ${c.file}, which has no checker in sources.json`);
    else if (sourceProblem(src, "file")) p.push(`cites ${c.file}, whose entry in sources.json ${sourceProblem(src, "file")}`);
    else if (src.checker === "antt" && !c.file.startsWith(`${src.project}/`))
      p.push(`cites ${c.file}, which is not inside its project ${src.project}`);
    else if (!findDecl(content, c.name, src.checker)) p.push(`cites ${c.name}, which is not declared in ${c.file}`);
  }
  for (const w of ownProjects(e)) {
    const src = get(world.sources.projects, w.project);
    if (!src) p.push(`names project ${w.project}, which has no checker in sources.json`);
    else if (sourceProblem(src, "project")) p.push(`names project ${w.project}, whose entry in sources.json ${sourceProblem(src, "project")}`);
    else if (!(get(world.projectFiles, w.project) ?? []).length) p.push(`names project ${w.project}, which has no files`);
  }
  for (const c of ownCommands(e)) {
    const record = get(world.files, c.record);
    for (const f of [c.record, c.source]) if (f !== undefined && !plainPath(f)) p.push(`names ${f}, which is not a path in the repository`);
    if (record === undefined) p.push(`names the record ${c.record}, which ${absent(c.record)}`);
    else if (record.trim() === "") p.push(`the record ${c.record} is empty, so it shows nothing was observed`);
    if (c.source !== undefined && get(world.files, c.source) === undefined) p.push(`names the source ${c.source}, which ${absent(c.source)}`);
    if (c.source === c.record) p.push(`the record ${c.record} is the source itself, not a record of running it`);
  }
  for (const c of isObj(e) && Array.isArray(e.as_equality) ? (e.as_equality as Cite[]) : [])
    if (!EQUALITY_CHECKERS.includes(get(world.sources.files, c.file)?.checker ?? ""))
      p.push(`as_equality cites ${c.file}, whose checker cannot use a mapping as an equality`);
  return p;
}

/** Checkers in which an isomorphic mapping can be used as an equality between the two machines. */
const EQUALITY_CHECKERS = ["antt"];

function entryOfType(world: World, ref: unknown, type: string, role: string, p: string[]): Entry | null {
  const e = get(world.entries, ref);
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
  if (opts.everySource) for (const s of sourceNames) if (!has(have, s)) p.push(`no obligation for the source ${what} ${s}`);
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

/** Which obligations each kind of mapping carries, and so which ones a refutation of that kind may name. */
const REFUTABLE: Record<string, string[]> = {
  isomorphic: ["start", "round_trip:source", "round_trip:target"],
  projection: ["start", "covers"],
  embedding: ["start", "round_trip:source"],
};

function failingObligation(o: string, kind: string, from: Entry, view: boolean): string | null {
  const step = o.match(/^step:([^:]+)$/);
  const read = o.match(/^read:([^:]+)$/);
  if (step) return has(from.steps, step[1]) ? null : `the refuted obligation names the step ${step[1]}, which the source does not have`;
  if (view) return "a refuted view must name the step it cannot carry, as step:<name>";
  if (read) return has(from.reads, read[1]) ? null : `the refuted obligation names the read ${read[1]}, which the source does not have`;
  if ((get(REFUTABLE, kind) ?? []).includes(o)) return null;
  return `the refuted obligation ${JSON.stringify(o)} is not one a ${kind} mapping carries`;
}

const sameCite = (a: unknown, b: unknown) => isCite(a) && isCite(b) && a.file === b.file && a.name === b.name;

function evidence(world: World, id: string, e: Entry): string[] {
  const p: string[] = [];
  if (e.type !== "edge") return p;

  if (has(e, "refuted")) {
    const from = entryOfType(world, e.from, "machine", "from", p);
    const view = has(e, "view");
    if (!view) entryOfType(world, e.to, "machine", "to", p);
    if (from) {
      if (view && !has(from.reads, e.view)) p.push(`the view ${e.view} is not a read of ${e.from}`);
      const bad = failingObligation(e.refuted.obligation, e.kind, from, view);
      if (bad) p.push(bad);
    }
    // One mapping cannot be recorded as both holding and refuted for the same kind.
    if (!view)
      for (const [other, o] of Object.entries(world.entries))
        if (isObj(o) && o.type === "edge" && !has(o, "refuted") && o.kind === e.kind && o.from === e.from && o.to === e.to && sameCite(o.mapping, e.mapping))
          p.push(`refutes the mapping that ${other} records as ${e.kind}`);
    return p;
  }

  if (e.kind === "fits") {
    const m = entryOfType(world, e.from, "machine", "from", p);
    const s = entryOfType(world, e.to, "structure", "to", p);
    if (m && s) {
      for (const step of s.steps as string[]) if (!has(e.binds, step)) p.push(`the structure step ${step} is not bound`);
      for (const [step, to] of Object.entries(e.binds as Record<string, string>)) {
        if (!(s.steps as string[]).includes(step)) p.push(`binds ${step}, which is not a step of ${e.to}`);
        if (to !== "start" && !has(m.steps, to)) p.push(`binds ${step} to ${to}, which is not a step of ${e.from} or start`);
      }
      for (const law of keysOf(s.laws)) if (!has(e.laws, law)) p.push(`no proof for the law ${law}`);
      for (const law of keysOf(e.laws)) if (!has(s.laws, law)) p.push(`proves ${law}, which is not a law of ${e.to}`);
    }
    return p;
  }

  if (e.kind === "extends") {
    const strong = entryOfType(world, e.from, "structure", "from", p);
    const weak = entryOfType(world, e.to, "structure", "to", p);
    if (strong && weak) {
      for (const law of keysOf(weak.laws)) {
        if (has(e.laws, law)) continue;
        if (!has(strong.laws, law)) p.push(`the law ${law} of ${e.to} is neither a law of ${e.from} by that name nor proved here`);
        else if (strong.laws[law] !== weak.laws[law])
          p.push(`the law ${law} is stated differently in ${e.from} and ${e.to}, so the name alone does not carry it`);
      }
      for (const law of keysOf(e.laws)) if (!has(weak.laws, law)) p.push(`proves ${law}, which is not a law of ${e.to}`);
    }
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
      if (!has(from.reads, by)) p.push(`the merged pair is told apart by ${by}, which is not a read of ${e.from} or the word state`);
      else if (has(e.reads, by))
        p.push(`the merged pair is told apart by ${by}, a read the shadow keeps. A kept read that separates a merged pair refutes the projection.`);
    }
  }

  if (!e.mutants.length) p.push("no mutant: nothing shows this mapping can fail");
  for (const m of e.mutants as string[]) {
    const mu = get(world.entries, m);
    if (!mu) p.push(`the mutant ${m} is not in the atlas`);
    else if (mu.type !== "edge" || !has(mu, "refuted") || has(mu, "view")) p.push(`the mutant ${m} is not a refuted mapping`);
    else if (mu.from !== e.from || mu.to !== e.to) p.push(`the mutant ${m} is not between ${e.from} and ${e.to}`);
    else if (mu.kind !== e.kind) p.push(`the mutant ${m} is refuted as ${mu.kind}, which says nothing about a ${e.kind} mapping`);
    else if (sameCite(mu.mapping, e.mapping)) p.push(`the mutant ${m} is this edge's own mapping, not a changed one`);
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
    const key = JSON.stringify([o.file, o.name]);
    const src = get(world.sources.files, o.file);
    const content = get(world.files, o.file);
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
    const e = get(world.entries, id)!;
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
      r.reasons.push(...(get(world.loadProblems, id) ?? []), ...schemaProblems(id, e));
      if (!r.reasons.length) r.reasons.push(...names(world, id, e), ...evidence(world, id, e));
      if (r.reasons.length) return r;
      if (e.type === "edge" && MAPPING_KINDS.includes(e.kind) && !has(e, "view")) {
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
          const bad = get(world.replay, id)!.outcomes.filter((o) => o.seen !== o.expect);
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
      if (has(e, "refuted")) {
        r.status = "refuted";
        return r;
      }
      const unanchored = closure(world, id).filter((i) => get(world.entries, i)?.type === "machine" && !has(get(world.entries, i), "anchor"));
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
    return [...new Bun.Glob(pattern).scanSync({ cwd, onlyFiles: true, followSymlinks: true })].sort();
  } catch {
    return [];
  }
}

/** Reads the atlas under `<root>/research/atlas`. Every path in a world is relative to `root`. */
export async function loadWorld(root: string, atlasDir = "research/atlas"): Promise<World> {
  // Null-prototype maps: an entry filed as `__proto__` or `constructor` is an entry like any other.
  const map = <T>(from: Record<string, T> = {}): Record<string, T> => Object.assign(Object.create(null), from);
  const world: World = {
    entries: map(),
    sources: { files: map(), projects: map() },
    files: map(),
    projectFiles: map(),
    replay: map(),
    loadProblems: map(),
  };
  // Bytes are decoded without dropping a byte-order mark and without replacing a bad byte, so the
  // text held here is the file, and the blob computed from it is git's. A file that is not UTF-8 throws.
  const text = async (rel: string) =>
    new TextDecoder("utf-8", { ignoreBOM: true, fatal: true }).decode(await Bun.file(`${root}/${rel}`).arrayBuffer());
  const readJson = async (rel: string): Promise<unknown> => {
    const f = Bun.file(`${root}/${rel}`);
    return (await f.exists()) ? JSON.parse(await f.text()) : undefined;
  };
  const sources = (await readJson(`${atlasDir}/sources.json`)) as Partial<Sources> | undefined;
  world.sources = { files: map(sources?.files), projects: map(sources?.projects) };
  world.replay = map((await readJson(`${atlasDir}/replay.json`)) as Record<string, ReplayRecord> | undefined);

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
      if (has(world.entries, id)) problems.push(`the id ${id} is used by more than one entry`);
      world.entries[id] = entry;
      if (problems.length) world.loadProblems![id] = problems;
    }
  }

  // A project is what replay hands to AnTT: its project file and everything under its source directory.
  for (const dir of anttProjects(world).keys()) {
    let src = "src";
    try {
      src = JSON.parse(await text(`${dir}/antt-project.json`)).src ?? "src";
    } catch {}
    const found = scan("**/*", `${root}/${dir}/${src}`).map((f) => `${dir}/${src}/${f}`);
    if (await Bun.file(`${root}/${dir}/antt-project.json`).exists()) found.push(`${dir}/antt-project.json`);
    world.projectFiles[dir] = found.sort();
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
  world.notText = [];
  for (const rel of wanted) {
    if (!plainPath(rel) || !(await Bun.file(`${root}/${rel}`).exists())) continue;
    try {
      world.files[rel] = await text(rel);
    } catch {
      world.notText.push(rel);
    }
  }
  return world;
}
