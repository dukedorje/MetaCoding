import Transform.Normal

open Transform

namespace Lab
namespace Discovery

/-- The only inputs in scope are the question and the two answers. -/
inductive Expr where
  | bound | first | last
  | add (l r : Expr)
  | sub (l r : Expr)
  deriving DecidableEq, Repr

def Expr.eval (b lo hi : Nat) : Expr → Nat
  | .bound => b
  | .first => lo
  | .last => hi
  | .add l r => l.eval b lo hi + r.eval b lo hi
  | .sub l r => l.eval b lo hi - r.eval b lo hi

def Expr.size : Expr → Nat
  | .bound | .first | .last => 0
  | .add l r | .sub l r => l.size + r.size + 1

def Expr.showTerm : Expr → String
  | .bound => "B"
  | .first => "f(0)"
  | .last => "f(B)"
  | .add l r => s!"({l.showTerm} + {r.showTerm})"
  | .sub l r => s!"({l.showTerm} - {r.showTerm})"

def binary (ls rs : List Expr) : List Expr :=
  ls.flatMap fun l => rs.flatMap fun r => [.add l r, .sub l r]

def leaves := [Expr.bound, .first, .last]
def one := binary leaves leaves

/-- All ordered trees through two binary operators, in order of size.
    Equal sizes break ties by traversal order. -/
def grammar : List Expr :=
  leaves ++ one ++ binary one leaves ++ binary leaves one

def grid : List (Nat × Summary) :=
  (List.range 5).flatMap fun b =>
    (List.range (b+1)).flatMap fun d =>
      (List.range 5).map fun c => (b, ⟨d, c⟩)

def fits (field : Summary → Nat) (e : Expr) : Bool :=
  grid.all fun (b, s) => e.eval b (s.apply 0) (s.apply b) == field s

def selected : Option (Expr × Expr) := do
  let debit ← grammar.find? (fits Summary.debit)
  let credit ← grammar.find? (fits Summary.credit)
  return (debit, credit)

/-- The result observed by running the search is rechecked by reduction.
    No fixed candidate is used as a fallback. -/
theorem selected_eq :
    selected = some (.sub (.add .bound .first) .last, .first) := by
  rfl

/-- No shorter debit expression in the grammar fits every trial.
    The selected credit expression is a leaf, already size zero. -/
theorem minimum_size :
    ((leaves ++ one).any (fits Summary.debit)) = false ∧
    selected.map (fun (d, c) => (d.size, c.size)) = some (2, 0) := by
  constructor
  · rfl
  · rw [selected_eq]; rfl

/-- B − f(B) works on every zero-credit program. A positive credit
    makes this tempting one-operator shortcut fail on the actual grid. -/
theorem shortcut_zero (b d : Nat) (h : d ≤ b) :
    Expr.eval b 0 (Summary.apply ⟨d, 0⟩ b) (.sub .bound .last) = d := by
  simp [Expr.eval, Summary.apply]
  omega

theorem shortcut_refuted :
    fits Summary.debit (.sub .bound .last) = false ∧
    Expr.eval 1 1 (Summary.apply ⟨1, 1⟩ 1) (.sub .bound .last) ≠ 1 := by
  decide

end Discovery

/-- Evaluate the selected pair, keeping search failure explicit. -/
def discovered (b lo hi : Nat) : Option Summary :=
  Discovery.selected.map fun (d,c) => ⟨d.eval b lo hi, c.eval b lo hi⟩

theorem discovered_summary (s : Summary) (b : Nat) (h : s.debit ≤ b) :
    discovered b (s.apply 0) (s.apply b) = some s := by
  unfold discovered
  rw [Discovery.selected_eq]
  obtain ⟨d, c⟩ := s
  simp [Discovery.Expr.eval, Summary.apply] at *
  omega

theorem discovered_correct (ops : List Op) (b : Nat)
    (h : (summarize ops).debit ≤ b) :
    discovered b (execute ops 0) (execute ops b) = some (summarize ops) := by
  rw [← summarize_correct, ← summarize_correct]
  exact discovered_summary _ _ h

def discoveryReport : String :=
  let label := s!"{Discovery.grammar.length} expressions, {Discovery.grid.length} trials"
  match Discovery.selected with
  | none => label ++ ", no pair found"
  | some (d,c) => label ++ s!", debit = {d.showTerm}, credit = {c.showTerm}"

end Lab
