import Transform.History
import Lean.Data.Json

namespace Transform.History

-- The human supplies a prefix comparison, potential records, and lookup.
-- Which comparison outcomes warrant storing a position?
structure Rule where
  lower : Bool
  equal : Bool
  higher : Bool
  deriving DecidableEq, Repr, Lean.ToJson

def rules : List Rule :=
  [false,true].flatMap fun a => [false,true].flatMap fun b =>
    [false,true].map fun c => ⟨a,b,c⟩

def collect (r : Rule) : List Op → Int → Int → Nat → List (Nat × Nat)
  | [], _, _, _ => []
  | op :: ops, bal, low, i =>
    let next := bal + delta op
    let keep := if next < low then r.lower else if next = low then r.equal else r.higher
    let rest := collect r ops next (min low next) (i+1)
    if keep then ((-next).toNat,i+1) :: rest else rest

-- A descent, retreat, tie and new descent. No examples from the evaluation.
def training : List Op := [.sub 2, .add 1, .sub 1, .sub 1]

def openings := [0,1,2,3]

def fit (r : Rule) : Bool :=
  openings.all fun x => lookup x (collect r training 0 0 0) == first training x

def retained (r : Rule) := (collect r training 0 0 0).length

def winner := (List.range (training.length+1)).findSome? fun cost =>
  rules.find? fun r => fit r && retained r == cost

theorem selected : winner = some ⟨true,false,false⟩ := by rfl

theorem unique_cheapest :
    (rules.filter fun r => fit r && retained r ≤ 2) = [⟨true,false,false⟩] := by rfl

theorem winner_scan (ops : List Op) (bal low : Int) (i : Nat) :
    winner.map (fun r => collect r ops bal low i) = some (scan ops bal low i) := by
  rw [selected, Option.map_some, Option.some.injEq]
  induction ops generalizing bal low i with
  | nil => rfl
  | cons op ops ih =>
    simp only [collect, scan, ih]
    split <;> simp

theorem winner_correct (ops : List Op) (x : Nat) :
    winner.map (fun r => lookup x (collect r ops 0 0 0)) = some (first ops x) := by
  rw [← query_correct, query, summarize]
  simpa [Function.comp_def] using congrArg (Option.map (lookup x)) (winner_scan ops 0 0 0)

-- A family of 2n-step histories. Every bit moves one withdrawal by one
-- step, leaving the final function intact. Opening k reads the kth bit.
def encode : List Bool → List Op
  | [] => []
  | b :: bs => if b then .add 0 :: .sub 1 :: encode bs
               else .sub 1 :: .add 0 :: encode bs

theorem encode_final (bs : List Bool) (x : Nat) : execute (encode bs) x = x - bs.length := by
  induction bs generalizing x with
  | nil => simp [encode,execute]
  | cons b bs ih =>
    cases b <;> change execute (encode bs) (x-1) = _ <;> rw [ih, List.length_cons] <;> omega

private theorem recover_bits (a b : List Bool) (i : Nat)
    (h : ∀ x : Nat, replay (encode a) x i = replay (encode b) x i) : a = b := by
  induction a generalizing b i with
  | nil =>
    cases b with
    | nil => rfl
    | cons bit bits => specialize h 0; cases bit <;> simp [encode,replay,delta] at h
  | cons bit bits ih =>
    have h0 := h 0
    cases b with
    | nil => cases bit <;> simp [encode,replay,delta] at h0
    | cons other rest =>
      have he : bit = other := by
        cases bit <;> cases other <;> simp [encode,replay,delta] at h0 ⊢ <;> omega
      subst other
      have ht : bits = rest := by
        apply ih rest (i+1+1)
        intro x
        specialize h (x+1)
        have h1 : (x : Int) + 1 + -1 = x := by omega
        have h2 : ¬ (x : Int) + 1 < 0 := by omega
        have h3 : ¬ (x : Int) < 0 := by omega
        cases bit <;> simpa [encode, replay, delta, h1, h2, h3] using h
      rw [ht]

/-- Any summary with exact first-shortage readout distinguishes every
    bit string, even restricted to histories with the same final function
    and length. There is no uniform fixed-bit representation. -/
theorem summary_injective {α : Type} (save : List Op → α) (read : α → Nat → Option Nat)
    (correct : ∀ ops x, read (save ops) x = first ops x)
    {a b : List Bool} (h : save (encode a) = save (encode b)) : a = b := by
  apply recover_bits a b 0
  intro x
  change first (encode a) x = first (encode b) x
  rw [← correct, ← correct, h]

open Lean

def report : Json := Json.mkObj [
  ("winner",toJson winner), ("training",toJson (training.map delta)),
  ("openings",toJson openings),
  ("trials", toJson (rules.map fun r => Json.mkObj [
    ("rule",toJson r), ("retained",toJson (retained r)), ("fits",toJson (fit r))]))]

end Transform.History
