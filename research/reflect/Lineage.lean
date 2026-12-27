import Runner
import Transform.History

open Transform

/- Reversible specialization. A run has one source and one fixed consumer.
   References name earlier nodes. Hypothetical outputs never enter the
   observation log, even when a caller knows how to spell them as numbers. -/
namespace Lab.Lineage
open Lean

inductive Node where
  | read (x : Nat)
  | num (n : Nat)
  | add (a b : Nat)
  | sub (a b : Nat)
  | first (a : Nat) (ops : List Op)
  deriving Repr

def nodeValue (f : Nat → Nat) (acc : List Nat) (n : Node) := match n with
    | .read x => f x
    | .num k => k
    | .add a b => acc[a]! + acc[b]!
    | .sub a b => acc[a]! - acc[b]!
    | .first a ops => (History.first ops acc[a]!).getD 0

def extend (f : Nat → Nat) (acc : List Nat) (n : Node) := acc ++ [nodeValue f acc n]

def compute (f : Nat → Nat) (nodes : List Node) : List Nat :=
  nodes.foldl (extend f) []

-- The CLI accepts probe locations only. A well-typed row always
-- carries an equality to execution, independent of its stated cost.
structure Probe (ops : List Op) where
  x : Nat
  y : Nat
  cost : Nat
  valid : execute ops x = y

def measure (ops : List Op) (x : Nat) : Except String (Probe ops) := do
  let (y,cost) ← observe ops x
  if h : execute ops x = y then return ⟨x,y,cost,h⟩
  else throw "source disagrees with its machine execution"

def active (ops : List Op) (bound : Nat) (log : List (Probe ops)) : List Summary :=
  Inquiry.retainAll (models bound) Summary.apply (log.map fun r => (r.x,r.y))

theorem survives (ops : List Op) (bound : Nat) (log : List (Probe ops))
    (inScope : summarize ops ∈ models bound) :
    summarize ops ∈ active ops bound log := by
  apply Inquiry.mem_retainAll.mpr
  refine ⟨inScope, ?_⟩
  intro xy h
  obtain ⟨p, _, rfl⟩ := List.mem_map.mp h
  exact (summarize_correct ops p.x).trans p.valid

-- Keep *functions of a model*, never their unconditional conclusions.
-- The cache is indexed by both program and model. Its invariant is erased.
structure Row (nodes : List Node) (m : Summary) where
  values : List Nat
  valid : values = compute m.apply nodes

abbrev Cache (nodes : List Node) := List (Σ m : Summary, Row nodes m)

def fetch (nodes : List Node) (m : Summary) : Cache nodes → Option (Row nodes m)
  | [] => none
  | ⟨a, r⟩ :: rows => if h : a = m then some (h ▸ r) else fetch nodes m rows

def evaluate (nodes : List Node) (bank : Cache nodes) (m : Summary) : Row nodes m :=
  match fetch nodes m bank with
  | some r => r
  | none => ⟨compute m.apply nodes, rfl⟩

def table (nodes : List Node) (bank : Cache nodes) (ms : List Summary) :=
  ms.map fun m => (evaluate nodes bank m).values

theorem replay_eq (nodes : List Node) (bank : Cache nodes) (ms : List Summary) :
    table nodes bank ms = ms.map (fun m => compute m.apply nodes) := by
  apply List.map_congr_left
  intro m _
  exact (evaluate nodes bank m).valid

-- A consumer may be folded to a constant only under explicit premises.
-- Equality of its value across rows does not require equal parent columns.
def agree (rows : List (List Nat)) (i : Nat) : Option Nat := do
  let v ← (← rows.head?)[i]?
  if rows.all (fun r => r[i]? == some v) then some v else none

theorem fold_sound (ops : List Op) (bound : Nat) (log : List (Probe ops))
    (nodes : List Node) (bank : Cache nodes) (i v : Nat)
    (inScope : summarize ops ∈ models bound)
    (accepted : agree (table nodes bank (active ops bound log)) i = some v) :
    (compute (execute ops) nodes)[i]? = some v := by
  have member : compute (execute ops) nodes ∈ table nodes bank (active ops bound log) := by
    rw [replay_eq]
    exact List.mem_map.mpr ⟨summarize ops, survives ops bound log inScope,
      by rw [show (summarize ops).apply = execute ops from funext (summarize_correct ops)]⟩
  unfold agree at accepted
  generalize table nodes bank (active ops bound log) = rs at *
  cases rs with
  | nil => contradiction
  | cons first rest =>
    simp only [List.head?_cons, Option.bind_eq_bind, Option.bind_some] at accepted
    cases hi : first[i]? with
    | none => simp [hi] at accepted
    | some a =>
      simp only [hi, Option.bind_some] at accepted
      split at accepted
      · rename_i h
        cases accepted
        exact beq_iff_eq.mp ((List.all_eq_true.mp h) _ member)
      · contradiction

-- Same source, same bound, two possible pieces of initial evidence.
-- Counts alone lose the association between a future answer and a gap.
private def exampleSource : List Op := [.sub 1,.add 1]
private def population (x : Nat) :=
  Inquiry.retain (models 2) Summary.apply x (execute exampleSource x)
private def refineAtOne (ms : List Summary) :=
  Inquiry.retain ms Summary.apply 1 (execute exampleSource 1)
private def ones (ms : List Summary) := ms.map fun m => m.apply 1
private def gaps (ms : List Summary) := ms.map fun m => m.apply 1 - m.apply 0

theorem lost_pairing :
    ones (population 2) = (ones (population 0)).reverse ∧
    gaps (population 2) = gaps (population 0) ∧
    gaps (refineAtOne (population 2)) = [1,0] ∧
    gaps (refineAtOne (population 0)) = [0,0] := by decide

-- A proved rule for the continuation in the case C workload.
theorem padding (n : Nat) :
    History.first ([.sub 4,.add 4] ++ List.replicate n (.add 0) ++ [.sub 5]) 4 =
      some (3+n) := by
  have aux (k i : Nat) :
      History.replay (List.replicate k (.add 0) ++ [.sub 5]) 4 i = some (i+k+1) := by
    induction k generalizing i with
    | zero => simp [History.replay, delta]
    | succ k ih =>
      simp [List.replicate_succ, History.replay, delta, ih]
      omega
  change History.replay (List.replicate n (.add 0) ++ [.sub 5]) 4 2 = _
  rw [aux]; congr 1; omega

private def decodeNode (i : Nat) (j : Json) : Except String Node := do
  let ref (a : Json) : Except String Nat := do
    let k ← a.getNat?
    if k ≥ i then throw "references must point to earlier nodes"
    return k
  match (← j.getArr?).toList with
  | [.str "read", x] => return .read (← x.getNat?)
  | [.str "num", x] => return .num (← x.getNat?)
  | [.str "add", a,b] => return .add (← ref a) (← ref b)
  | [.str "sub", a,b] => return .sub (← ref a) (← ref b)
  | [.str "first", a, ops] =>
    let xs : List Int ← fromJson? ops
    if xs.length > 128 then throw "maximum 128 ledger operations"
    return .first (← ref a) (xs.map fun n => if n < 0 then .sub (-n).toNat else .add n.toNat)
  | _ => throw "expected read, num, add, sub or first"

private def populate (nodes : List Node) (bank : Cache nodes)
    (ms : List Summary) : Cache nodes :=
  ms.foldl (fun rows m =>
    match fetch nodes m rows with
    | some _ => rows
    | none => ⟨m, ⟨compute m.apply nodes,rfl⟩⟩ :: rows) bank

private def permission (old current : Option Nat) : String :=
  match old,current with
  | none,none => "inactive"
  | none,some _ => "granted"
  | some _,none => "revoked"
  | some a,some b => if a == b then "unchanged" else "replaced"

private def transition (old : Option Nat) (values : List Nat) : String :=
  match old, values with
  | _, [] => "inconsistent"
  | none, [_] => "settled"
  | none, _ => "open"
  | some y, [z] => if y == z then "retained" else "refuted"
  | some y, ys => if ys.contains y then "reopened" else "refuted"

-- Leave indices in place. Rebuild from original nodes on every epoch,
-- so an earlier constant can never become an input to a later inference.
private def replacement (n : Node) (v : Option Nat) := v.map Node.num |>.getD n

def specialize (nodes : List Node) (folds : List (Option Nat)) :=
  nodes.zipWith replacement folds

private theorem prefix_kept (f : Nat → Nat) (nodes : List Node) (acc : List Nat) :
    ∃ more, nodes.foldl (extend f) acc = acc ++ more := by
  induction nodes generalizing acc with
  | nil => exact ⟨[], by simp⟩
  | cons n ns ih =>
    obtain ⟨more,h⟩ := ih (extend f acc n)
    rw [List.foldl_cons,h,extend,List.append_assoc]
    exact ⟨_,rfl⟩

private theorem replace_all (f : Nat → Nat) (nodes : List Node) (vs : List (Option Nat))
    (acc : List Nat) (size : vs.length = nodes.length)
    (h : ∀ i v, vs[i]? = some (some v) →
      (nodes.foldl (extend f) acc)[acc.length+i]? = some v) :
    (specialize nodes vs).foldl (extend f) acc = nodes.foldl (extend f) acc := by
  induction nodes generalizing vs acc with
  | nil => simp [specialize]
  | cons n ns ih =>
    cases vs with
    | nil => simp at size
    | cons v vs =>
      simp only [List.foldl_cons] at h
      have same : extend f acc (replacement n v) =
          extend f acc n := by
        cases v with
        | none => rfl
        | some x =>
          obtain ⟨more,hm⟩ := prefix_kept f ns (extend f acc n)
          have hv := h 0 x rfl
          rw [hm,extend,List.append_assoc,Nat.add_zero,List.getElem?_append_right
            (Nat.le_refl _), Nat.sub_self] at hv
          simp at hv
          rw [← hv]; rfl
      simp only [specialize,List.zipWith_cons_cons,List.foldl_cons,same]
      apply ih vs _ (by simpa using size)
      intro i x hx
      have hi := h (i+1) x (by simpa using hx)
      rw [show (extend f acc n).length + i = acc.length + (i+1) by simp [extend]; omega]
      exact hi

/-- All simultaneous substitutions preserve the entire sequence of results,
    even when several folded nodes depend on one another. -/
theorem specialize_sound (ops : List Op) (bound : Nat) (log : List (Probe ops))
    (nodes : List Node) (bank : Cache nodes) (inScope : summarize ops ∈ models bound) :
    let rows := table nodes bank (active ops bound log)
    compute (execute ops) (specialize nodes ((List.range nodes.length).map (agree rows))) =
      compute (execute ops) nodes := by
  intro rows
  apply replace_all _ _ _ _ (by simp)
  intro i v hi
  by_cases lt : i < nodes.length
  · simp [lt] at hi
    simpa [compute] using fold_sound ops bound log nodes bank i v inScope hi
  · simp [List.getElem?_eq_none (by simpa using Nat.le_of_not_lt lt :
        ((List.range nodes.length).map (agree rows)).length ≤ i)] at hi

/-- An epoch replaces the active evidence, it does not append stale
    constraints. Raw measurements can be reused only within the same run,
    whose source is fixed. New measurements are acquired on first demand. -/
def report (ops : List Op) (j : Json) : Except String Json := do
  let fields ← j.getObj?
  unless fields.size == 2 && fields.contains "nodes" && fields.contains "epochs" do
    throw "only nodes and epochs are allowed, measurement outputs cannot be supplied"
  let code ← (← j.getObjVal? "nodes").getArr?
  let epochs : List (Nat × List Nat) ← j.getObjValAs? _ "epochs"
  if code.isEmpty || code.size > 32 || epochs.isEmpty || epochs.length > 256 then
    throw "use 1..32 nodes and 1..256 epochs"
  let nodes ← code.toList.zipIdx.mapM fun (item,i) => decodeNode i item
  let expected := compute (execute ops) nodes
  let mut bank : Cache nodes := []
  let mut raw : List (Probe ops) := []
  let mut results := #[]
  let mut previous : List (Option Nat) := []
  let mut approved : List (Option Nat) := []
  let mut fullRows := 0
  let mut fullProbes := 0
  let mut fullFuel := 0
  for (b,xs) in epochs do
    if b > 32 || xs.length > 32 || xs.eraseDups != xs then
      throw "use bound ≤ 32 and up to 32 distinct inputs per epoch"
    let mut log := []
    for x in xs do
      let p ← match raw.find? (·.x == x) with
        | some r => pure r
        | none => measure ops x
      unless raw.any (·.x == x) do raw := p :: raw
      log := p :: log
      fullFuel := fullFuel + p.cost
    fullProbes := fullProbes + log.length
    let ms := active ops b log
    let size := bank.length
    bank := populate nodes bank ms
    let rows := table nodes bank ms
    fullRows := fullRows + ms.length
    let fits := ms.contains (summarize ops)
    let indices := List.range nodes.length
    let folds := indices.map (agree rows)
    let possible := indices.map fun i => (rows.map (fun r => r[i]!)).eraseDups.mergeSort
    let status := possible.zipIdx.map fun (vs,i) => transition (previous[i]?.join) vs
    -- A qualified rewrite replaces a single node with a literal. Refuse
    -- the entire family on a failed premise, even for accidental agreement.
    let authorized := if fits then folds else List.replicate nodes.length none
    let permissions := authorized.zipIdx.map fun (v,i) => permission (approved[i]?.join) v
    approved := authorized
    let rewritten := specialize nodes authorized
    unless compute (execute ops) rewritten == expected do throw "invalid specialized graph"
    let output := code.zipWith (fun item value => match value with
      | none => item
      | some v => Json.arr #["num",toJson v]) authorized.toArray
    results := results.push (Json.mkObj [
      ("bound",toJson b), ("inputs",toJson xs), ("inScope",toJson fits),
      ("survivors",toJson ms.length), ("newRows",toJson (bank.length-size)),
      ("possible",toJson possible), ("conditionalChange",toJson status),
      ("authorizationChange",toJson permissions), ("conditional",toJson folds),
      ("authorized",toJson authorized), ("rewritten",Json.arr output)])
    previous := folds
  return Json.mkObj [("source",toJson (spelling ops)), ("nodes",Json.arr code),
    ("measurements",toJson (raw.reverse.map fun r => (r.x,r.y))),
    ("epochs",Json.arr results), ("fullProbes",toJson fullProbes),
    ("fullFuel",toJson fullFuel), ("probeFuel",toJson (raw.map Probe.cost).sum),
    ("cachedRows",toJson bank.length), ("fullRows",toJson fullRows)]

end Lab.Lineage
