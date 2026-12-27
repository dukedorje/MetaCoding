import Transform.Fused
import Generate

namespace Lab.Winner
open Reflect Transform Transform.Fused

-- The generated branch uses the machine primitives directly. The nearest
-- binders are [tail, n, tail, upper, tail, lower, tail, high]. The successor
-- arm also binds the predecessor of the opcode.
private def binary (k i j : Nat) := Term.prim (.lit (.nat k)) (pair (.var i) (.var j))

def direct := Term.dcase (.app (.var 22) (.var 17))
  (triple (.var 7) (binary 0 5 1) (binary 0 3 1))
  (triple (binary 0 8 2) (binary 1 6 2) (.var 4)) bad bad

theorem direct_updates : Updates direct := by
  intro op b lo hi prev self
  cases op <;> exact evalFuel_sound (n := 16) rfl

def engine := Term.app (builder direct) inferTerm

/-- The engine receives the balance quote itself. The self-inspection
    driver around it is outside the scope of this theorem. -/
theorem synth (ops : List Op) :
    Direct [] (.app engine (.lit (reify (program ops)))) (.value (.data (receipt ops))) :=
  synth_with direct_updates ops

theorem priced (ops : List Op) :
    checkReceipt (reify (program ops)) (receipt ops) = some (compress ops) ∧
    ∃ price, ∀ fuel out,
      runPricedWithin fuel (load (compile (.app engine (.lit (reify (program ops)))))) =
        .halted out ↔ price ≤ fuel ∧ out = .value (.data (receipt ops)) :=
  priced_with direct_updates ops

theorem same_engine (t : Term) (h : Data.same (reify t) (reify engine) = true) : t = engine := by
  have eq := congrArg unreify ((Data.same_iff _ _).mp h)
  simpa only [unreify_reify, Option.some.injEq] using eq

-- This is an executable link to the actual result of the search. A different
-- winner requires a new proof even if it passes the same training examples.
def verify (_ : Unit := ()) : Except String Lean.Json := do
  let actual ← Generate.winningEngine ()
  unless Data.same (reify actual) (reify engine) do
    throw "generated winner differs from the proved engine"
  return Lean.Json.mkObj [
    ("sameEngine", Lean.toJson true),
    ("scope", Lean.toJson "bare engine on every reified balance program"),
    ("theorem", Lean.toJson "Lab.Winner.priced")]

end Lab.Winner

namespace Lab.Winner
open Reflect Lean Transform

-- No search at reuse time. Check both the application and its quoted
-- copy before running the exact local template, then validate the result.
def reuse (code : Data) (ops : List Op) : Except String Json := do
  let driver ← Surface.readString (include_str "self.hom")
  let approved := Diagnostic.wrap driver engine
  unless Data.same code (reify approved) do throw "unrecognized winner template"
  let source := reify (program ops)
  let (r,fuel) ← Lab.call approved (.arr [source]) 5000000
  let some out := checkReceipt source r | throw "unverified winner output"
  return Json.mkObj [("replacement",toJson (spelling out)), ("fuel",toJson fuel),
    ("receipt",codeJson r)]

end Lab.Winner
