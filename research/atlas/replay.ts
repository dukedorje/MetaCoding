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
//
// HOW LEAN IS ASKED. A cited file is compiled on its own, its declarations
// are replayed through the kernel by Lean's `leanchecker`, and a separate
// program, Probe.lean, reads the compiled result and reports each name. No
// command is appended to the cited file and nothing it prints is read.
//
// WHAT THIS IS NOT. Compiling a file runs whatever code the file contains.
// Replay defends against a forged answer and an unchecked declaration. It
// does not defend against a file that attacks the machine it is compiled on.

import { randomBytes } from "node:crypto";
import { copyFileSync, cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, symlinkSync } from "node:fs";
import { homedir, tmpdir } from "node:os";
import { basename, join, resolve } from "node:path";
import {
  evaluate,
  expectedOutcomes,
  get,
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

/** Kinds of declaration a citation may point at. An axiom, an opaque constant and an unsafe definition are not among them. */
export const CITABLE_KINDS = ["theorem", "def", "inductive"];

/** What the three Lean steps said: compiling the file, replaying it through the kernel, and the probe. */
export interface LeanRun {
  compile: { exit: number; output: string };
  kernel: { exit: number; output: string };
  probe: { exit: number; output: string };
}

/**
 * What Lean said about each name. Only a probe line carrying this run's
 * `nonce` is read, and only when the probe reached its last line.
 */
export function classifyLean(run: LeanRun, names: string[], nonce: string): Map<string, string> {
  const out = new Map<string, string>();
  const lines = run.probe.output.split("\n");
  const all = (v: string) => names.forEach((n) => out.set(n, v));
  if (run.compile.exit !== 0) all(`the file did not compile (exit ${run.compile.exit})`);
  else if (run.kernel.exit !== 0) all("the kernel rejected the file when its declarations were replayed");
  else if (lines.includes(`ATLAS ${nonce} MODULE-SYSTEM`)) all("the file uses the module system, which replay cannot read");
  else if (run.probe.exit !== 0 || !lines.includes(`ATLAS ${nonce} DONE`)) all("not reported by the checker");
  else
    for (const n of names) {
      const head = `ATLAS ${nonce} ${n} `;
      const line = lines.find((l) => l.startsWith(head))?.slice(head.length);
      const m = line?.match(/^kind=(\S+) here=(true|false) axioms=\[(.*)\]$/);
      if (line === "absent") out.set(n, "the checker holds no declaration of this name");
      else if (!m) out.set(n, "not reported by the checker");
      else if (m[2] !== "true") out.set(n, "is declared in another file, not this one");
      else if (!CITABLE_KINDS.includes(m[1]!)) out.set(n, `is not a theorem, definition or type (${m[1]})`);
      else {
        const extra = m[3]!.split(",").map((s) => s.trim()).filter((a) => a && !ALLOWED_AXIOMS.includes(a));
        out.set(n, extra.length ? `rests on ${extra.join(", ")}` : "admitted");
      }
    }
  return out;
}

/** Whether AnTT admitted every declaration of one file of a project, with no axiom, hole or rejection. */
export function classifyAntt(exit: number, output: string, fileInProject: string): string {
  if (exit !== 0) return `the project was not admitted (exit ${exit})`;
  const esc = fileInProject.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  if (new RegExp(`^${esc}: [1-9]\\d* declaration\\(s\\) admitted, 0 rejected, 0 with holes$`, "m").test(output)) return "admitted";
  if (new RegExp(`^${esc}: .*\\baxioms?\\b`, "m").test(output)) return "the file declares an axiom";
  return "the checker did not report this file fully admitted";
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

/** Longest any one checker run may take. A file that loops is a failed run, not a hung replay. */
const TIMEOUT_MS = 10 * 60 * 1000;

function sh(cmd: string[], cwd: string, env: Record<string, string> = {}): { exit: number; output: string } {
  const r = Bun.spawnSync(cmd, { cwd, env: { ...process.env, ...env }, stdout: "pipe", stderr: "pipe", timeout: TIMEOUT_MS });
  return { exit: r.exitCode ?? 124, output: r.stdout.toString() + r.stderr.toString() };
}

function runLean(root: string, file: string, toolchain: string, names: string[], nonce: string): LeanRun | "tool-missing" {
  const elan = process.env.LEAN ?? join(homedir(), ".elan/bin/lean");
  if (!existsSync(elan)) return "tool-missing";
  const prefix = sh([elan, `+${toolchain}`, "--print-prefix"], root);
  const bin = join(prefix.output.trim(), "bin");
  if (prefix.exit !== 0 || !existsSync(join(bin, "lean")) || !existsSync(join(bin, "leanchecker"))) return "tool-missing";
  const module = basename(file).replace(/\.lean$/, "");
  const none = { exit: 0, output: "" };
  if (!/^[A-Za-z_][A-Za-z0-9_]*$/.test(module)) return { compile: { exit: 2, output: `${basename(file)} is not a module name Lean can load` }, kernel: none, probe: none };
  const dir = mkdtempSync(join(tmpdir(), "atlas-lean-"));
  // The bytes are copied as they are, so Lean reads what the recorded blob names.
  copyFileSync(join(root, file), join(dir, `${module}.lean`));
  const env = { PATH: `${bin}:${process.env.PATH ?? ""}`, LEAN_PATH: dir };
  const compile = sh([join(bin, "lean"), "-o", `${module}.olean`, `${module}.lean`], dir, env);
  if (compile.exit !== 0) return { compile, kernel: none, probe: none };
  const kernel = sh([join(bin, "leanchecker"), module], dir, env);
  if (kernel.exit !== 0) return { compile, kernel, probe: none };
  // The probe runs from its own directory with the same toolchain.
  const probe = sh([join(bin, "lean"), "--run", join(import.meta.dir, "Probe.lean"), nonce, dir, module, ...names], import.meta.dir, { PATH: env.PATH });
  return { compile, kernel, probe };
}

/** Compiles one Lean file with a pinned toolchain and says what was found for each name. */
export function askLean(root: string, file: string, toolchain: string, names: string[]): Map<string, string> | "tool-missing" {
  const nonce = randomBytes(12).toString("hex");
  const ran = runLean(root, file, toolchain, names, nonce);
  return ran === "tool-missing" ? ran : classifyLean(ran, names, nonce);
}

function runAntt(root: string, project: string, pin: string): Ran {
  const cache = join(process.env.XDG_CACHE_HOME ?? join(homedir(), ".cache"), "metacoding/antt", pin);
  const antt = process.env.ANTT_BIN ?? join(cache, "target/release/antt");
  const lib = process.env.ANTT_LIB ?? join(cache, "rattle/antt/lib");
  if (!existsSync(antt) || !existsSync(join(lib, "src"))) return "tool-missing";
  const dir = mkdtempSync(join(tmpdir(), "atlas-antt-"));
  let config: { src?: string; mounts?: Record<string, string> };
  try {
    config = JSON.parse(readFileSync(join(root, project, "antt-project.json"), "utf8"));
  } catch {
    return { exit: 2, output: "antt-project.json is missing or is not JSON" };
  }
  const src = config.src ?? "src";
  cpSync(join(root, project, "antt-project.json"), join(dir, "antt-project.json"));
  cpSync(join(root, project, src), join(dir, src), { recursive: true, dereference: true });
  for (const mount of Object.values(config.mounts ?? {})) symlinkSync(lib, join(dir, mount));
  mkdirSync(join(dir, "cache"));
  return sh([antt, "check", "--no-cache", src], dir, { ANTT_CACHE_DIR: join(dir, "cache") });
}

/** Runs a project that must be rejected and says how it ended. */
export function askRejection(root: string, project: string, pin: string, message: string): string {
  const ran = runAntt(root, project, pin);
  return ran === "tool-missing" ? ran : classifyRejection(ran.exit, ran.output, message);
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
  const live = Object.keys(world.entries)
    .filter((id) => !incomplete.has(id) && expectedOutcomes(world.entries[id]!).length)
    .sort();

  // What to ask each checker, gathered across entries so each file runs once.
  const namesByFile = new Map<string, Set<string>>();
  const projects = new Set<string>();
  for (const id of live) {
    const e = world.entries[id]!;
    for (const c of ownCites(e)) namesByFile.set(c.file, (namesByFile.get(c.file) ?? new Set()).add(c.name));
    for (const p of ownProjects(e)) projects.add(p.project);
  }

  const declSeen = new Map<string, string>();
  const missing = new Set<string>();
  for (const [file, names] of namesByFile) {
    const src = get(world.sources.files, file)!;
    const list = [...names].sort();
    const put = (n: string, v: string) => declSeen.set(`decl:${file}#${n}`, v);
    if (src.checker === "lean") {
      const said = askLean(root, file, src.toolchain, list);
      if (said === "tool-missing") missing.add(file);
      else for (const [n, v] of said) put(n, v);
    } else {
      const ran = runAntt(root, src.project, src.pin);
      if (ran === "tool-missing") missing.add(file);
      else {
        const v = classifyAntt(ran.exit, ran.output, file.slice(src.project.length + 1));
        for (const n of list) put(n, v);
      }
    }
  }
  const projectRuns = new Map<string, Ran>();
  for (const p of projects) projectRuns.set(p, runAntt(root, p, get(world.sources.projects, p)!.pin));
  const commandRuns = new Map<string, { exit: number; output: string }>();

  const records: Record<string, ReplayRecord> = Object.create(null);
  const summary: ReplaySummary = { written: [], failed: [], toolMissing: [], skipped: [...incomplete].sort() };
  for (const id of live) {
    const e = world.entries[id]!;
    const mine = new Map(declSeen);
    let blocked = ownCites(e).some((c) => missing.has(c.file));
    for (const p of ownProjects(e)) {
      const ran = projectRuns.get(p.project)!;
      if (ran === "tool-missing") blocked = true;
      else mine.set(`project:${p.project}`, classifyRejection(ran.exit, ran.output, p.message));
    }
    for (const c of ownCommands(e)) {
      const ran = commandRuns.get(c.command) ?? sh(["sh", "-c", c.command], root);
      commandRuns.set(c.command, ran);
      // 127 is the shell saying the command does not exist: a missing tool, not a differing output.
      if (ran.exit === 127) blocked = true;
      else
        mine.set(
          `command:${c.command}`,
          ran.exit !== 0 ? `exit ${ran.exit}` : ran.output === get(world.files, c.record) ? `output:${c.record}` : "the output differs from the record",
        );
    }
    if (blocked) {
      summary.toolMissing.push(id);
      const old = get(world.replay, id);
      if (old) records[id] = old;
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
  await Bun.write(join(root, "research/atlas/replay.json"), JSON.stringify({ ...records }, null, 2) + "\n");

  for (const id of summary.failed) {
    console.log(`replay-failed  ${id}`);
    for (const o of records[id]!.outcomes) if (o.seen !== o.expect) console.log(`               ${o.subject}: expected ${o.expect}, saw ${o.seen}`);
  }
  for (const id of summary.toolMissing) console.log(`tool-missing   ${id}`);
  for (const id of summary.skipped) console.log(`skipped        ${id} (incomplete; run check.ts)`);
  console.log(
    `replayed ${summary.written.length + summary.failed.length} entries: ${summary.written.length} passed, ${summary.failed.length} failed, ${summary.toolMissing.length} tool-missing, ${summary.skipped.length} skipped`,
  );

  const after = evaluate({ ...world, replay: records });
  console.log(STATUSES.map((s) => `${s} ${after.counts[s]}`).join("  "));
  process.exit(summary.failed.length || summary.toolMissing.length || summary.skipped.length ? 1 : 0);
}
