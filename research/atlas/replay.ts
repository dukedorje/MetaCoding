// Reruns every cited proof and mutant with its pinned checker and writes
// research/atlas/replay.json. This is the only writer of that file. A record
// is bound to the entry's closure and to the blobs of the files it read, so
// check.ts can tell later whether anything moved. See openspec/changes/add-atlas.
//
//   bun research/atlas/replay.ts
//
// Needs Lean through elan and the pinned AnTT build. LEAN, ANTT_BIN and
// ANTT_LIB override where they are found. A missing checker is reported as
// tool-missing and leaves the old record alone: it is not a failed proof and
// it is not a rejected mutant.

import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, symlinkSync, writeFileSync } from "node:fs";
import { homedir, tmpdir } from "node:os";
import { basename, join, resolve } from "node:path";
import {
  evaluate,
  expectedOutcomes,
  loadWorld,
  makeRecord,
  ownCites,
  ownCommands,
  ownProjects,
  STATUSES,
  type ReplayRecord,
  type World,
} from "./lib.ts";

/** Axioms a cited Lean proof may rest on. Anything else, sorryAx included, is not admitted. */
export const ALLOWED_AXIOMS = ["propext", "Quot.sound", "Classical.choice"];

/** What Lean said about each name, from the `#print axioms` lines replay appended. */
export function classifyLean(exit: number, output: string, names: string[]): Record<string, string> {
  const reported = new Map<string, string[]>();
  for (const line of output.split("\n")) {
    const some = line.match(/^'(.+)' depends on axioms: \[(.*)\]$/);
    const none = line.match(/^'(.+)' does not depend on any axioms$/);
    if (some) reported.set(some[1]!, some[2]!.split(",").map((s) => s.trim()).filter(Boolean));
    else if (none) reported.set(none[1]!, []);
  }
  const out: Record<string, string> = {};
  for (const n of names) {
    const axioms = reported.get(n);
    if (exit !== 0) out[n] = `the file did not compile (exit ${exit})`;
    else if (!axioms) out[n] = "not reported by the checker";
    else {
      const extra = axioms.filter((a) => !ALLOWED_AXIOMS.includes(a));
      out[n] = extra.length ? `rests on ${extra.join(", ")}` : "admitted";
    }
  }
  return out;
}

/** Whether AnTT admitted every declaration of one file of a project. */
export function classifyAntt(exit: number, output: string, fileInProject: string): string {
  if (exit !== 0) return `the project was not admitted (exit ${exit})`;
  const esc = fileInProject.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  return new RegExp(`${esc}: [1-9]\\d* declaration\\(s\\) admitted, 0 rejected, 0 with holes`).test(output)
    ? "admitted"
    : "the checker did not report this file fully admitted";
}

/**
 * A project that must be rejected. Only exit 1 with the stated message is the
 * expected outcome. Any other ending is named for what it was, so a crash or
 * an unrelated error is never read as the intended rejection.
 */
export function classifyRejection(exit: number, output: string, message: string): string {
  if (exit === 0) return "admitted";
  if (exit !== 1) return `the checker failed (exit ${exit})`;
  return new RegExp(message).test(output) ? `rejected:${message}` : "rejected with another message";
}

type Ran = { exit: number; output: string } | "tool-missing";

function sh(cmd: string[], cwd: string, env: Record<string, string> = {}): { exit: number; output: string } {
  const r = Bun.spawnSync(cmd, { cwd, env: { ...process.env, ...env }, stdout: "pipe", stderr: "pipe" });
  return { exit: r.exitCode, output: r.stdout.toString() + r.stderr.toString() };
}

function runLean(root: string, file: string, toolchain: string, names: string[]): Ran {
  const lean = process.env.LEAN ?? join(homedir(), ".elan/bin/lean");
  if (!existsSync(lean)) return "tool-missing";
  const dir = mkdtempSync(join(tmpdir(), "atlas-lean-"));
  const copy = join(dir, basename(file));
  writeFileSync(copy, readFileSync(join(root, file), "utf8") + "\n" + names.map((n) => `#print axioms ${n}`).join("\n") + "\n");
  if (sh([lean, `+${toolchain}`, "--version"], dir).exit !== 0) return "tool-missing";
  return sh([lean, `+${toolchain}`, basename(file)], dir);
}

function runAntt(root: string, project: string, pin: string): Ran {
  const cache = join(process.env.XDG_CACHE_HOME ?? join(homedir(), ".cache"), "metacoding/antt", pin);
  const antt = process.env.ANTT_BIN ?? join(cache, "target/release/antt");
  const lib = process.env.ANTT_LIB ?? join(cache, "rattle/antt/lib");
  if (!existsSync(antt) || !existsSync(join(lib, "src"))) return "tool-missing";
  const dir = mkdtempSync(join(tmpdir(), "atlas-antt-"));
  const config = JSON.parse(readFileSync(join(root, project, "antt-project.json"), "utf8"));
  cpSync(join(root, project, "antt-project.json"), join(dir, "antt-project.json"));
  cpSync(join(root, project, config.src), join(dir, config.src), { recursive: true });
  for (const mount of Object.values(config.mounts ?? {}) as string[]) symlinkSync(lib, join(dir, mount));
  mkdirSync(join(dir, "cache"));
  return sh([antt, "check", "--no-cache", config.src], dir, { ANTT_CACHE_DIR: join(dir, "cache") });
}

export interface ReplaySummary {
  written: string[];
  failed: string[];
  toolMissing: string[];
  skipped: string[];
}

/** Runs the checkers and returns the new records. Does not write. */
export function replay(root: string, world: World): { records: Record<string, ReplayRecord>; summary: ReplaySummary } {
  const before = evaluate(world);
  const incomplete = new Set(before.entries.filter((e) => e.status === "incomplete").map((e) => e.id));
  const live = Object.keys(world.entries).filter((id) => !incomplete.has(id) && expectedOutcomes(world.entries[id]!).length);

  // What to ask each checker, gathered across entries so each file runs once.
  const namesByFile = new Map<string, Set<string>>();
  const projects = new Set<string>();
  const commands = new Map<string, string>();
  for (const id of live) {
    const e = world.entries[id]!;
    for (const c of ownCites(e)) namesByFile.set(c.file, (namesByFile.get(c.file) ?? new Set()).add(c.name));
    for (const p of ownProjects(e)) projects.add(p.project);
    for (const c of ownCommands(e)) commands.set(c.command, c.record);
  }

  const seen: Record<string, string> = {};
  const missing = new Set<string>();
  for (const [file, names] of namesByFile) {
    const src = world.sources.files[file]!;
    const list = [...names].sort();
    if (src.checker === "lean") {
      const ran = runLean(root, file, src.toolchain, list);
      if (ran === "tool-missing") missing.add(file);
      else for (const [n, v] of Object.entries(classifyLean(ran.exit, ran.output, list))) seen[`decl:${file}#${n}`] = v;
    } else {
      const ran = runAntt(root, src.project, src.pin);
      if (ran === "tool-missing") missing.add(file);
      else {
        const v = classifyAntt(ran.exit, ran.output, file.slice(src.project.length + 1));
        for (const n of list) seen[`decl:${file}#${n}`] = v;
      }
    }
  }
  const projectRuns = new Map<string, Ran>();
  for (const p of projects) projectRuns.set(p, runAntt(root, p, world.sources.projects[p]!.pin));
  for (const [command, record] of commands) {
    const ran = sh(["sh", "-c", command], root);
    seen[`command:${command}`] =
      ran.exit !== 0 ? `exit ${ran.exit}` : ran.output === world.files[record] ? `output:${record}` : "the output differs from the record";
  }

  const records: Record<string, ReplayRecord> = {};
  const summary: ReplaySummary = { written: [], failed: [], toolMissing: [], skipped: [...incomplete].sort() };
  for (const id of live.sort()) {
    const e = world.entries[id]!;
    const mine = { ...seen };
    let blocked = ownCites(e).some((c) => missing.has(c.file));
    for (const p of ownProjects(e)) {
      const ran = projectRuns.get(p.project)!;
      if (ran === "tool-missing") blocked = true;
      else mine[`project:${p.project}`] = classifyRejection(ran.exit, ran.output, p.message);
    }
    if (blocked) {
      summary.toolMissing.push(id);
      if (world.replay[id]) records[id] = world.replay[id]!;
      continue;
    }
    records[id] = makeRecord(world, id, mine);
    (records[id]!.result === "pass" ? summary.written : summary.failed).push(id);
  }
  return { records, summary };
}

if (import.meta.main) {
  const root = resolve(import.meta.dir, "../..");
  const world = await loadWorld(root);
  const { records, summary } = replay(root, world);
  await Bun.write(join(root, "research/atlas/replay.json"), JSON.stringify(records, null, 2) + "\n");

  for (const id of summary.failed) {
    console.log(`replay-failed  ${id}`);
    for (const o of records[id]!.outcomes) if (o.seen !== o.expect) console.log(`               ${o.subject}: expected ${o.expect}, saw ${o.seen}`);
  }
  for (const id of summary.toolMissing) console.log(`tool-missing   ${id}`);
  for (const id of summary.skipped) console.log(`skipped        ${id} (incomplete; run check.ts)`);
  console.log(`replayed ${summary.written.length + summary.failed.length} entries: ${summary.written.length} passed, ${summary.failed.length} failed, ${summary.toolMissing.length} tool-missing, ${summary.skipped.length} skipped`);

  const after = evaluate({ ...world, replay: records });
  console.log(STATUSES.map((s) => `${s} ${after.counts[s]}`).join("  "));
  process.exit(summary.failed.length || summary.toolMissing.length || summary.skipped.length ? 1 : 0);
}
