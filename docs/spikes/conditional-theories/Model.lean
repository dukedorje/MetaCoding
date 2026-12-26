abbrev Event := Nat × Nat
inductive View | rank | payload | accepted
  deriving DecidableEq, Repr

def wins (replace : Bool) (old new : Event) : Bool :=
  decide (old.1 < new.1) || (replace && decide (old.1 = new.1))

def update (replace : Bool) (old new : Event) : Event :=
  if wins replace old new then new else old

def see (v : View) (replace : Bool) (old new : Event) : Nat :=
  match v with
  | .rank => (update replace old new).1
  | .payload => (update replace old new).2
  | .accepted => (wins replace old new).toNat

def traceOf (v : View) (replace : Bool) (s : Event) : List Event → List Nat
  | [] => []
  | e :: es => see v replace s e :: traceOf v replace (update replace s e) es

def safe (g : Event → Event → Prop) (s : Event) : List Event → Prop
  | [] => True
  | e :: es => g s e ∧ safe g (update false s e) es

theorem liftGuard (v : View) (g rel : Event → Event → Prop)
    (base : ∀ s, rel s s)
    (now : ∀ s t e, rel s t → (see v false s e = see v true t e ↔ g s e))
    (step : ∀ s t e, rel s t → g s e → rel (update false s e) (update true t e))
    (s : Event) (xs : List Event) :
    traceOf v false s xs = traceOf v true s xs ↔ safe g s xs := by
  suffices ∀ a b, rel a b → (traceOf v false a xs = traceOf v true b xs ↔ safe g a xs)
    from this s s (base s)
  induction xs with
  | nil => simp [traceOf, safe]
  | cons e es ih =>
    intro a b h
    simp only [traceOf, safe, List.cons.injEq, now a b e h]
    exact and_congr_right fun ok => ih _ _ (step a b e h ok)
