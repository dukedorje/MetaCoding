/** Emit Lean for the selected fold and for the saturating impostor. Scratch only. */
process.env.SEARCH_LIB = "1";
const { leanFold, classify, counterexample } = await import("./search.ts");

const out = process.env.SEARCH_OUT;
if (!out) throw new Error("SEARCH_OUT is required");
const compare = await Bun.file(new URL("../compare-lean/src/Compare.lean", import.meta.url)).text();
const { refuted, held } = classify();
const selected = held.find((c) => c.dir === "L" && c.enc === "plus")!;
const impostor = refuted.find((c) => c.dir === "L" && c.enc === "sat")!;
const fold = leanFold(selected);
const bad = leanFold(impostor);
const witness = counterexample(impostor);
if (!witness) throw new Error("expected a distinguishing history");
const next = JSON.stringify(witness);
console.log("counterexample", next);

const cert = `
-- Generated from the same grammar as search.ts. Not a proof of pickLatest.

theorem selected_defeq :
    (∀ xs, ${fold} = stream xs) = (∀ xs, fromSent (streamSent xs) = stream xs) := rfl

theorem selected_universal (xs : List Nat) : ${fold} = batch xs := by
  rw [← stream_batch xs]
  exact decode_stream xs

theorem impostor_refuted :
    ${bad.replaceAll("xs", next)} ≠ stream ${next} := by decide

#print axioms selected_defeq
#print axioms selected_universal
#print axioms impostor_refuted
`;

const rejected = `
-- Reusing decode_stream for the saturating survivor must not type-check.
theorem impostor_cannot_reuse_decode : ∀ xs, ${bad} = stream xs :=
  decode_stream
`;

await Bun.write(`${out}/SearchCert.lean`, compare + cert);
await Bun.write(`${out}/SearchReject.lean`, compare + rejected);
console.log("emitted", fold);
