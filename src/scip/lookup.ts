import { readFileSync } from "node:fs";
import { scip } from "@sourcegraph/scip-typescript/src/scip.ts";
import { parseScipSymbol } from "./symbol";

// Keep raw document paths and compiler identities. Independently built parts
// can use different project roots or reuse the same project-relative identity.
export function lookupScip(path: string, name: string, limit: number) {
  if (!Number.isSafeInteger(limit) || limit < 1 || limit > 100) {
    throw new Error("--limit must be an integer between 1 and 100");
  }
  const index = scip.Index.deserialize(readFileSync(path));
  const hits = [];
  let total = 0;
  const matches = new Map<string, boolean>();
  for (const doc of index.documents) {
    for (const occurrence of doc.occurrences) {
      const raw = occurrence.symbol;
      if (!raw.includes(name) || raw.startsWith("local ")) continue;
      if (!matches.has(raw)) {
        const symbol = parseScipSymbol(raw);
        matches.set(raw, raw === name || (symbol?.descriptors.at(-1)?.name === name));
      }
      if (!matches.get(raw)) continue;
      total++;
      if (hits.length < limit) hits.push({
        document: doc.relative_path, symbol: raw, range_zero_based: occurrence.range,
        role_bits: occurrence.symbol_roles,
        definition: Boolean(occurrence.symbol_roles & scip.SymbolRole.Definition),
      });
    }
  }
  return {
    artifact: path, project_root: index.metadata?.project_root, documents: index.documents.length,
    name, total_occurrences: total, limited: total > hits.length, hits,
  };
}
