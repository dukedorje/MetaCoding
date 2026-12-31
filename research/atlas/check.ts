// Reports a named status for every atlas entry. Needs only the repository:
// it runs no proof checker. A status that depends on replay ("refuted",
// "model-only", "checked") means the last replay passed and nothing it read
// has changed since, not that the proofs were rerun now. Run replay.ts for that.
//
//   bun research/atlas/check.ts          the report, exit 1 if anything is urgent
//   bun research/atlas/check.ts --json   the same report as JSON

import { resolve } from "node:path";
import { evaluate, loadWorld, STATUSES, type Report } from "./lib.ts";

export function render(report: Report): string {
  const out: string[] = [];
  const width = Math.max(...report.entries.map((e) => e.id.length), 2);
  for (const e of report.entries) {
    const kind = e.type === "edge" ? (e.kind ?? "edge") : e.type;
    out.push(`${e.status.padEnd(13)} ${e.id.padEnd(width)}  ${kind}${e.as_equality ? ", usable as an equality" : ""}`);
    for (const r of e.reasons) out.push(`${" ".repeat(14)}${r}`);
    if (e.cost) {
      const c = e.cost;
      const parts = [`mapping ${c.mapping}`, `obligations ${c.obligations}`];
      if (c.crossed) parts.push(`crossed ${c.crossed}`);
      if (c.priced_against) parts.push(`direct proofs ${c.priced_against}`);
      out.push(`${" ".repeat(14)}lines: ${parts.join(", ")}`);
    }
  }
  out.push("");
  out.push(STATUSES.map((s) => `${s} ${report.counts[s]}`).join("  "));
  return out.join("\n");
}

if (import.meta.main) {
  const root = resolve(import.meta.dir, "../..");
  const report = evaluate(await loadWorld(root));
  console.log(process.argv.includes("--json") ? JSON.stringify(report, null, 2) : render(report));
  process.exit(report.exit);
}
