import { expect, test } from "bun:test";
import { join } from "node:path";
import { lookupScip } from "./lookup";

test("slice lookup follows an exact compiler identity across fixture documents", () => {
  const path = join(import.meta.dir, "fixtures/rust-crate/index.scip");
  const first = lookupScip(path, "area", 1);
  expect(first.limited).toBe(true);
  const exact = lookupScip(path, first.hits[0]!.symbol, 10);
  expect(exact.total_occurrences).toBe(first.total_occurrences);
  expect(exact.hits.some(h => h.document === "src/shapes.rs" && h.definition)).toBe(true);
  expect(exact.hits.some(h => h.document === "src/lib.rs" && !h.definition)).toBe(true);
  expect(lookupScip(path, "rea", 2).total_occurrences).toBe(0);
});
