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
// WHAT THIS IS NOT. Replay asks the proof checker and believes its answer. It
// is not a second kernel. A Lean file can switch its own kernel check off;
// replay refuses the one option that does so by name and has no general
// defense. Treat a file from someone you do not trust as unchecked.

import { randomBytes } from "node:crypto";
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, symlinkSync, writeFileSync } from "node:fs";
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

/**
 * The lines replay appends to a copy of a Lean file. Each name gets a block
 * fenced by a marker carrying `nonce`, a value chosen for this run. Only
 * output inside a block with the right nonce is believed, so nothing the file
 * prints for itself can stand in for the checker's answer, and a file that
 * stops early leaves its names unreported.
 */
export function leanProbe(names: string[], nonce: string): string {
  return names
    .map((n) =>
      [`#eval IO.println "ATLAS-BEGIN ${nonce} ${n}"`, `#print ${n}`, `#print axioms ${n}`, `#eval IO.println "ATLAS-END ${nonce} ${n}"`].join("\n"),
    )
    .join("\n");
}

/** What Lean said about each name, read from that name's fenced block. */
export function classifyLean(exit: number, output: string, names: string[], nonce: string): Map<string, string> {
  const out = new Map<string, string>();
  for (const n of names) {
    const begin = `ATLAS-BEGIN ${nonce} ${n}\n`;
    const end = `ATLAS-END ${nonce} ${n}`;
    const from = output.indexOf(begin);
    const to = from < 0 ? -1 : output.indexOf(end, from);
    if (exit !== 0) out.set(n, `the file did not compile (exit ${exit})`);
    else if (from < 0 || to < 0) out.set(n, "not reported by the checker");
    else {
      const block = output.slice(from + begin.length, to);
      // `#print` shows the declaration as the checker holds it, under its full
      // name. Only a plain theorem or definition of exactly the cited name
      // counts: not `unsafe def`, `opaque` or `axiom`, and not a different
      // declaration the short name happened to resolve to.
      const words = block.replace(/^(?:@\[[^\]]*\]\s*)+/, "").split(/\s+/);
      const modifiers: string[] = [];
      while (["unsafe", "private", "protected", "noncomputable", "partial"].includes(words[0] ?? "")) modifiers.push(words.shift()!);
      const kind = [...modifiers.filter((m) => m !== "protected" && m !== "noncomputable"), words[0] ?? "unreadable"].join(" ");
      const printed = words[1] ?? "";
      const some = block.match(/' depends on axioms: \[([\s\S]*?)\]/);
      const none = /' does not depend on any axioms/.test(block);
      if (kind !== "theorem" && kind !== "def") out.set(n, `is not a plain theorem or definition (${kind})`);
      else if (printed !== n) out.set(n, `the checker resolved this name to ${printed}`);
      else if (!some && !none) out.set(n, "not reported by the checker");
      else {
        const axioms = some ? some[1]!.split(",").map((s) => s.trim()).filter(Boolean) : [];
        const extra = axioms.filter((a) => !ALLOWED_AXIOMS.includes(a));
        out.set(n, extra.length ? `rests on ${extra.join(", ")}` : "admitted");
      }
    }
  }
  return out;
}

/** Text in a Lean file that turns the kernel check off. Refused by name; see the header. */
export function leanSwitchesOffKernel(content: string): boolean {
  return /debug\.skipKernelTC/.test(content);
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

function sh(cmd: string[], cwd: string, env: Record<string, string> = {}): { exit: number; output: string } {
  const r = Bun.spawnSync(cmd, { cwd, env: { ...process.env, ...env }, stdout: "pipe", stderr: "pipe" });
  return { exit: r.exitCode, output: r.stdout.toString() + r.stderr.toString() };
}

function runLean(root: string, file: string, toolchain: string, names: string[], nonce: string): Ran {
  const lean = process.env.LEAN ?? join(homedir(), ".elan/bin/lean");
  if (!existsSync(lean)) return "tool-missing";
  const dir = mkdtempSync(join(tmpdir(), "atlas-lean-"));
  writeFileSync(join(dir, basename(file)), `${readFileSync(join(root, file), "utf8")}\n${leanProbe(names, nonce)}\n`);
  if (sh([lean, `+${toolchain}`, "--version"], dir).exit !== 0) return "tool-missing";
  return sh([lean, `+${toolchain}`, basename(file)], dir);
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

  const nonce = randomBytes(12).toString("hex");
  const declSeen = new Map<string, string>();
  const missing = new Set<string>();
  for (const [file, names] of namesByFile) {
    const src = get(world.sources.files, file)!;
    const list = [...names].sort();
    const put = (n: string, v: string) => declSeen.set(`decl:${file}#${n}`, v);
    if (src.checker === "lean") {
      if (leanSwitchesOffKernel(get(world.files, file) ?? "")) {
        for (const n of list) put(n, "the file switches off the kernel check");
        continue;
      }
      const ran = runLean(root, file, src.toolchain, list, nonce);
      if (ran === "tool-missing") missing.add(file);
      else for (const [n, v] of classifyLean(ran.exit, ran.output, list, nonce)) put(n, v);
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
