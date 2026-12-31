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
// HOW ANTT IS ASKED. `antt report --declared` checks the whole project and
// answers in JSON: the verdict, what was taken on trust, and the names each
// module declares. A cited name is admitted when the verdict is `accepted`
// with nothing on trust and the name is declared by the cited file's module.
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
  sourceProblem,
  STATUSES,
  type ReplayRecord,
  type World,
} from "./lib.ts";

/**
 * Axioms a cited Lean proof may rest on, each with the core module that
 * declares it in the pinned toolchain. The module is part of the name: a file
 * can declare an axiom of its own called `propext`. Anything else, sorryAx
 * included, is not admitted.
 */
export const ALLOWED_AXIOMS = ["propext@Init.Core", "Quot.sound@Init.Prelude", "Classical.choice@Init.Prelude"];

/** Kinds of declaration a citation may point at. An axiom, an opaque constant and anything unsafe are not among them. */
export const CITABLE_KINDS = ["theorem", "def", "inductive"];

type Ran = { exit: number; output: string };

/** What the three Lean steps said: compiling the file, replaying it through the kernel, and the probe. */
export interface LeanRun {
  compile: Ran;
  kernel: Ran;
  probe: Ran;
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
        const say = (a: string) => {
          const [name, home] = a.split("@");
          return ALLOWED_AXIOMS.some((x) => x.startsWith(`${name}@`)) ? `an axiom named ${name} that ${home} declares, not the core one` : name;
        };
        out.set(n, extra.length ? `rests on ${extra.map(say).join(", ")}` : "admitted");
      }
    }
  return out;
}

/**
 * What AnTT said about each name of one file, read from `antt report
 * --declared`. `fileInProject` is the cited file's path inside the project.
 * A name is admitted when the whole project is accepted with no axiom, no
 * hole and nothing on trust, and the file's own module declares the name.
 */
export function classifyAntt(exit: number, stdout: string, fileInProject: string, names: string[]): Map<string, string> {
  const out = new Map<string, string>();
  const all = (v: string) => names.forEach((n) => out.set(n, v));
  let report: any;
  try {
    report = JSON.parse(stdout);
  } catch {
    all(exit === 0 ? "the checker's report could not be read" : `the project was not admitted (exit ${exit})`);
    return out;
  }
  const own = new Set<string>((report?.libraries ?? []).flatMap((l: any) => l?.own_modules ?? []));
  const module = (report?.modules ?? []).find((m: any) => own.has(m?.name) && typeof m?.file === "string" && m.file.endsWith(`/${fileInProject}`));
  if (exit !== 0 || report?.verdict !== "accepted") all(`the project's verdict is ${JSON.stringify(report?.verdict)} (exit ${exit}), not accepted`);
  else if (report?.trust?.clean !== true) all("the project is accepted only by taking something on trust");
  else if (!module) all("the checker did not check this file as a module of the project");
  else if (module.verdict !== "accepted") all(`the file's verdict is ${JSON.stringify(module.verdict)}, not accepted`);
  else {
    const declared = get(report.declared as Record<string, string[]>, module.name) ?? [];
    for (const n of names) out.set(n, declared.includes(n) ? "admitted" : "is not a declaration of this file's module");
  }
  return out;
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

/**
 * How a command that must reproduce a record ended. The comparison is of
 * bytes. Exit 127 is the shell saying the command is not there: for a bare
 * tool name that is a missing tool, and for a path it is a missing script,
 * which is a failure.
 */
export function classifyCommand(command: string, exit: number, output: Uint8Array, record: Uint8Array, recordPath: string): string | "tool-missing" {
  if (exit === 127 && !command.trim().split(/\s+/)[0]!.includes("/")) return "tool-missing";
  if (exit !== 0) return `exit ${exit}`;
  return Buffer.from(output).equals(Buffer.from(record)) ? `output:${recordPath}` : "the output differs from the record";
}

/** Longest any one checker run may take. A file that loops is a failed run, not a hung replay. */
const TIMEOUT_MS = 10 * 60 * 1000;

function sh(cmd: string[], cwd: string, env: Record<string, string> = {}): Ran & { stdout: string; bytes: Buffer } {
  const r = Bun.spawnSync(cmd, { cwd, env: { ...process.env, ...env }, stdout: "pipe", stderr: "pipe", timeout: TIMEOUT_MS });
  const bytes = Buffer.concat([r.stdout, r.stderr]);
  return { exit: r.exitCode ?? 124, output: bytes.toString(), stdout: r.stdout.toString(), bytes };
}

function runLean(root: string, file: string, toolchain: string, names: string[], nonce: string): LeanRun | "tool-missing" {
  const none = { exit: 0, output: "" };
  const refused = (why: string): LeanRun => ({ compile: { exit: 2, output: why }, kernel: none, probe: none });
  if (sourceProblem({ checker: "lean", toolchain }, "file")) return refused(`${toolchain} is not a Lean release`);
  const elan = process.env.LEAN ?? join(homedir(), ".elan/bin/lean");
  if (!existsSync(elan)) return "tool-missing";
  const prefix = sh([elan, `+${toolchain}`, "--print-prefix"], root);
  const bin = join(prefix.output.trim(), "bin");
  if (prefix.exit !== 0 || !existsSync(join(bin, "lean")) || !existsSync(join(bin, "leanchecker"))) return "tool-missing";
  const module = basename(file).replace(/\.lean$/, "");
  if (!/^[A-Za-z_][A-Za-z0-9_]*$/.test(module)) return refused(`${basename(file)} is not a module name Lean can load`);
  const dir = mkdtempSync(join(tmpdir(), "atlas-lean-"));
  // The bytes are copied as they are, so Lean reads what the recorded blob names.
  copyFileSync(join(root, file), join(dir, `${module}.lean`));
  const path = `${bin}:${process.env.PATH ?? ""}`;
  const compile = sh([join(bin, "lean"), "-o", `${module}.olean`, `${module}.lean`], dir, { PATH: path, LEAN_PATH: dir });
  if (compile.exit !== 0) return { compile, kernel: none, probe: none };
  // Only the compiled file goes on. Anything else the file wrote beside itself while compiling is left behind.
  const clean = mkdtempSync(join(tmpdir(), "atlas-olean-"));
  copyFileSync(join(dir, `${module}.olean`), join(clean, `${module}.olean`));
  const kernel = sh([join(bin, "leanchecker"), module], clean, { PATH: path, LEAN_PATH: clean });
  if (kernel.exit !== 0) return { compile, kernel, probe: none };
  const probe = sh([join(bin, "lean"), "--run", join(import.meta.dir, "Probe.lean"), nonce, clean, module, ...names], import.meta.dir, { PATH: path });
  return { compile, kernel, probe };
}

/** Compiles one Lean file with a pinned toolchain and says what was found for each name. */
export function askLean(root: string, file: string, toolchain: string, names: string[]): Map<string, string> | "tool-missing" {
  const nonce = randomBytes(12).toString("hex");
  const ran = runLean(root, file, toolchain, names, nonce);
  return ran === "tool-missing" ? ran : classifyLean(ran, names, nonce);
}

/** Runs one AnTT command on a private copy of a project, with the pinned std library mounted. */
function runAntt(root: string, project: string, pin: string, command: string[]): (Ran & { stdout: string }) | "tool-missing" {
  const refused = (why: string) => ({ exit: 2, output: why, stdout: "" });
  if (sourceProblem({ checker: "antt", pin }, "project")) return refused("the pin is not a commit id");
  const cache = join(process.env.XDG_CACHE_HOME ?? join(homedir(), ".cache"), "metacoding/antt", pin);
  const antt = process.env.ANTT_BIN ?? join(cache, "target/release/antt");
  const lib = process.env.ANTT_LIB ?? join(cache, "rattle/antt/lib");
  if (!existsSync(antt) || !existsSync(join(lib, "src"))) return "tool-missing";
  const dir = mkdtempSync(join(tmpdir(), "atlas-antt-"));
  let config: { src?: string; mounts?: Record<string, string> };
  try {
    config = JSON.parse(readFileSync(join(root, project, "antt-project.json"), "utf8"));
  } catch {
    return refused("antt-project.json is missing or is not JSON");
  }
  const src = config.src ?? "src";
  try {
    cpSync(join(root, project, "antt-project.json"), join(dir, "antt-project.json"));
    cpSync(join(root, project, src), join(dir, src), { recursive: true, dereference: true });
    for (const mount of Object.values(config.mounts ?? {})) symlinkSync(lib, join(dir, mount));
    mkdirSync(join(dir, "cache"));
  } catch (err) {
    return refused(`the project could not be set up for the checker: ${(err as Error).message}`);
  }
  return sh([antt, ...command, "--no-cache", src], dir, { ANTT_CACHE_DIR: join(dir, "cache") });
}

/** Checks one AnTT project with a pinned build and says what was found for each name of one of its files. */
export function askAntt(root: string, project: string, pin: string, file: string, names: string[]): Map<string, string> | "tool-missing" {
  const ran = runAntt(root, project, pin, ["report", "--declared"]);
  return ran === "tool-missing" ? ran : classifyAntt(ran.exit, ran.stdout, file.slice(project.length + 1), names);
}

/** Runs a project that must be rejected and says how it ended. */
export function askRejection(root: string, project: string, pin: string, message: string): string {
  const ran = runAntt(root, project, pin, ["check"]);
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
  const witnesses = new Map<string, string>();
  for (const id of live) {
    const e = world.entries[id]!;
    for (const c of ownCites(e)) namesByFile.set(c.file, (namesByFile.get(c.file) ?? new Set()).add(c.name));
    for (const p of ownProjects(e)) witnesses.set(JSON.stringify([p.project, p.message]), "");
  }

  const declSeen = new Map<string, string>();
  const missing = new Set<string>();
  for (const [file, names] of namesByFile) {
    const src = get(world.sources.files, file)!;
    const list = [...names].sort();
    let said: Map<string, string> | "tool-missing";
    try {
      said = src.checker === "lean" ? askLean(root, file, src.toolchain, list) : askAntt(root, src.project, src.pin, file, list);
    } catch (err) {
      // One file's trouble is that file's failure. It does not stop the replay of the others.
      said = new Map(list.map((n) => [n, `the checker could not be run: ${(err as Error).message}`]));
    }
    if (said === "tool-missing") missing.add(file);
    else for (const [n, v] of said) declSeen.set(`decl:${file}#${n}`, v);
  }
  for (const key of witnesses.keys()) {
    const [project, message] = JSON.parse(key) as [string, string];
    try {
      witnesses.set(key, askRejection(root, project, get(world.sources.projects, project)!.pin, message));
    } catch (err) {
      witnesses.set(key, `the checker could not be run: ${(err as Error).message}`);
    }
  }
  const commandRuns = new Map<string, ReturnType<typeof sh>>();

  const records: Record<string, ReplayRecord> = Object.create(null);
  const summary: ReplaySummary = { written: [], failed: [], toolMissing: [], skipped: [...incomplete].sort() };
  for (const id of live) {
    const e = world.entries[id]!;
    const mine = new Map(declSeen);
    let blocked = ownCites(e).some((c) => missing.has(c.file));
    for (const p of ownProjects(e)) {
      const seen = witnesses.get(JSON.stringify([p.project, p.message]))!;
      if (seen === "tool-missing") blocked = true;
      else mine.set(`project:${p.project}`, seen);
    }
    for (const c of ownCommands(e)) {
      const ran = commandRuns.get(c.command) ?? sh(["sh", "-c", c.command], root);
      commandRuns.set(c.command, ran);
      const seen = classifyCommand(c.command, ran.exit, ran.bytes, readFileSync(join(root, c.record)), c.record);
      if (seen === "tool-missing") blocked = true;
      else mine.set(`command:${c.command}`, seen);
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

/** The command: replays the atlas under `root`, writes `replay.json`, prints what happened and returns the exit code. */
export async function main(root: string): Promise<number> {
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
  return summary.failed.length || summary.toolMissing.length || summary.skipped.length ? 1 : 0;
}

if (import.meta.main) process.exit(await main(resolve(import.meta.dir, "../..")));
