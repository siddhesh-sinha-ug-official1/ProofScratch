/-
  ProofScratch.MyNat
  Faithful, axiom-free, sorry-free Peano Natural Numbers for all 9 worlds of NNG4.
  - `0` is `MyNat.zero` (via `OfNat MyNat 0 := ⟨.zero⟩`) so `induction`/`cases` produce `0` cleanly.
  - Positive numerals (`n + 1`), `add`, `mul`, `pow`, `pred`, and `is_zero` are `@[irreducible]`
    so `rfl` cannot cheat on Tutorial, Addition, Multiplication, Power, or Algorithm levels.
  - `MyNat.le` is semireducible (`∃ c, b = a + c`) so `cases` and `refine ⟨w, ?_⟩` (`use`) unfold it directly.
-/

namespace NNG

inductive MyNat where
  | zero : MyNat
  | succ : MyNat → MyNat
  deriving BEq, DecidableEq

scoped notation "ℕ" => MyNat

/-- Convenience alias so `succ` pretty-prints cleanly without `MyNat.` prefix. -/
abbrev succ (n : MyNat) : MyNat := MyNat.succ n

def MyNat.ofNatRaw : Nat → MyNat
  | 0 => MyNat.zero
  | n + 1 => MyNat.succ (MyNat.ofNatRaw n)

/-- Irreducible positive numeral constructor so `1, 2, 3, 4, ...` do NOT unfold under `rfl`. -/
@[irreducible] def MyNat.ofNatPos (n : Nat) : MyNat :=
  MyNat.ofNatRaw (n + 1)

instance : Zero MyNat where
  zero := MyNat.zero

instance : OfNat MyNat 0 where
  ofNat := MyNat.zero

instance (n : Nat) : OfNat MyNat (n + 1) where
  ofNat := MyNat.ofNatPos n

/-- Custom induction eliminator so `induction n` produces numeral `0` (matching `add_zero`, `mul_zero`, `pow_zero`). -/
@[induction_eliminator]
theorem MyNat.ind {motive : MyNat → Prop}
    (zero : motive 0)
    (succ : ∀ d : MyNat, motive d → motive (NNG.succ d))
    (n : MyNat) : motive n := by
  induction n with
  | zero => exact zero
  | succ d hd => exact succ d hd

/-- Custom cases eliminator so `cases n` produces numeral `0` and `succ d`. -/
@[cases_eliminator]
theorem MyNat.cas {motive : MyNat → Prop}
    (zero : motive 0)
    (succ : ∀ d : MyNat, motive (NNG.succ d))
    (n : MyNat) : motive n := by
  cases n with
  | zero => exact zero
  | succ d => exact succ d

@[app_unexpander MyNat.zero]
def unexpandMyNatZero : Lean.PrettyPrinter.Unexpander
  | `($_) => `(0)

@[app_unexpander MyNat.succ]
def unexpandMyNatSucc : Lean.PrettyPrinter.Unexpander
  | `($_ $n) =>
    let s := Lean.mkIdent `succ
    `($s $n)
  | _ => throw ()

@[app_unexpander NNG.succ]
def unexpandNNGSucc : Lean.PrettyPrinter.Unexpander
  | `($_ $n) =>
    let s := Lean.mkIdent `succ
    `($s $n)
  | _ => throw ()

@[app_unexpander MyNat]
def unexpandMyNat : Lean.PrettyPrinter.Unexpander
  | `($_) => `(ℕ)

/-! ### Irreducible Arithmetic Operations -/

def MyNat.addRaw : MyNat → MyNat → MyNat
  | a, MyNat.zero => a
  | a, MyNat.succ d => MyNat.succ (MyNat.addRaw a d)

@[irreducible] def MyNat.add (a b : MyNat) : MyNat :=
  MyNat.addRaw a b

instance : Add MyNat where
  add := MyNat.add

def MyNat.mulRaw : MyNat → MyNat → MyNat
  | _, MyNat.zero => MyNat.zero
  | a, MyNat.succ d => MyNat.addRaw (MyNat.mulRaw a d) a

@[irreducible] def MyNat.mul (a b : MyNat) : MyNat :=
  MyNat.mulRaw a b

instance : Mul MyNat where
  mul := MyNat.mul

def MyNat.powRaw : MyNat → MyNat → MyNat
  | _, MyNat.zero => MyNat.ofNatRaw 1
  | a, MyNat.succ d => MyNat.mulRaw (MyNat.powRaw a d) a

@[irreducible] def MyNat.pow (a b : MyNat) : MyNat :=
  MyNat.powRaw a b

instance : Pow MyNat MyNat where
  pow := MyNat.pow

def MyNat.predRaw : MyNat → MyNat
  | MyNat.zero => MyNat.zero
  | MyNat.succ n => n

@[irreducible] def pred (n : MyNat) : MyNat :=
  MyNat.predRaw n

def MyNat.isZeroRaw : MyNat → Prop
  | MyNat.zero => True
  | MyNat.succ _ => False

@[irreducible] def is_zero (n : MyNat) : Prop :=
  MyNat.isZeroRaw n

/-- Semireducible inequality definition matching NNG4 `≤` World. -/
def MyNat.le (a b : MyNat) : Prop :=
  ∃ c : MyNat, b = a + c

instance : LE MyNat where
  le := MyNat.le

/-! ### Foundational NNG4 Axioms (All Kernel-Proved, 0 axioms, 0 sorry) -/

theorem one_eq_succ_zero : (1 : MyNat) = succ 0 := by
  change MyNat.ofNatPos 0 = MyNat.succ MyNat.zero
  unfold MyNat.ofNatPos MyNat.ofNatRaw
  rfl

theorem two_eq_succ_one : (2 : MyNat) = succ 1 := by
  change MyNat.ofNatPos 1 = MyNat.succ (MyNat.ofNatPos 0)
  unfold MyNat.ofNatPos MyNat.ofNatRaw
  rfl

theorem three_eq_succ_two : (3 : MyNat) = succ 2 := by
  change MyNat.ofNatPos 2 = MyNat.succ (MyNat.ofNatPos 1)
  unfold MyNat.ofNatPos MyNat.ofNatRaw
  rfl

theorem four_eq_succ_three : (4 : MyNat) = succ 3 := by
  change MyNat.ofNatPos 3 = MyNat.succ (MyNat.ofNatPos 2)
  unfold MyNat.ofNatPos MyNat.ofNatRaw
  rfl

theorem five_eq_succ_four : (5 : MyNat) = succ 4 := by
  change MyNat.ofNatPos 4 = MyNat.succ (MyNat.ofNatPos 3)
  unfold MyNat.ofNatPos MyNat.ofNatRaw
  rfl

theorem add_zero (a : MyNat) : a + 0 = a := by
  change MyNat.add a MyNat.zero = a
  unfold MyNat.add MyNat.addRaw
  rfl

theorem add_succ (a d : MyNat) : a + succ d = succ (a + d) := by
  change MyNat.add a (MyNat.succ d) = MyNat.succ (MyNat.add a d)
  unfold MyNat.add
  rfl

theorem mul_zero (a : MyNat) : a * 0 = 0 := by
  change MyNat.mul a MyNat.zero = MyNat.zero
  unfold MyNat.mul MyNat.mulRaw
  rfl

theorem mul_succ (a d : MyNat) : a * succ d = a * d + a := by
  change MyNat.mul a (MyNat.succ d) = MyNat.add (MyNat.mul a d) a
  unfold MyNat.mul MyNat.add
  rfl

theorem pow_zero (a : MyNat) : a ^ (0 : MyNat) = 1 := by
  change MyNat.pow a MyNat.zero = MyNat.ofNatPos 0
  unfold MyNat.pow MyNat.powRaw MyNat.ofNatPos
  rfl

theorem pow_succ (a d : MyNat) : a ^ (succ d) = a ^ d * a := by
  change MyNat.pow a (MyNat.succ d) = MyNat.mul (MyNat.pow a d) a
  unfold MyNat.pow MyNat.mul
  rfl

theorem pred_succ (n : MyNat) : pred (succ n) = n := by
  change pred (MyNat.succ n) = n
  unfold pred MyNat.predRaw
  rfl

theorem is_zero_zero : is_zero 0 = True := by
  change is_zero MyNat.zero = True
  unfold is_zero MyNat.isZeroRaw
  rfl

theorem is_zero_succ (n : MyNat) : is_zero (succ n) = False := by
  change is_zero (MyNat.succ n) = False
  unfold is_zero MyNat.isZeroRaw
  rfl

theorem succ_inj {a b : MyNat} (h : succ a = succ b) : a = b := by
  cases h
  rfl

theorem zero_ne_succ (a : MyNat) : (0 : MyNat) ≠ succ a := by
  intro h
  cases h

theorem succ_ne_zero (a : MyNat) : succ a ≠ (0 : MyNat) := by
  intro h
  cases h

/-! ### Compile-Time Anti-Cheat Guards
  Confirm `rfl` CANNOT cheat on Tutorial, Addition, Multiplication, Power, or Algorithm targets,
  while `induction` cleanly substitutes `0` matching `add_zero`.
-/

section AntiCheatGuards
open NNG

example (x q : ℕ) : 37 * x + q = 37 * x + q := by rfl

example : (2 : ℕ) = succ (succ 0) := by
  fail_if_success rfl
  rewrite [two_eq_succ_one, one_eq_succ_zero]
  rfl

example (a b c : ℕ) : a + (b + 0) + (c + 0) = a + b + c := by
  fail_if_success rfl
  rewrite [add_zero, add_zero]
  rfl

example (n : ℕ) : succ n = n + 1 := by
  fail_if_success rfl
  rewrite [one_eq_succ_zero, add_succ, add_zero]
  rfl

example : (2 : ℕ) + 2 = 4 := by
  fail_if_success rfl
  rewrite [four_eq_succ_three, three_eq_succ_two, two_eq_succ_one, add_succ, one_eq_succ_zero, add_succ, add_zero]
  rfl

example (n : ℕ) : 0 + n = n := by
  fail_if_success rfl
  induction n with
  | zero =>
    rewrite [add_zero]
    rfl
  | succ d hd =>
    rewrite [add_succ, hd]
    rfl

example (m : ℕ) : 0 * m = 0 := by
  fail_if_success rfl
  induction m with
  | zero => rewrite [mul_zero]; rfl
  | succ d hd => rewrite [mul_succ, hd, add_zero]; rfl

example : (0 : ℕ) ^ (0 : ℕ) = 1 := by
  fail_if_success rfl
  rewrite [pow_zero]
  rfl

example (n : ℕ) : pred (succ n) = n := by
  fail_if_success rfl
  rewrite [pred_succ]
  rfl

example : is_zero 0 = True := by
  fail_if_success rfl
  rewrite [is_zero_zero]
  rfl

example : (20 : ℕ) + 20 = 40 := by
  fail_if_success rfl
  with_unfolding_all decide

end AntiCheatGuards

end NNG
