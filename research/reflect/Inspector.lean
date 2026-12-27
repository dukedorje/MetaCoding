import Diagnostic

namespace Lab.Inspector
open Reflect Transform Lean Diagnostic

-- Run a different visitor on the ORIGINAL template. The returned quote
-- must still contain the original driver. This is a delegate, not a patch
-- to the code whose claims are being checked.
structure Visitors where
  original : Diagnostic.Code
  walk : Diagnostic.Code
  memo : Diagnostic.Code

def visitors : Except String Visitors := do
  let source := include_str "self.hom"
  let [_,rest] := source.splitOn "def select best rest =" | throw "lost selector boundary"
  let body := "def select best rest =" ++ rest
  let fast := include_str "inspect-walk.hom"
  let memo := include_str "inspect-memo.hom"
  let extra := (body.replace "[interpreter, measurements]" "[interpreter, measurements, key, ref, saved]").replace
    "let count = sites current interpreter" "let count = cachedSites current interpreter key ref saved"
  return ⟨← Surface.readString source, ← Surface.readString (fast ++ body),
    ← Surface.readString (fast ++ memo ++ extra)⟩

-- A cache entry saves one structural fact, never a choice, price or receipt.
structure Entry where
  engine : Data
  reference : Data
  count : Nat

def save (t : Trial) (n : Nat) : Entry := ⟨reify t.engine,reify interp,n⟩

def entryValid (e : Entry) : Prop :=
  ∀ t, e.engine = reify t → e.reference = reify interp → e.count = sites t

theorem valid_saved (t : Trial) (n : Nat) (h : n = sites t.engine) :
    entryValid (save t n) := by
  intro term same _
  have eq := congrArg unreify same
  simp only [save, unreify_reify, Option.some.injEq] at eq
  exact eq ▸ h

def validatedEntry (t : Trial) (n : Nat) :
    Except String {e : Entry // entryValid e} := do
  if h : n = sites t.engine then return ⟨save t n,valid_saved t n h⟩
  else throw "cannot cache an unverified count"

structure Work where
  base : Trial
  others : List Trial

def prepare (v : Visitors) (w : Work) (variant : String) (cache : Option Entry) :
    Except String Diagnostic.Code := do
  let d ← match variant with
    | "original" => pure v.original
    | "walk" => pure v.walk
    | "memo" => pure v.memo
    | _ => throw "unknown visitor"
  let extra ← if variant == "memo" then do
    let some c := cache | throw "missing cache"
    pure [c.engine,c.reference,.nat c.count]
  else pure []
  let offers := Data.arr (.nat w.base.price :: (← w.others.mapM offer))
  let req := Data.arr (reify interp :: offers :: extra)
  let template := reify (.app v.original w.base.engine)
  return .app (.app (.app d w.base.engine) (.lit template)) (.lit req)

-- The interpreter wraps the result as outcome/value/data. Reject wrong
-- shapes, faults and incomplete runs, even if the partial value looks right.
@[noinline] def evaluate (program : Diagnostic.Code) (depth : Nat) : Except String (Data × Nat) := do
  let budget := if depth == 0 then 5000000 else 30000000
  let (state,spent) := metered budget (load (Reflect.compile (level depth program)))
  match state with
  | .halted (.value (.data d)) =>
    if depth == 0 then return (d,spent)
    let .arr [.nat 0,.arr [.nat 1,reply]] := d | throw "wrong interpreted outcome"
    return (reply,spent)
  | .running .. => throw s!"exhausted at depth {depth}, spent {spent} of {budget}"
  | _ => throw "unexpected machine outcome"

def checkedReply (v : Visitors) (w : Work) (reply : Data) : Except String (String × Nat) := do
  let (_,winner,n) ← validate v.original w.base w.others reply
  return (winner.name,n)

private def inspect (v : Visitors) (w : Work) (depth : Nat)
    (entry : Option Entry := none) : Except String (Json × Entry) := do
  let (a,ca) ← evaluate (← prepare v w "original" none) depth
  let (name,n) ← checkedReply v w a
  let (b,cb) ← evaluate (← prepare v w "walk" none) depth
  let (_,m) ← checkedReply v w b
  let saved := (← validatedEntry w.base m).val
  let (c,cc) ← evaluate (← prepare v w "memo" (some (entry.getD saved))) depth
  let _ ← checkedReply v w c
  unless Data.same a b && Data.same a c do throw "different complete diagnostic"
  return (Json.mkObj [("base",toJson w.base.name),("depth",toJson depth),
    ("original",toJson ca), ("walk",toJson cb), ("memo",toJson cc),
    ("winner",toJson name), ("sites",toJson n)],saved)

def report (depth : Nat) : Except String Json := do
  if depth > 1 then throw "depth must be zero or one"
  let v ← visitors
  let (_, [a,b,c]) ← plans | throw "changed experiments"
  let (first,entry) ← inspect v ⟨a,[b,c]⟩ depth
  let (second,_) ← inspect v ⟨b,[a,c]⟩ depth
  let (third,_) ← inspect v ⟨c,[a,b]⟩ depth
  if depth == 1 then return toJson [first,second,third]
  let (miss,_) ← inspect v ⟨b,[a,c]⟩ 0 (some entry)
  let (changed,_) ← inspect v ⟨a,[{b with price := 0},c]⟩ 0 (some entry)
  let (tie,_) ← inspect v ⟨a,[{b with price := a.price}]⟩ 0 (some entry)
  let (badKey,_) ← inspect v ⟨a,[b,c]⟩ 0 (some {entry with reference := .nat 0,count := 9})
  let work := Work.mk a [b,c]
  let (poison,_) ← evaluate (← prepare v work "memo" (some {entry with count := 9})) 0
  let .error "incorrect interpreter count" := checkedReply v work poison
    | throw "poisoned count not rejected"
  -- Structural probes use synthetic prices. Never execute a synthetic
  -- incumbent as a balance engine.
  let .app _ someInfer := a.engine | throw "unknown incumbent"
  let mut probes := #[]
  for (label,term) in [("literal",Reflect.Term.lit (reify interp)),
      ("double",.app interp interp), ("nested",.lam (.lam interp)),
      ("case",.dcase (.var 0) (.succ interp) (.lit (reify interp)) interp (.cons interp (.var 0))),
      ("calculator", ← Surface.readString (include_str "routine-source.hom"))] do
    let base := Trial.mk label (.app (.lam (.lam term)) someInfer) 1
    let (r,_) ← inspect v ⟨base,[]⟩ 0
    probes := probes.push r
  return Json.mkObj [("training", toJson [first,second,third]), ("changedEngine",miss),
    ("changedReference",badKey), ("changedOffer",changed), ("tie",tie),
    ("poison","rejected"),("structural",Json.arr probes),
    ("setupFuel",toJson (a.price+b.price+c.price))]

-- Stress a representation where the visitor ignores the literal but a
-- whole-tree cache key has to compare every element of that literal.
def payload (size : Nat) : Except String Json := do
  if size > 65536 then throw "payload limit is 65536"
  let v ← visitors
  let .app _ infer ← parseGuest | throw "unknown inference term"
  let d := Data.arr (List.replicate size (.nat 0))
  let t := Trial.mk "payload" (.app (.lam (.lam (.lit d))) infer) 1
  let (r,_) ← inspect v ⟨t,[]⟩ 0
  return r.setObjVal! "size" (toJson size)

-- The setup and relative price of validating a proposal are different
-- from the number of machine steps. Measure them separately on demand.
def benchmark (rounds : Nat) : IO Json := do
  unless rounds > 0 && rounds ≤ 50 do throw (IO.userError "use 1..50 rounds")
  let v ← IO.ofExcept visitors
  let (_, ts) ← IO.ofExcept plans
  let mut rows := #[]
  for i in [:rounds+1] do
    let mut saved : Option Entry := none
    let a :: rest := ts | throw (IO.userError "empty trials")
    let w := Work.mk a rest
    for name in ["original","walk","memo"] do
      let t0 ← IO.monoNanosNow
      let program ← IO.ofExcept (prepare v w name saved)
      let t1 ← IO.monoNanosNow
      let (result,cost) ← IO.ofExcept (evaluate program 0)
      let t2 ← IO.monoNanosNow
      let (_,n) ← IO.ofExcept (checkedReply v w result)
      let t3 ← IO.monoNanosNow
      if name == "walk" then saved := some (← IO.ofExcept (validatedEntry a n)).val
      let t4 ← IO.monoNanosNow
      if i > 0 then
        rows := rows.push (Json.mkObj [("name",toJson name),("fuel",toJson cost),
          ("assemblyNs",toJson (t1-t0)), ("compileRunNs",toJson (t2-t1)),
          ("validationNs",toJson (t3-t2)), ("cacheWriteNs",toJson (t4-t3))])
  return Json.arr rows

-- Use only the measured cold winner on the original diagnostic. Keep
-- the returned driver unchanged and pass it through the existing gate.
def successor (_ : Unit := ()) : Except String Json := do
  let v ← visitors
  let (_,base :: others) ← plans | throw "no candidate engines"
  let (reply,_) ← evaluate (← prepare v ⟨base,others⟩ "walk" none) 0
  let (term,winner,_) ← validate v.original base others reply
  let total ← training.foldlM (fun sum ops => do
    let src := reify (program ops)
    let (r,cost) ← call term (.arr [src]) 5000000
    unless (checkReceipt src r).isSome do throw "successor replay failed"
    return sum + cost) 0
  unless total == winner.price do throw "replay cost mismatch"
  return codeJson (reify term)

end Lab.Inspector
