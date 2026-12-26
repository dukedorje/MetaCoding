/- A finite program of deposits and withdrawals. Withdrawals saturate at zero.
   Only the final natural number is observable in this model. -/
namespace Lab

inductive Op where
  | add (n : Nat)
  | sub (n : Nat)
  deriving Repr, DecidableEq, BEq

def step (x : Nat) : Op → Nat
  | .add n => x + n
  | .sub n => x - n

def execute (ops : List Op) (x : Nat) : Nat :=
  ops.foldl step x

structure Summary where
  debit : Nat
  credit : Nat
  deriving Repr, DecidableEq, BEq

def Summary.apply (s : Summary) (x : Nat) := (x - s.debit) + s.credit

def Summary.program (s : Summary) : List Op :=
  (if s.debit == 0 then [] else [.sub s.debit]) ++
  (if s.credit == 0 then [] else [.add s.credit])

end Lab
