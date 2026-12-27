import Transform.Balance
import Questions
import Lean.Data.Json

open Transform

/- A question costs one observation. Predicting from a hypothesis is separate
   work. This module has no access to a hidden implementation. -/
namespace Lab
open Inquiry Lean

structure Packet where
  bound : Nat
  menu : List Nat
  observations : List (Nat × Nat)
  prefer : List Nat := []
  deriving FromJson, ToJson

def models (bound : Nat) : List Summary :=
  (List.range (bound + 1)).flatMap fun d =>
    (List.range (bound + 1)).map fun c => ⟨d, c⟩

def survivors (p : Packet) := retainAll (models p.bound) Summary.apply p.observations

def summaryJson (s : Summary) := Json.mkObj [
  ("debit", toJson s.debit), ("credit", toJson s.credit)]

def nextQuestion (p : Packet) (ms : List Summary) (ascending := false) : Option Nat :=
  if ascending then p.menu.mergeSort.find? fun x => !unanimous ms Summary.apply x
  else choose ms p.menu Summary.apply p.prefer

/-- Deductions are relative to the explicitly supplied family. No extrapolation
    from an empty set. A request for more scope is never an executed probe. -/
def advise (p : Packet) (ascending := false) : Json := Id.run do
  let ms := survivors p
  let result := [("remaining", toJson ms.length), ("conditionalOnBound", toJson p.bound)]
  let some first := ms.head? | return Json.mkObj (("status", toJson "inconsistent") :: result)
  let fixed := p.menu.filter fun x =>
    !(p.observations.any (·.1 == x)) && unanimous ms Summary.apply x
  let facts := fixed.map fun x => (x, first.apply x)
  let base := ("deduced", toJson facts) :: result
  if ms.length == 1 then
    return Json.mkObj ([("status", toJson "unique-in-family"), ("model", summaryJson first)] ++ base)
  match nextQuestion p ms ascending with
  | some x =>
    let answers := (ms.map fun s => s.apply x).eraseDups.mergeSort
    let sizes := answers.map fun y => (y, (retain ms Summary.apply x y).length)
    return Json.mkObj ([("status", toJson "ask"), ("input", toJson x), ("branches", toJson sizes),
      ("worst", toJson (worst ms Summary.apply x))] ++ base)
  | none =>
    let request := choose ms [0, p.bound] Summary.apply []
    let pair := ms.take 2
    return Json.mkObj ([("status", toJson "no-legal-separator"), ("alternatives", toJson (pair.map summaryJson)),
      ("requestOnly", toJson request)] ++ base)

theorem consistent_iff (p : Packet) (s : Summary) : s ∈ survivors p ↔
    s ∈ models p.bound ∧ ∀ xy ∈ p.observations, s.apply xy.1 = xy.2 :=
  mem_retainAll

/-- Each consequence can be reused for any surviving model. -/
theorem deduction (p : Packet) {x : Nat} {a b : Summary}
    (ha : a ∈ survivors p) (hb : b ∈ survivors p)
    (h : unanimous (survivors p) Summary.apply x = true) :
    a.apply x = b.apply x :=
  (unanimous_iff _ _ _).mp h a ha b hb

end Lab
