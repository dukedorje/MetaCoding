-- A second interpretation suggested after the algebra experiment.
-- A state need not be an event. Search equations between short command words.
namespace Actions
abbrev Step := Nat → Nat → Nat
abbrev Word := List Nat

def words : Nat → List Word
  | 0 => [[]]
  | n+1 => [] :: ([0, 1].flatMap fun i => (words n).map (i :: ·))

-- All 3^(3*2) transitions from three states and two commands.
def systems : List Step := (List.range 729).map fun index s e => index / 3 ^ (2*s + e) % 3
def starts := [0, 1, 2]
def commands := [0, 1]

def reverses (f : Step) (xs : List Word) :=
  starts.all fun s => xs.all fun w =>
    w.foldl f s == w.foldr (fun e a => f a e) s

def identityHolds (f : Step) (l r : Word) :=
  starts.all fun s => commands.all fun x => commands.all fun y =>
    let step := fun a i => f a (if i == 0 then x else y)
    l.foldl step s == r.foldl step s

def render (w : Word) :=
  w.foldl (fun acc i => "(step " ++ acc ++ (if i == 0 then " x)" else " y)")) "s"

def emit : IO String := do
  let sample := words 4
  let rows := systems.map fun f => (f, reverses f sample)
  let ws := words 3
  let equations := ws.zipIdx.flatMap fun (l,i) => (ws.drop (i+1)).map (l, ·)
  let fits := equations.filter fun (l,r) =>
    rows.all fun (f, goal) => identityHolds f l r == goal
  let weight := fun p : Word × Word => p.1.length + p.2.length
  let some (l,r) := (fits.mergeSort fun a b => weight a <= weight b).head?
    | throw <| IO.userError "no exact equation"
  let condition := render l ++ " = " ++ render r
  IO.println s!"{rows.length} transition tables, {(rows.filter Prod.snd).length} reverse, {fits.length}/{equations.length} matching equations"
  IO.println s!"shortest fit: {condition}"
  return "
theorem actions {S E : Type} (step : S → E → S) :
    (∀ (s : S) (xs : List E), xs.foldl step s = xs.foldr (fun x a => step a x) s) ↔
    (∀ (s : S) (x y : E), " ++ condition ++ ") := by
  constructor
  · intro h s x y
    have two := h s [x,y]
    simp only [List.foldl_cons, List.foldl_nil, List.foldr_cons, List.foldr_nil] at two
    grind
  · intro law s xs
    have move (x : E) (ys : List E) (a : S) :
        ys.foldl step (step a x) = step (ys.foldl step a) x := by
      induction ys generalizing a with
      | nil => rfl
      | cons y ys ih => simp only [List.foldl_cons]; grind
    induction xs with
    | nil => rfl
    | cons x xs ih => simp only [List.foldl_cons, List.foldr_cons, move, ih]
#print axioms actions
"
end Actions
