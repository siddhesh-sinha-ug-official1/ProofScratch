/-
  ProofScratch.Packs.NNG4
  Game Pack 1: Natural Number Game 4 (9 Worlds, 78 Levels).
  Adapted under Apache-2.0 from leanprover-community/NNG4 (Kevin Buzzard, Jon Eugster,
  Sian Carey, Ivan Farabella, Archie Browne & contributors, Apache-2.0) and the original
  Lean 3 Natural Number Game (ImperialCollegeLondon/natural_number_game, Kevin Buzzard &
  Mohammad Pedramfar, Apache-2.0) into an independent zero-Mathlib Lean 4 module.
  Each level scopes allowed tactics and rules so no level leaks its own proof.
-/
import ProofScratch.MyNat
import ProofScratch.NNGTheorems
import ProofScratch.GameSchema

namespace ProofScratch.Packs.NNG4

open NNG

set_option linter.unusedVariables false

/-! ### Compiled Level Propositions Across All 9 Worlds (78 Levels) -/

-- 1. Tutorial World (8 levels)
def p_tut_1 : Prop := ∀ (x q : ℕ), 37 * x + q = 37 * x + q
def p_tut_2 : Prop := ∀ (x y : ℕ) (h : y = x + 7), 2 * y = 2 * (x + 7)
def p_tut_3 : Prop := (2 : ℕ) = succ (succ 0)
def p_tut_4 : Prop := (2 : ℕ) = succ (succ 0)
def p_tut_5 : Prop := ∀ (a b c : ℕ), a + (b + 0) + (c + 0) = a + b + c
def p_tut_6 : Prop := ∀ (a b c : ℕ), a + (b + 0) + (c + 0) = a + b + c
def p_tut_7 : Prop := ∀ (n : ℕ), succ n = n + 1
def p_tut_8 : Prop := (2 : ℕ) + 2 = 4

-- 2. Addition World (5 levels)
def p_add_1 : Prop := ∀ (n : ℕ), 0 + n = n
def p_add_2 : Prop := ∀ (a b : ℕ), succ a + b = succ (a + b)
def p_add_3 : Prop := ∀ (a b : ℕ), a + b = b + a
def p_add_4 : Prop := ∀ (a b c : ℕ), a + b + c = a + (b + c)
def p_add_5 : Prop := ∀ (a b c : ℕ), a + b + c = a + c + b

-- 3. Multiplication World (9 levels)
def p_mul_1 : Prop := ∀ (m : ℕ), m * 1 = m
def p_mul_2 : Prop := ∀ (m : ℕ), 0 * m = 0
def p_mul_3 : Prop := ∀ (a b : ℕ), succ a * b = a * b + b
def p_mul_4 : Prop := ∀ (a b : ℕ), a * b = b * a
def p_mul_5 : Prop := ∀ (m : ℕ), 1 * m = m
def p_mul_6 : Prop := ∀ (m : ℕ), 2 * m = m + m
def p_mul_7 : Prop := ∀ (a b c : ℕ), a * (b + c) = a * b + a * c
def p_mul_8 : Prop := ∀ (a b c : ℕ), (a + b) * c = a * c + b * c
def p_mul_9 : Prop := ∀ (a b c : ℕ), a * b * c = a * (b * c)

-- 4. Power World (9 levels)
def p_pow_1 : Prop := (0 : ℕ) ^ (0 : ℕ) = 1
def p_pow_2 : Prop := ∀ (m : ℕ), (0 : ℕ) ^ (succ m) = 0
def p_pow_3 : Prop := ∀ (a : ℕ), a ^ (1 : ℕ) = a
def p_pow_4 : Prop := ∀ (m : ℕ), (1 : ℕ) ^ m = 1
def p_pow_5 : Prop := ∀ (a : ℕ), a ^ (2 : ℕ) = a * a
def p_pow_6 : Prop := ∀ (a m n : ℕ), a ^ (m + n) = a ^ m * a ^ n
def p_pow_7 : Prop := ∀ (a b n : ℕ), (a * b) ^ n = a ^ n * b ^ n
def p_pow_8 : Prop := ∀ (a m n : ℕ), (a ^ m) ^ n = a ^ (m * n)
def p_pow_9 : Prop := ∀ (a b : ℕ), (a + b) ^ (2 : ℕ) = a ^ (2 : ℕ) + b ^ (2 : ℕ) + 2 * a * b

-- 5. Implication World (11 levels)
def p_imp_1 : Prop := ∀ (x y z : ℕ) (h1 : x + y = 37) (h2 : 3 * x + z = 42), x + y = 37
def p_imp_2 : Prop := ∀ (x y : ℕ) (h : 0 + x = 0 + y + 2), x = y + 2
def p_imp_3 : Prop := ∀ (x y : ℕ) (h1 : x = 37) (h2 : x = 37 → y = 42), y = 42
def p_imp_4 : Prop := ∀ (x : ℕ) (h : x + 1 = 4), x = 3
def p_imp_5 : Prop := ∀ (x : ℕ) (h : x + 1 = 4), x = 3
def p_imp_6 : Prop := ∀ (x : ℕ), x = 37 → x = 37
def p_imp_7 : Prop := ∀ (x y : ℕ), x + 1 = y + 1 → x = y
def p_imp_8 : Prop := ∀ (x y : ℕ) (h1 : x = y) (h2 : x ≠ y), False
def p_imp_9 : Prop := (0 : ℕ) ≠ 1
def p_imp_10 : Prop := (1 : ℕ) ≠ 0
def p_imp_11 : Prop := (2 : ℕ) + 2 ≠ 5

-- 6. Algorithm World (9 levels)
def p_alg_1 : Prop := ∀ (a b c : ℕ), a + (b + c) = b + (a + c)
def p_alg_2 : Prop := ∀ (a b c d : ℕ), a + b + (c + d) = a + c + d + b
def p_alg_3 : Prop := ∀ (a b c d e f g h : ℕ), (d + f) + (h + (a + c)) + (g + e + b) = a + b + c + d + e + f + g + h
def p_alg_4 : Prop := ∀ (a b : ℕ) (h : succ a = succ b), a = b
def p_alg_5 : Prop := ∀ (a : ℕ) (h : succ a = 0), False
def p_alg_6 : Prop := ∀ (m n : ℕ) (h : m ≠ n), succ m ≠ succ n
def p_alg_7 : Prop := ∀ (a b c : ℕ) (h : a + b = c), b + a = c
def p_alg_8 : Prop := (20 : ℕ) + 20 = 40
def p_alg_9 : Prop := (2 : ℕ) + 2 ≠ 5

-- 7. Advanced Addition World (6 levels)
def p_aadd_1 : Prop := ∀ (a b n : ℕ), a + n = b + n → a = b
def p_aadd_2 : Prop := ∀ (a b n : ℕ), n + a = n + b → a = b
def p_aadd_3 : Prop := ∀ (x y : ℕ), x + y = y → x = 0
def p_aadd_4 : Prop := ∀ (x y : ℕ), x + y = x → y = 0
def p_aadd_5 : Prop := ∀ (a b : ℕ), a + b = 0 → a = 0
def p_aadd_6 : Prop := ∀ (a b : ℕ), a + b = 0 → b = 0

-- 8. ≤ World (11 levels)
def p_le_1 : Prop := ∀ (x : ℕ), x ≤ x
def p_le_2 : Prop := ∀ (x : ℕ), 0 ≤ x
def p_le_3 : Prop := ∀ (x : ℕ), x ≤ succ x
def p_le_4 : Prop := ∀ (x y z : ℕ) (hxy : x ≤ y) (hyz : y ≤ z), x ≤ z
def p_le_5 : Prop := ∀ (x : ℕ) (hx : x ≤ 0), x = 0
def p_le_6 : Prop := ∀ (x y : ℕ) (hxy : x ≤ y) (hyx : y ≤ x), x = y
def p_le_7 : Prop := ∀ (x y : ℕ) (h : x = 37 ∨ y = 42), y = 42 ∨ x = 37
def p_le_8 : Prop := ∀ (x y : ℕ), x ≤ y ∨ y ≤ x
def p_le_9 : Prop := ∀ (x y : ℕ) (hx : succ x ≤ succ y), x ≤ y
def p_le_10 : Prop := ∀ (x : ℕ) (hx : x ≤ 1), x = 0 ∨ x = 1
def p_le_11 : Prop := ∀ (x : ℕ) (hx : x ≤ 2), x = 0 ∨ x = 1 ∨ x = 2

-- 9. Advanced Multiplication World (10 levels)
def p_amul_1 : Prop := ∀ (a b t : ℕ) (h : a ≤ b), a * t ≤ b * t
def p_amul_2 : Prop := ∀ (a b : ℕ) (h : a * b ≠ 0), b ≠ 0
def p_amul_3 : Prop := ∀ (a : ℕ) (ha : a ≠ 0), ∃ n, a = succ n
def p_amul_4 : Prop := ∀ (a : ℕ) (ha : a ≠ 0), 1 ≤ a
def p_amul_5 : Prop := ∀ (a b : ℕ) (h : a * b ≠ 0), a ≤ a * b
def p_amul_6 : Prop := ∀ (x y : ℕ) (h : x * y = 1), x = 1
def p_amul_7 : Prop := ∀ (a b : ℕ) (ha : a ≠ 0) (hb : b ≠ 0), a * b ≠ 0
def p_amul_8 : Prop := ∀ (a b : ℕ) (h : a * b = 0), a = 0 ∨ b = 0
def p_amul_9 : Prop := ∀ (a b : ℕ) (ha : a ≠ 0), ∀ (c : ℕ), a * b = a * c → b = c
def p_amul_10 : Prop := ∀ (a b : ℕ) (ha : a ≠ 0) (h : a * b = a), b = 1

/-! ### Global Rule Catalog for NNG4 -/

def nngRules : List RuleMeta := [
  -- Numerals & core axioms
  { id := "one_eq_succ_zero", constName := ``NNG.one_eq_succ_zero, label := "one_eq_succ_zero", statement := "1 = succ 0", arity := 0, category := "numeral" },
  { id := "two_eq_succ_one", constName := ``NNG.two_eq_succ_one, label := "two_eq_succ_one", statement := "2 = succ 1", arity := 0, category := "numeral" },
  { id := "three_eq_succ_two", constName := ``NNG.three_eq_succ_two, label := "three_eq_succ_two", statement := "3 = succ 2", arity := 0, category := "numeral" },
  { id := "four_eq_succ_three", constName := ``NNG.four_eq_succ_three, label := "four_eq_succ_three", statement := "4 = succ 3", arity := 0, category := "numeral" },
  { id := "five_eq_succ_four", constName := ``NNG.five_eq_succ_four, label := "five_eq_succ_four", statement := "5 = succ 4", arity := 0, category := "numeral" },
  { id := "add_zero", constName := ``NNG.add_zero, label := "add_zero", statement := "a + 0 = a", arity := 1, category := "axiom" },
  { id := "add_succ", constName := ``NNG.add_succ, label := "add_succ", statement := "a + succ d = succ (a + d)", arity := 2, category := "axiom" },
  { id := "mul_zero", constName := ``NNG.mul_zero, label := "mul_zero", statement := "a * 0 = 0", arity := 1, category := "axiom" },
  { id := "mul_succ", constName := ``NNG.mul_succ, label := "mul_succ", statement := "a * succ d = a * d + a", arity := 2, category := "axiom" },
  { id := "pow_zero", constName := ``NNG.pow_zero, label := "pow_zero", statement := "a ^ 0 = 1", arity := 1, category := "axiom" },
  { id := "pow_succ", constName := ``NNG.pow_succ, label := "pow_succ", statement := "a ^ succ d = a ^ d * a", arity := 2, category := "axiom" },
  { id := "pred_succ", constName := ``NNG.pred_succ, label := "pred_succ", statement := "pred (succ n) = n", arity := 1, category := "axiom" },
  { id := "is_zero_zero", constName := ``NNG.is_zero_zero, label := "is_zero_zero", statement := "is_zero 0 = True", arity := 0, category := "axiom" },
  { id := "is_zero_succ", constName := ``NNG.is_zero_succ, label := "is_zero_succ", statement := "is_zero (succ n) = False", arity := 1, category := "axiom" },
  { id := "succ_inj", constName := ``NNG.succ_inj, label := "succ_inj", statement := "succ a = succ b → a = b", arity := 1, category := "axiom" },
  { id := "zero_ne_succ", constName := ``NNG.zero_ne_succ, label := "zero_ne_succ", statement := "0 ≠ succ a", arity := 1, category := "axiom" },
  { id := "succ_ne_zero", constName := ``NNG.succ_ne_zero, label := "succ_ne_zero", statement := "succ a ≠ 0", arity := 1, category := "axiom" },
  -- Tutorial
  { id := "succ_eq_add_one", constName := ``NNG.succ_eq_add_one, label := "succ_eq_add_one", statement := "succ n = n + 1", arity := 1 },
  -- Addition
  { id := "zero_add", constName := ``NNG.zero_add, label := "zero_add", statement := "0 + n = n", arity := 1 },
  { id := "succ_add", constName := ``NNG.succ_add, label := "succ_add", statement := "succ a + b = succ (a + b)", arity := 2 },
  { id := "add_comm", constName := ``NNG.add_comm, label := "add_comm", statement := "a + b = b + a", arity := 2 },
  { id := "add_assoc", constName := ``NNG.add_assoc, label := "add_assoc", statement := "a + b + c = a + (b + c)", arity := 3 },
  { id := "add_right_comm", constName := ``NNG.add_right_comm, label := "add_right_comm", statement := "a + b + c = a + c + b", arity := 3 },
  -- Multiplication
  { id := "mul_one", constName := ``NNG.mul_one, label := "mul_one", statement := "m * 1 = m", arity := 1 },
  { id := "zero_mul", constName := ``NNG.zero_mul, label := "zero_mul", statement := "0 * m = 0", arity := 1 },
  { id := "succ_mul", constName := ``NNG.succ_mul, label := "succ_mul", statement := "succ a * b = a * b + b", arity := 2 },
  { id := "mul_comm", constName := ``NNG.mul_comm, label := "mul_comm", statement := "a * b = b * a", arity := 2 },
  { id := "one_mul", constName := ``NNG.one_mul, label := "one_mul", statement := "1 * m = m", arity := 1 },
  { id := "two_mul", constName := ``NNG.two_mul, label := "two_mul", statement := "2 * m = m + m", arity := 1 },
  { id := "mul_add", constName := ``NNG.mul_add, label := "mul_add", statement := "a * (b + c) = a * b + a * c", arity := 3 },
  { id := "add_mul", constName := ``NNG.add_mul, label := "add_mul", statement := "(a + b) * c = a * c + b * c", arity := 3 },
  { id := "mul_assoc", constName := ``NNG.mul_assoc, label := "mul_assoc", statement := "a * b * c = a * (b * c)", arity := 3 },
  -- Power
  { id := "zero_pow_zero", constName := ``NNG.zero_pow_zero, label := "zero_pow_zero", statement := "0 ^ 0 = 1", arity := 0 },
  { id := "zero_pow_succ", constName := ``NNG.zero_pow_succ, label := "zero_pow_succ", statement := "0 ^ succ m = 0", arity := 1 },
  { id := "pow_one", constName := ``NNG.pow_one, label := "pow_one", statement := "a ^ 1 = a", arity := 1 },
  { id := "one_pow", constName := ``NNG.one_pow, label := "one_pow", statement := "1 ^ m = 1", arity := 1 },
  { id := "pow_two", constName := ``NNG.pow_two, label := "pow_two", statement := "a ^ 2 = a * a", arity := 1 },
  { id := "pow_add", constName := ``NNG.pow_add, label := "pow_add", statement := "a ^ (m + n) = a ^ m * a ^ n", arity := 3 },
  { id := "mul_pow", constName := ``NNG.mul_pow, label := "mul_pow", statement := "(a * b) ^ n = a ^ n * b ^ n", arity := 3 },
  { id := "pow_mul", constName := ``NNG.pow_mul, label := "pow_mul", statement := "(a ^ m) ^ n = a ^ (m * n)", arity := 3 },
  -- Implication & Algorithm
  { id := "zero_ne_one", constName := ``NNG.zero_ne_one, label := "zero_ne_one", statement := "0 ≠ 1", arity := 0 },
  { id := "one_ne_zero", constName := ``NNG.one_ne_zero, label := "one_ne_zero", statement := "1 ≠ 0", arity := 0 },
  { id := "add_left_comm", constName := ``NNG.add_left_comm, label := "add_left_comm", statement := "a + (b + c) = b + (a + c)", arity := 3 },
  -- Advanced Addition
  { id := "add_right_cancel", constName := ``NNG.add_right_cancel, label := "add_right_cancel", statement := "a + n = b + n → a = b", arity := 4 },
  { id := "add_left_cancel", constName := ``NNG.add_left_cancel, label := "add_left_cancel", statement := "n + a = n + b → a = b", arity := 4 },
  { id := "add_left_eq_self", constName := ``NNG.add_left_eq_self, label := "add_left_eq_self", statement := "x + y = y → x = 0", arity := 3 },
  { id := "add_right_eq_self", constName := ``NNG.add_right_eq_self, label := "add_right_eq_self", statement := "x + y = x → y = 0", arity := 3 },
  { id := "add_right_eq_zero", constName := ``NNG.add_right_eq_zero, label := "add_right_eq_zero", statement := "a + b = 0 → a = 0", arity := 3 },
  { id := "add_left_eq_zero", constName := ``NNG.add_left_eq_zero, label := "add_left_eq_zero", statement := "a + b = 0 → b = 0", arity := 3 },
  -- ≤ World
  { id := "le_refl", constName := ``NNG.le_refl, label := "le_refl", statement := "x ≤ x", arity := 1 },
  { id := "zero_le", constName := ``NNG.zero_le, label := "zero_le", statement := "0 ≤ x", arity := 1 },
  { id := "le_succ_self", constName := ``NNG.le_succ_self, label := "le_succ_self", statement := "x ≤ succ x", arity := 1 },
  { id := "le_trans", constName := ``NNG.le_trans, label := "le_trans", statement := "x ≤ y → y ≤ z → x ≤ z", arity := 5 },
  { id := "le_zero", constName := ``NNG.le_zero, label := "le_zero", statement := "x ≤ 0 → x = 0", arity := 2 },
  { id := "le_antisymm", constName := ``NNG.le_antisymm, label := "le_antisymm", statement := "x ≤ y → y ≤ x → x = y", arity := 4 },
  { id := "le_total", constName := ``NNG.le_total, label := "le_total", statement := "x ≤ y ∨ y ≤ x", arity := 2 },
  { id := "succ_le_succ", constName := ``NNG.succ_le_succ, label := "succ_le_succ", statement := "succ x ≤ succ y → x ≤ y", arity := 3 },
  { id := "le_one", constName := ``NNG.le_one, label := "le_one", statement := "x ≤ 1 → x = 0 ∨ x = 1", arity := 2 },
  { id := "le_two", constName := ``NNG.le_two, label := "le_two", statement := "x ≤ 2 → x = 0 ∨ x = 1 ∨ x = 2", arity := 2 },
  -- Advanced Multiplication
  { id := "mul_le_mul_right", constName := ``NNG.mul_le_mul_right, label := "mul_le_mul_right", statement := "a ≤ b → a * t ≤ b * t", arity := 4 },
  { id := "mul_left_ne_zero", constName := ``NNG.mul_left_ne_zero, label := "mul_left_ne_zero", statement := "a * b ≠ 0 → b ≠ 0", arity := 3 },
  { id := "eq_succ_of_ne_zero", constName := ``NNG.eq_succ_of_ne_zero, label := "eq_succ_of_ne_zero", statement := "a ≠ 0 → ∃ n, a = succ n", arity := 2 },
  { id := "one_le_of_ne_zero", constName := ``NNG.one_le_of_ne_zero, label := "one_le_of_ne_zero", statement := "a ≠ 0 → 1 ≤ a", arity := 2 },
  { id := "le_mul_right", constName := ``NNG.le_mul_right, label := "le_mul_right", statement := "a * b ≠ 0 → a ≤ a * b", arity := 3 },
  { id := "mul_right_eq_one", constName := ``NNG.mul_right_eq_one, label := "mul_right_eq_one", statement := "x * y = 1 → x = 1", arity := 3 },
  { id := "mul_ne_zero", constName := ``NNG.mul_ne_zero, label := "mul_ne_zero", statement := "a ≠ 0 → b ≠ 0 → a * b ≠ 0", arity := 4 },
  { id := "mul_eq_zero", constName := ``NNG.mul_eq_zero, label := "mul_eq_zero", statement := "a * b = 0 → a = 0 ∨ b = 0", arity := 3 },
  { id := "mul_left_cancel", constName := ``NNG.mul_left_cancel, label := "mul_left_cancel", statement := "a ≠ 0 → a * b = a * c → b = c", arity := 5 }
]

private def dedupRules (rs : List String) : List String :=
  rs.foldl (fun acc r => if acc.contains r then acc else acc ++ [r]) []

private def tutBase : List String :=
  ["one_eq_succ_zero", "two_eq_succ_one", "three_eq_succ_two", "four_eq_succ_three", "add_zero", "add_succ", "succ_eq_add_one"]

private def addDone : List String :=
  tutBase ++ ["zero_add", "succ_add", "add_comm", "add_assoc", "add_right_comm"]

private def mulDone : List String :=
  addDone ++ ["mul_zero", "mul_succ", "mul_one", "zero_mul", "succ_mul", "mul_comm", "one_mul", "two_mul", "mul_add", "add_mul", "mul_assoc"]

private def impDone : List String :=
  addDone ++ ["five_eq_succ_four", "succ_inj", "zero_ne_succ", "succ_ne_zero", "zero_ne_one", "one_ne_zero"]

private def alg45Base : List String :=
  impDone.filter fun r => r != "succ_inj" && r != "succ_ne_zero" && r != "zero_ne_succ"

private def aaddDone : List String :=
  impDone ++ ["add_right_cancel", "add_left_cancel", "add_left_eq_self", "add_right_eq_self", "add_right_eq_zero", "add_left_eq_zero"]

private def leDone : List String :=
  aaddDone ++ ["le_refl", "zero_le", "le_succ_self", "le_trans", "le_zero", "le_antisymm", "le_total", "succ_le_succ", "le_one", "le_two"]

private def amulBase : List String :=
  dedupRules (mulDone ++ leDone)

/-! ### World 1: Tutorial World (8 levels) -/

def tutorialWorld : WorldSpec := {
  id := "tutorial", title := "Tutorial World", shortTitle := "Tutorial"
  description := "Learn rfl, rw, reverse ←, and argument targeting to prove 2 + 2 = 4."
  icon := "🌱", tier := 0, requires := []
  levels := [
    {
      packId := "nng4", worldId := "tutorial", id := 1, slug := "L1"
      title := "The rfl Tactic", subtitle := "When both sides match identically, snap rfl to close the goal."
      propName := ``p_tut_1, binderNames := [`x, `q]
      allowedTactics := ["rfl"], allowedRules := []
      allowReverse := false, allowArgs := false
      unlockBanner := "Unlocked: rfl (Reflexivity)"
      hint := "Both sides of = are already identical. Click the green rfl block."
    },
    {
      packId := "nng4", worldId := "tutorial", id := 2, slug := "L2"
      title := "The rw Tactic", subtitle := "Swap a variable using an assumption with rw."
      propName := ``p_tut_2, binderNames := [`x, `y, `h]
      allowedTactics := ["rfl", "rw"], allowedRules := []
      allowReverse := false, allowArgs := false
      unlockBanner := "Unlocked: rw [ _ ] & assumption chip h"
      hint := "Snap rw [h] to replace y with x + 7, then finish with rfl."
    },
    {
      packId := "nng4", worldId := "tutorial", id := 3, slug := "L3"
      title := "Numbers", subtitle := "Unpack numerals into successor steps."
      propName := ``p_tut_3, binderNames := []
      allowedTactics := ["rfl", "rw"], allowedRules := ["two_eq_succ_one", "one_eq_succ_zero"]
      allowReverse := false, allowArgs := false
      unlockBanner := "Unlocked: two_eq_succ_one & one_eq_succ_zero"
      hint := "Rewrite 2 into succ 1, then 1 into succ 0, then close with rfl."
    },
    {
      packId := "nng4", worldId := "tutorial", id := 4, slug := "L4"
      title := "Reverse Rewrite ←", subtitle := "Flip a rule backwards to fold succ steps into numbers."
      propName := ``p_tut_4, binderNames := []
      allowedTactics := ["rfl", "rw"], allowedRules := ["two_eq_succ_one", "one_eq_succ_zero"]
      allowReverse := true, allowArgs := false, requireReverse := true
      unlockBanner := "Unlocked: ← reverse arrow inside rw"
      hint := "Toggle ← on rw to turn succ 0 into 1, and succ 1 into 2."
      masteryNudge := some "Valid Lean proof. To practice the new ← arrow, include at least one reverse rewrite (rw [← ...]) to unlock Level 5."
    },
    {
      packId := "nng4", worldId := "tutorial", id := 5, slug := "L5"
      title := "Adding Zero", subtitle := "Clean up + 0 terms with add_zero."
      propName := ``p_tut_5, binderNames := [`a, `b, `c]
      allowedTactics := ["rfl", "rw"], allowedRules := ["two_eq_succ_one", "one_eq_succ_zero", "add_zero"]
      allowReverse := true, allowArgs := false
      unlockBanner := "Unlocked: add_zero (a + 0 = a)"
      hint := "Rewrite add_zero twice to eliminate both + 0 terms, then close with rfl."
    },
    {
      packId := "nng4", worldId := "tutorial", id := 6, slug := "L6"
      title := "Precision Rewriting", subtitle := "Target a specific term by snapping an argument into a rule."
      propName := ``p_tut_6, binderNames := [`a, `b, `c]
      allowedTactics := ["rfl", "rw"], allowedRules := ["two_eq_succ_one", "one_eq_succ_zero", "add_zero"]
      allowReverse := true, allowArgs := true, requireArg := true
      unlockBanner := "Unlocked: argument slot (e.g. rw [add_zero c])"
      hint := "Pick c inside the add_zero slot to eliminate c + 0 first."
      masteryNudge := some "Valid Lean proof. To practice the argument slot, target a variable like rw [add_zero c] at least once to unlock Level 7."
    },
    {
      packId := "nng4", worldId := "tutorial", id := 7, slug := "L7"
      title := "add_succ", subtitle := "Pull succ out of addition to prove succ n = n + 1."
      propName := ``p_tut_7, ownTheoremName := some ``NNG.succ_eq_add_one, binderNames := [`n]
      allowedTactics := ["rfl", "rw"], allowedRules := ["two_eq_succ_one", "one_eq_succ_zero", "add_zero", "add_succ"]
      allowReverse := true, allowArgs := true
      unlockBanner := "Unlocked: add_succ (a + succ d = succ (a + d))"
      hint := "Turn 1 into succ 0, pull succ out with add_succ, clean + 0 with add_zero, then rfl."
    },
    {
      packId := "nng4", worldId := "tutorial", id := 8, slug := "L8", isBoss := true
      title := "Boss: 2 + 2 = 4", subtitle := "Combine what you learned to prove 2 + 2 = 4 from scratch."
      propName := ``p_tut_8, binderNames := []
      allowedTactics := ["rfl", "rw"]
      allowedRules := ["two_eq_succ_one", "one_eq_succ_zero", "add_zero", "add_succ", "three_eq_succ_two", "four_eq_succ_three"]
      allowReverse := true, allowArgs := true
      unlockBanner := "Boss Unlock: three_eq_succ_two & four_eq_succ_three"
      hint := "Unpack 4 and 3 (or fold back with ←), unpack 2 and 1, push succ out with add_succ and add_zero, then rfl."
    }
  ]
}

/-! ### World 2: Addition World (5 levels) -/

def additionWorld : WorldSpec := {
  id := "addition", title := "Addition World", shortTitle := "Addition"
  description := "Unlock the C-shaped induction block to prove commutativity and associativity of +."
  icon := "➕", tier := 1, requires := ["tutorial"]
  levels := [
    {
      packId := "nng4", worldId := "addition", id := 1, slug := "L1"
      title := "zero_add", subtitle := "Prove 0 + n = n with your first C-shaped induction block."
      propName := ``p_add_1, ownTheoremName := some ``NNG.zero_add, binderNames := [`n]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := tutBase
      unlockBanner := "Unlocked: C-shaped induction block"
      hint := "Snap induction n, then solve case 0 with add_zero and rfl, and case succ d with add_succ, hd, and rfl."
    },
    {
      packId := "nng4", worldId := "addition", id := 2, slug := "L2"
      title := "succ_add", subtitle := "Pull succ out of the left side of addition."
      propName := ``p_add_2, ownTheoremName := some ``NNG.succ_add, binderNames := [`a, `b]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := tutBase ++ ["zero_add"]
      unlockBanner := "Unlocked: zero_add (0 + n = n)"
      hint := "Induct on b. Both cases simplify with add_zero, add_succ, and the inductive hypothesis hd."
    },
    {
      packId := "nng4", worldId := "addition", id := 3, slug := "L3"
      title := "add_comm", subtitle := "Prove addition is commutative: a + b = b + a."
      propName := ``p_add_3, ownTheoremName := some ``NNG.add_comm, binderNames := [`a, `b]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := tutBase ++ ["zero_add", "succ_add"]
      unlockBanner := "Unlocked: succ_add (succ a + b = succ (a + b))"
      hint := "Induction on b: base case rewrites add_zero and zero_add; step rewrites add_succ, succ_add, and hd."
    },
    {
      packId := "nng4", worldId := "addition", id := 4, slug := "L4"
      title := "add_assoc", subtitle := "Prove addition is associative: (a + b) + c = a + (b + c)."
      propName := ``p_add_4, ownTheoremName := some ``NNG.add_assoc, binderNames := [`a, `b, `c]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := tutBase ++ ["zero_add", "succ_add", "add_comm"]
      unlockBanner := "Unlocked: add_comm (a + b = b + a)"
      hint := "Induction on c: base case rewrites add_zero twice; step rewrites add_succ three times and hd."
    },
    {
      packId := "nng4", worldId := "addition", id := 5, slug := "L5", isBoss := true
      title := "Boss: add_right_comm", subtitle := "Swap the last two terms without induction."
      propName := ``p_add_5, ownTheoremName := some ``NNG.add_right_comm, binderNames := [`a, `b, `c]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := tutBase ++ ["zero_add", "succ_add", "add_comm", "add_assoc"]
      unlockBanner := "Unlocked: add_assoc"
      hint := "Rewrite add_assoc, then add_comm b c, then ← add_assoc, then rfl."
    }
  ]
}

/-! ### World 3: Multiplication World (9 levels) -/

def multiplicationWorld : WorldSpec := {
  id := "multiplication", title := "Multiplication World", shortTitle := "Multiplication"
  description := "Prove multiplication axioms, distributivity, and mul_assoc."
  icon := "✖️", tier := 2, requires := ["addition"]
  levels := [
    {
      packId := "nng4", worldId := "multiplication", id := 1, slug := "L1"
      title := "mul_one", subtitle := "Prove m * 1 = m from mul_zero and mul_succ."
      propName := ``p_mul_1, ownTheoremName := some ``NNG.mul_one, binderNames := [`m]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := addDone ++ ["mul_zero", "mul_succ"]
      unlockBanner := "Unlocked: mul_zero & mul_succ"
      hint := "Rewrite one_eq_succ_zero, mul_succ, mul_zero, zero_add, then rfl."
    },
    {
      packId := "nng4", worldId := "multiplication", id := 2, slug := "L2"
      title := "zero_mul", subtitle := "Prove 0 * m = 0 by induction on m."
      propName := ``p_mul_2, ownTheoremName := some ``NNG.zero_mul, binderNames := [`m]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := addDone ++ ["mul_zero", "mul_succ", "mul_one"]
      unlockBanner := "Unlocked: mul_one (m * 1 = m)"
      hint := "Induction on m: base rewrites mul_zero; step rewrites mul_succ, hd, and add_zero."
    },
    {
      packId := "nng4", worldId := "multiplication", id := 3, slug := "L3"
      title := "succ_mul", subtitle := "Prove succ a * b = a * b + b."
      propName := ``p_mul_3, ownTheoremName := some ``NNG.succ_mul, binderNames := [`a, `b]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := addDone ++ ["mul_zero", "mul_succ", "mul_one", "zero_mul"]
      unlockBanner := "Unlocked: zero_mul (0 * m = 0)"
      hint := "Induction on b: in succ d, rewrite mul_succ twice, hd, add_succ twice, and add_right_comm."
    },
    {
      packId := "nng4", worldId := "multiplication", id := 4, slug := "L4"
      title := "mul_comm", subtitle := "Prove multiplication is commutative: a * b = b * a."
      propName := ``p_mul_4, ownTheoremName := some ``NNG.mul_comm, binderNames := [`a, `b]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := addDone ++ ["mul_zero", "mul_succ", "mul_one", "zero_mul", "succ_mul"]
      unlockBanner := "Unlocked: succ_mul"
      hint := "Induction on b: base rewrites mul_zero and zero_mul; step rewrites mul_succ, succ_mul, and hd."
    },
    {
      packId := "nng4", worldId := "multiplication", id := 5, slug := "L5"
      title := "one_mul", subtitle := "Prove 1 * m = m in two moves."
      propName := ``p_mul_5, ownTheoremName := some ``NNG.one_mul, binderNames := [`m]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := addDone ++ ["mul_zero", "mul_succ", "mul_one", "zero_mul", "succ_mul", "mul_comm"]
      unlockBanner := "Unlocked: mul_comm (a * b = b * a)"
      hint := "Rewrite mul_comm, mul_one, then rfl."
    },
    {
      packId := "nng4", worldId := "multiplication", id := 6, slug := "L6"
      title := "two_mul", subtitle := "Prove 2 * m = m + m."
      propName := ``p_mul_6, ownTheoremName := some ``NNG.two_mul, binderNames := [`m]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := addDone ++ ["mul_zero", "mul_succ", "mul_one", "zero_mul", "succ_mul", "mul_comm", "one_mul"]
      unlockBanner := "Unlocked: one_mul (1 * m = m)"
      hint := "Rewrite two_eq_succ_one, succ_mul, one_mul, then rfl."
    },
    {
      packId := "nng4", worldId := "multiplication", id := 7, slug := "L7"
      title := "mul_add", subtitle := "Left distributivity: a * (b + c) = a * b + a * c."
      propName := ``p_mul_7, ownTheoremName := some ``NNG.mul_add, binderNames := [`a, `b, `c]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := addDone ++ ["mul_zero", "mul_succ", "mul_one", "zero_mul", "succ_mul", "mul_comm", "one_mul", "two_mul"]
      unlockBanner := "Unlocked: two_mul (2 * m = m + m)"
      hint := "Induction on c: step case rewrites add_succ, mul_succ twice, hd, and add_assoc."
    },
    {
      packId := "nng4", worldId := "multiplication", id := 8, slug := "L8"
      title := "add_mul", subtitle := "Right distributivity: (a + b) * c = a * c + b * c."
      propName := ``p_mul_8, ownTheoremName := some ``NNG.add_mul, binderNames := [`a, `b, `c]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := addDone ++ ["mul_zero", "mul_succ", "mul_one", "zero_mul", "succ_mul", "mul_comm", "one_mul", "two_mul", "mul_add"]
      unlockBanner := "Unlocked: mul_add"
      hint := "Rewrite mul_comm, mul_add, mul_comm c a, and mul_comm c b, then rfl."
    },
    {
      packId := "nng4", worldId := "multiplication", id := 9, slug := "L9", isBoss := true
      title := "Boss: mul_assoc", subtitle := "Prove multiplication is associative: (a * b) * c = a * (b * c)."
      propName := ``p_mul_9, ownTheoremName := some ``NNG.mul_assoc, binderNames := [`a, `b, `c]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := addDone ++ ["mul_zero", "mul_succ", "mul_one", "zero_mul", "succ_mul", "mul_comm", "one_mul", "two_mul", "mul_add", "add_mul"]
      unlockBanner := "Unlocked: add_mul"
      hint := "Induction on c: base rewrites mul_zero three times; step rewrites mul_succ twice, mul_add, and hd."
    }
  ]
}

/-! ### World 4: Power World (9 levels) -/

def powerWorld : WorldSpec := {
  id := "power", title := "Power World", shortTitle := "Power"
  description := "Prove exponentiation laws up to the binomial square (a + b)² = a² + b² + 2ab."
  icon := "⚡", tier := 3, requires := ["multiplication"]
  levels := [
    {
      packId := "nng4", worldId := "power", id := 1, slug := "L1"
      title := "zero_pow_zero", subtitle := "Prove 0 ^ 0 = 1 using pow_zero."
      propName := ``p_pow_1, ownTheoremName := some ``NNG.zero_pow_zero, binderNames := []
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := mulDone ++ ["pow_zero", "pow_succ"]
      unlockBanner := "Unlocked: pow_zero & pow_succ"
      hint := "Rewrite pow_zero, then rfl."
    },
    {
      packId := "nng4", worldId := "power", id := 2, slug := "L2"
      title := "zero_pow_succ", subtitle := "Prove 0 ^ (succ m) = 0."
      propName := ``p_pow_2, ownTheoremName := some ``NNG.zero_pow_succ, binderNames := [`m]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := mulDone ++ ["pow_zero", "pow_succ", "zero_pow_zero"]
      unlockBanner := "Unlocked: zero_pow_zero"
      hint := "Rewrite pow_succ, mul_zero, then rfl."
    },
    {
      packId := "nng4", worldId := "power", id := 3, slug := "L3"
      title := "pow_one", subtitle := "Prove a ^ 1 = a."
      propName := ``p_pow_3, ownTheoremName := some ``NNG.pow_one, binderNames := [`a]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := mulDone ++ ["pow_zero", "pow_succ", "zero_pow_zero", "zero_pow_succ"]
      unlockBanner := "Unlocked: zero_pow_succ"
      hint := "Rewrite one_eq_succ_zero, pow_succ, pow_zero, one_mul, then rfl."
    },
    {
      packId := "nng4", worldId := "power", id := 4, slug := "L4"
      title := "one_pow", subtitle := "Prove 1 ^ m = 1 by induction."
      propName := ``p_pow_4, ownTheoremName := some ``NNG.one_pow, binderNames := [`m]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := mulDone ++ ["pow_zero", "pow_succ", "zero_pow_zero", "zero_pow_succ", "pow_one"]
      unlockBanner := "Unlocked: pow_one"
      hint := "Induction on m: base rewrites pow_zero; step rewrites pow_succ, hd, and mul_one."
    },
    {
      packId := "nng4", worldId := "power", id := 5, slug := "L5"
      title := "pow_two", subtitle := "Prove a ^ 2 = a * a."
      propName := ``p_pow_5, ownTheoremName := some ``NNG.pow_two, binderNames := [`a]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := mulDone ++ ["pow_zero", "pow_succ", "zero_pow_zero", "zero_pow_succ", "pow_one", "one_pow"]
      unlockBanner := "Unlocked: one_pow"
      hint := "Rewrite two_eq_succ_one, pow_succ, pow_one, then rfl."
    },
    {
      packId := "nng4", worldId := "power", id := 6, slug := "L6"
      title := "pow_add", subtitle := "Prove a ^ (m + n) = a ^ m * a ^ n."
      propName := ``p_pow_6, ownTheoremName := some ``NNG.pow_add, binderNames := [`a, `m, `n]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := mulDone ++ ["pow_zero", "pow_succ", "zero_pow_zero", "zero_pow_succ", "pow_one", "one_pow", "pow_two"]
      unlockBanner := "Unlocked: pow_two"
      hint := "Induction on n: base rewrites add_zero, pow_zero, mul_one; step rewrites add_succ, pow_succ twice, hd, and mul_assoc."
    },
    {
      packId := "nng4", worldId := "power", id := 7, slug := "L7"
      title := "mul_pow", subtitle := "Prove (a * b) ^ n = a ^ n * b ^ n."
      propName := ``p_pow_7, ownTheoremName := some ``NNG.mul_pow, binderNames := [`a, `b, `n]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := mulDone ++ ["pow_zero", "pow_succ", "zero_pow_zero", "zero_pow_succ", "pow_one", "one_pow", "pow_two", "pow_add"]
      unlockBanner := "Unlocked: pow_add"
      hint := "Induction on n: in the step case rearrange products with mul_assoc and mul_comm (b ^ d) a."
    },
    {
      packId := "nng4", worldId := "power", id := 8, slug := "L8"
      title := "pow_mul", subtitle := "Prove (a ^ m) ^ n = a ^ (m * n)."
      propName := ``p_pow_8, ownTheoremName := some ``NNG.pow_mul, binderNames := [`a, `m, `n]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := mulDone ++ ["pow_zero", "pow_succ", "zero_pow_zero", "zero_pow_succ", "pow_one", "one_pow", "pow_two", "pow_add", "mul_pow"]
      unlockBanner := "Unlocked: mul_pow"
      hint := "Induction on n: step case rewrites pow_succ, mul_succ, pow_add, and hd."
    },
    {
      packId := "nng4", worldId := "power", id := 9, slug := "L9", isBoss := true
      title := "Boss: add_sq", subtitle := "Prove (a + b) ^ 2 = a ^ 2 + b ^ 2 + 2 * a * b."
      propName := ``p_pow_9, ownTheoremName := some ``NNG.add_sq, binderNames := [`a, `b]
      allowedTactics := ["rfl", "rw", "induction"], allowedRules := mulDone ++ ["pow_zero", "pow_succ", "zero_pow_zero", "zero_pow_succ", "pow_one", "one_pow", "pow_two", "pow_add", "mul_pow", "pow_mul"]
      unlockBanner := "Unlocked: pow_mul"
      hint := "Expand all squares with pow_two, distribute with add_mul and mul_add, and collect a * b + a * b with ← two_mul."
    }
  ]
}

/-! ### World 5: Implication World (11 levels) -/

def implicationWorld : WorldSpec := {
  id := "implication", title := "Implication World", shortTitle := "Implication"
  description := "Unlock exact, apply, intro, symm, and rw at h for logical proofs."
  icon := "➡️", tier := 1, requires := ["tutorial"]
  levels := [
    {
      packId := "nng4", worldId := "implication", id := 1, slug := "L1"
      title := "The exact Tactic", subtitle := "When an assumption already matches the goal, snap exact."
      propName := ``p_imp_1, binderNames := [`x, `y, `z, `h1, `h2]
      allowedTactics := ["rfl", "rw", "exact"], allowedRules := tutBase
      unlockBanner := "Unlocked: exact block"
      hint := "h1 already matches the goal. Snap exact h1."
    },
    {
      packId := "nng4", worldId := "implication", id := 2, slug := "L2"
      title := "Rewriting at a Hypothesis", subtitle := "Target an assumption with rw [...] at h."
      propName := ``p_imp_2, binderNames := [`x, `y, `h]
      allowedTactics := ["rfl", "rw", "exact"], allowedRules := tutBase ++ ["zero_add"]
      allowAtHyp := true
      unlockBanner := "Unlocked: rw [ _ ] at h"
      hint := "Rewrite zero_add at h twice, then finish with exact h."
    },
    {
      packId := "nng4", worldId := "implication", id := 3, slug := "L3"
      title := "The apply Tactic", subtitle := "Work backwards through an implication P → Q."
      propName := ``p_imp_3, binderNames := [`x, `y, `h1, `h2]
      allowedTactics := ["rfl", "rw", "exact", "apply"], allowedRules := tutBase
      allowAtHyp := true
      unlockBanner := "Unlocked: apply block"
      hint := "Snap apply h2 to turn the goal into x = 37, then exact h1."
    },
    {
      packId := "nng4", worldId := "implication", id := 4, slug := "L4"
      title := "succ_inj", subtitle := "Peel succ off both sides of an equation with apply succ_inj."
      propName := ``p_imp_4, binderNames := [`x, `h]
      allowedTactics := ["rfl", "rw", "exact", "apply"], allowedRules := tutBase ++ ["succ_inj"]
      allowAtHyp := true
      unlockBanner := "Unlocked: succ_inj (succ a = succ b → a = b)"
      hint := "Apply succ_inj, rewrite succ_eq_add_one and ← four_eq_succ_three, then exact h."
    },
    {
      packId := "nng4", worldId := "implication", id := 5, slug := "L5"
      title := "Forward Reasoning at h", subtitle := "Rewrite h first, then peel succ with succ_inj."
      propName := ``p_imp_5, binderNames := [`x, `h]
      allowedTactics := ["rfl", "rw", "exact", "apply"], allowedRules := tutBase ++ ["succ_inj"]
      allowAtHyp := true
      unlockBanner := "Practice: rw at h + apply succ_inj"
      hint := "Rewrite ← succ_eq_add_one and four_eq_succ_three at h, then apply succ_inj and exact h."
    },
    {
      packId := "nng4", worldId := "implication", id := 6, slug := "L6"
      title := "The intro Tactic", subtitle := "Pull the left side of P → Q into Assumptions with intro."
      propName := ``p_imp_6, binderNames := [`x]
      allowedTactics := ["rfl", "rw", "exact", "apply", "intro"], allowedRules := tutBase ++ ["succ_inj"]
      allowAtHyp := true
      unlockBanner := "Unlocked: intro block"
      hint := "Snap intro h to assume x = 37, then exact h."
    },
    {
      packId := "nng4", worldId := "implication", id := 7, slug := "L7"
      title := "Implication + succ_inj", subtitle := "Prove x + 1 = y + 1 → x = y."
      propName := ``p_imp_7, binderNames := [`x, `y]
      allowedTactics := ["rfl", "rw", "exact", "apply", "intro"], allowedRules := tutBase ++ ["succ_inj"]
      allowAtHyp := true
      unlockBanner := "Combining intro, rw at h, apply, exact"
      hint := "Snap intro h, rewrite ← succ_eq_add_one twice at h, apply succ_inj, then exact h."
    },
    {
      packId := "nng4", worldId := "implication", id := 8, slug := "L8"
      title := "Negation & False", subtitle := "Remember: x ≠ y means x = y → False."
      propName := ``p_imp_8, binderNames := [`x, `y, `h1, `h2]
      allowedTactics := ["rfl", "rw", "exact", "apply", "intro"], allowedRules := tutBase ++ ["succ_inj"]
      allowAtHyp := true
      unlockBanner := "Logic insight: ≠ is → False"
      hint := "Apply h2 (turns False into x = y), then exact h1."
    },
    {
      packId := "nng4", worldId := "implication", id := 9, slug := "L9"
      title := "zero_ne_one", subtitle := "Prove 0 ≠ 1 using Peano's zero_ne_succ."
      propName := ``p_imp_9, ownTheoremName := some ``NNG.zero_ne_one, binderNames := []
      allowedTactics := ["rfl", "rw", "exact", "apply", "intro"], allowedRules := tutBase ++ ["succ_inj", "zero_ne_succ"]
      allowAtHyp := true
      unlockBanner := "Unlocked: zero_ne_succ (0 ≠ succ a)"
      hint := "Snap intro h, rewrite one_eq_succ_zero at h, apply zero_ne_succ 0, then exact h."
    },
    {
      packId := "nng4", worldId := "implication", id := 10, slug := "L10"
      title := "one_ne_zero", subtitle := "Flip 1 ≠ 0 into 0 ≠ 1 with symm."
      propName := ``p_imp_10, ownTheoremName := some ``NNG.one_ne_zero, binderNames := []
      allowedTactics := ["rfl", "rw", "exact", "apply", "intro", "symm"], allowedRules := tutBase ++ ["succ_inj", "zero_ne_succ", "zero_ne_one"]
      allowAtHyp := true
      unlockBanner := "Unlocked: symm & zero_ne_one"
      hint := "Snap symm to turn 1 ≠ 0 into 0 ≠ 1, then exact zero_ne_one."
    },
    {
      packId := "nng4", worldId := "implication", id := 11, slug := "L11", isBoss := true
      title := "Boss: 2 + 2 ≠ 5", subtitle := "Prove 2 + 2 ≠ 5 by peeling succ four times down to 0 = succ 0."
      propName := ``p_imp_11, binderNames := []
      allowedTactics := ["rfl", "rw", "exact", "apply", "intro", "symm", "have"]
      allowedRules := tutBase ++ ["five_eq_succ_four", "succ_inj", "zero_ne_succ", "zero_ne_one", "one_ne_zero"]
      allowAtHyp := true
      unlockBanner := "Unlocked: five_eq_succ_four & have"
      hint := "Snap intro h, reduce 2 + 2 and 5 to succ^4 0 = succ^5 0 at h, peel with have h1 := succ_inj h four times, then apply zero_ne_succ 0 and exact."
    }
  ]
}

/-! ### World 6: Algorithm World (9 levels) -/

def algorithmWorld : WorldSpec := {
  id := "algorithm", title := "Algorithm World", shortTitle := "Algorithm"
  description := "Unlock simp_add, pred, is_zero, contrapose, and decide to automate arithmetic."
  icon := "🤖", tier := 2, requires := ["addition", "implication"]
  levels := [
    {
      packId := "nng4", worldId := "algorithm", id := 1, slug := "L1"
      title := "add_left_comm", subtitle := "Swap the first two terms in a + (b + c)."
      propName := ``p_alg_1, ownTheoremName := some ``NNG.add_left_comm, binderNames := [`a, `b, `c]
      allowedTactics := ["rfl", "rw", "exact", "apply", "intro", "symm"], allowedRules := impDone
      allowAtHyp := true
      unlockBanner := "Building block for simp_add"
      hint := "Rewrite ← add_assoc, add_comm a b, add_assoc, then rfl."
    },
    {
      packId := "nng4", worldId := "algorithm", id := 2, slug := "L2"
      title := "Making Life Easier: simp_add", subtitle := "Sort any sum automatically with simp_add."
      propName := ``p_alg_2, binderNames := [`a, `b, `c, `d]
      allowedTactics := ["rfl", "rw", "simp_add"], allowedRules := impDone ++ ["add_left_comm"]
      allowAtHyp := true
      unlockBanner := "Unlocked: simp_add (add_assoc + add_left_comm + add_comm)"
      hint := "Click simp_add to normalize both sides automatically."
    },
    {
      packId := "nng4", worldId := "algorithm", id := 3, slug := "L3"
      title := "The 8-Variable Sum", subtitle := "Normalize an 8-variable sum with a single simp_add block."
      propName := ``p_alg_3, binderNames := [`a, `b, `c, `d, `e, `f, `g, `h]
      allowedTactics := ["rfl", "rw", "simp_add"], allowedRules := impDone ++ ["add_left_comm"]
      allowAtHyp := true
      unlockBanner := "Automation: 1 block replaces 20 rewrites"
      hint := "Click simp_add to normalize all 8 variables in one step."
    },
    {
      packId := "nng4", worldId := "algorithm", id := 4, slug := "L4"
      title := "Pred & Injectivity", subtitle := "Prove succ a = succ b → a = b from pred_succ."
      propName := ``p_alg_4, binderNames := [`a, `b, `h]
      allowedTactics := ["rfl", "rw", "exact", "apply", "symm"], allowedRules := alg45Base ++ ["pred_succ"]
      allowAtHyp := true
      unlockBanner := "Unlocked: pred_succ (pred (succ n) = n)"
      hint := "Rewrite ← pred_succ a, rewrite h, rewrite pred_succ, then rfl."
    },
    {
      packId := "nng4", worldId := "algorithm", id := 5, slug := "L5"
      title := "is_zero & Contradiction", subtitle := "Prove succ a = 0 → False using is_zero."
      propName := ``p_alg_5, binderNames := [`a, `h]
      allowedTactics := ["rfl", "rw", "exact", "trivial", "have"], allowedRules := alg45Base ++ ["is_zero_zero", "is_zero_succ"]
      allowAtHyp := true
      unlockBanner := "Unlocked: is_zero_zero, is_zero_succ & trivial"
      hint := "Rewrite ← is_zero_succ a, rewrite h, rewrite is_zero_zero, then click trivial."
    },
    {
      packId := "nng4", worldId := "algorithm", id := 6, slug := "L6"
      title := "contrapose", subtitle := "Flip m ≠ n → succ m ≠ succ n into its contrapositive."
      propName := ``p_alg_6, ownTheoremName := some ``NNG.succ_ne_succ, binderNames := [`m, `n, `h]
      allowedTactics := ["rfl", "rw", "exact", "apply", "intro", "contrapose"], allowedRules := impDone
      allowAtHyp := true
      unlockBanner := "Unlocked: contrapose block"
      hint := "Snap contrapose at h (turns the goal into m = n and h into succ m = succ n), then apply succ_inj and exact h."
    },
    {
      packId := "nng4", worldId := "algorithm", id := 7, slug := "L7"
      title := "simp_add at h", subtitle := "Normalize a hypothesis with simp_add."
      propName := ``p_alg_7, binderNames := [`a, `b, `c, `h]
      allowedTactics := ["rfl", "rw", "exact", "simp_add"], allowedRules := impDone ++ ["add_left_comm"]
      allowAtHyp := true
      unlockBanner := "Practice: simp_add at h"
      hint := "Rewrite add_comm at h (or run simp_add), then exact h."
    },
    {
      packId := "nng4", worldId := "algorithm", id := 8, slug := "L8"
      title := "The decide Tactic", subtitle := "Let Lean's kernel evaluate 20 + 20 = 40 directly."
      propName := ``p_alg_8, binderNames := []
      allowedTactics := ["decide"], allowedRules := []
      unlockBanner := "Unlocked: decide (Algorithm World L8–L9)"
      hint := "Click the decide block."
    },
    {
      packId := "nng4", worldId := "algorithm", id := 9, slug := "L9", isBoss := true
      title := "Boss: decide 2 + 2 ≠ 5", subtitle := "Close 2 + 2 ≠ 5 directly with decide."
      propName := ``p_alg_9, binderNames := []
      allowedTactics := ["decide"], allowedRules := []
      unlockBanner := "Algorithm World Boss"
      hint := "Click decide."
    }
  ]
}

/-! ### World 7: Advanced Addition World (6 levels) -/

def advAdditionWorld : WorldSpec := {
  id := "adv_addition", title := "Advanced Addition World", shortTitle := "Adv. Addition"
  description := "Unlock the C-shaped cases block and prove addition cancellation laws."
  icon := "🧮", tier := 2, requires := ["addition", "implication"]
  levels := [
    {
      packId := "nng4", worldId := "adv_addition", id := 1, slug := "L1"
      title := "add_right_cancel", subtitle := "If a + n = b + n, then a = b."
      propName := ``p_aadd_1, ownTheoremName := some ``NNG.add_right_cancel, binderNames := [`a, `b, `n]
      allowedTactics := ["rfl", "rw", "induction", "intro", "exact", "apply", "have"], allowedRules := impDone
      allowAtHyp := true
      unlockBanner := "Combining induction + intro + succ_inj"
      hint := "Induction on n. In base: intro h, rewrite add_zero twice at h, exact h. In step: intro h, rewrite add_succ twice at h, apply hd, apply succ_inj, exact h."
    },
    {
      packId := "nng4", worldId := "adv_addition", id := 2, slug := "L2"
      title := "add_left_cancel", subtitle := "If n + a = n + b, then a = b."
      propName := ``p_aadd_2, ownTheoremName := some ``NNG.add_left_cancel, binderNames := [`a, `b, `n]
      allowedTactics := ["rfl", "rw", "intro", "exact", "apply"], allowedRules := impDone ++ ["add_right_cancel"]
      allowAtHyp := true
      unlockBanner := "Unlocked: add_right_cancel"
      hint := "Snap intro h, rewrite add_comm n a and add_comm n b at h, then apply add_right_cancel a b n and exact h."
    },
    {
      packId := "nng4", worldId := "adv_addition", id := 3, slug := "L3"
      title := "add_left_eq_self", subtitle := "If x + y = y, then x = 0."
      propName := ``p_aadd_3, ownTheoremName := some ``NNG.add_left_eq_self, binderNames := [`x, `y]
      allowedTactics := ["rfl", "rw", "intro", "exact", "apply"], allowedRules := impDone ++ ["add_right_cancel", "add_left_cancel"]
      allowAtHyp := true
      unlockBanner := "Unlocked: add_left_cancel"
      hint := "Snap intro h, apply add_right_cancel x 0 y, rewrite zero_add, then exact h."
    },
    {
      packId := "nng4", worldId := "adv_addition", id := 4, slug := "L4"
      title := "add_right_eq_self", subtitle := "If x + y = x, then y = 0."
      propName := ``p_aadd_4, ownTheoremName := some ``NNG.add_right_eq_self, binderNames := [`x, `y]
      allowedTactics := ["rfl", "rw", "intro", "exact", "apply"], allowedRules := impDone ++ ["add_right_cancel", "add_left_cancel", "add_left_eq_self"]
      allowAtHyp := true
      unlockBanner := "Unlocked: add_left_eq_self"
      hint := "Snap intro h, rewrite add_comm at h, apply add_left_eq_self y x, then exact h."
    },
    {
      packId := "nng4", worldId := "adv_addition", id := 5, slug := "L5"
      title := "add_right_eq_zero", subtitle := "Split b into 0 vs succ d with the cases C-block."
      propName := ``p_aadd_5, ownTheoremName := some ``NNG.add_right_eq_zero, binderNames := [`a, `b]
      allowedTactics := ["rfl", "rw", "cases", "intro", "exact", "apply", "contradiction"]
      allowedRules := impDone ++ ["add_right_cancel", "add_left_cancel", "add_left_eq_self", "add_right_eq_self"]
      allowAtHyp := true
      unlockBanner := "Unlocked: C-shaped cases block & contradiction"
      hint := "Start with intro h, then cases b. In case 0, rewrite add_zero at h and exact h; in case succ d, rewrite add_succ at h and close the impossible equation with cases h."
    },
    {
      packId := "nng4", worldId := "adv_addition", id := 6, slug := "L6", isBoss := true
      title := "Boss: add_left_eq_zero", subtitle := "If a + b = 0, then b = 0."
      propName := ``p_aadd_6, ownTheoremName := some ``NNG.add_left_eq_zero, binderNames := [`a, `b]
      allowedTactics := ["rfl", "rw", "cases", "intro", "exact", "apply"]
      allowedRules := impDone ++ ["add_right_cancel", "add_left_cancel", "add_left_eq_self", "add_right_eq_self", "add_right_eq_zero"]
      allowAtHyp := true
      unlockBanner := "Unlocked: add_right_eq_zero"
      hint := "Snap intro h, rewrite add_comm at h, apply add_right_eq_zero b a, then exact h."
    }
  ]
}

/-! ### World 8: ≤ World (11 levels) -/

def lessOrEqualWorld : WorldSpec := {
  id := "less_or_equal", title := "≤ World", shortTitle := "≤ World"
  description := "Unlock use, left, and right to prove order laws up to totality and le_two."
  icon := "⚖️", tier := 3, requires := ["adv_addition"]
  levels := [
    {
      packId := "nng4", worldId := "less_or_equal", id := 1, slug := "L1"
      title := "le_refl", subtitle := "Remember: x ≤ y means ∃ c, y = x + c. Provide a witness with use."
      propName := ``p_le_1, ownTheoremName := some ``NNG.le_refl, binderNames := [`x]
      allowedTactics := ["rfl", "rw", "use"], allowedRules := aaddDone
      unlockBanner := "Unlocked: use [witness] block"
      hint := "Snap use 0, rewrite add_zero, then rfl."
    },
    {
      packId := "nng4", worldId := "less_or_equal", id := 2, slug := "L2"
      title := "zero_le", subtitle := "Prove 0 ≤ x."
      propName := ``p_le_2, ownTheoremName := some ``NNG.zero_le, binderNames := [`x]
      allowedTactics := ["rfl", "rw", "use"], allowedRules := aaddDone ++ ["le_refl"]
      unlockBanner := "Unlocked: le_refl (x ≤ x)"
      hint := "Snap use x, rewrite zero_add, then rfl."
    },
    {
      packId := "nng4", worldId := "less_or_equal", id := 3, slug := "L3"
      title := "le_succ_self", subtitle := "Prove x ≤ succ x."
      propName := ``p_le_3, ownTheoremName := some ``NNG.le_succ_self, binderNames := [`x]
      allowedTactics := ["rfl", "rw", "use"], allowedRules := aaddDone ++ ["le_refl", "zero_le"]
      unlockBanner := "Unlocked: zero_le (0 ≤ x)"
      hint := "Snap use 1, rewrite succ_eq_add_one, then rfl."
    },
    {
      packId := "nng4", worldId := "less_or_equal", id := 4, slug := "L4"
      title := "le_trans", subtitle := "Unpack both ≤ assumptions with cases and combine their witnesses."
      propName := ``p_le_4, ownTheoremName := some ``NNG.le_trans, binderNames := [`x, `y, `z, `hxy, `hyz]
      allowedTactics := ["rfl", "rw", "use", "cases"], allowedRules := aaddDone ++ ["le_refl", "zero_le", "le_succ_self"]
      allowAtHyp := true
      unlockBanner := "Unlocked: le_succ_self & flat cases unpack on ≤"
      hint := "Snap cases hxy (gives c, hc) and cases hyz (gives c1, hc1), then use c + c1, rewrite hc1, hc, add_assoc, and rfl."
    },
    {
      packId := "nng4", worldId := "less_or_equal", id := 5, slug := "L5"
      title := "le_zero", subtitle := "If x ≤ 0, then x = 0."
      propName := ``p_le_5, ownTheoremName := some ``NNG.le_zero, binderNames := [`x, `hx]
      allowedTactics := ["rfl", "rw", "use", "cases", "symm", "apply", "exact"], allowedRules := aaddDone ++ ["le_refl", "zero_le", "le_succ_self", "le_trans"]
      allowAtHyp := true
      unlockBanner := "Unlocked: le_trans"
      hint := "Snap cases hx, symm at hc, apply add_right_eq_zero x c, then exact hc."
    },
    {
      packId := "nng4", worldId := "less_or_equal", id := 6, slug := "L6"
      title := "le_antisymm", subtitle := "If x ≤ y and y ≤ x, then x = y."
      propName := ``p_le_6, ownTheoremName := some ``NNG.le_antisymm, binderNames := [`x, `y, `hxy, `hyx]
      allowedTactics := ["rfl", "rw", "use", "cases", "symm", "have", "apply", "exact"]
      allowedRules := aaddDone ++ ["le_refl", "zero_le", "le_succ_self", "le_trans", "le_zero"]
      allowAtHyp := true
      unlockBanner := "Unlocked: le_zero"
      hint := "Unpack hxy and hyx, substitute y into hc1, reassociate, flip with symm at hc1, get c + c1 = 0 via add_right_eq_self, then c = 0 via add_right_eq_zero."
    },
    {
      packId := "nng4", worldId := "less_or_equal", id := 7, slug := "L7"
      title := "Dealing with Or (∨)", subtitle := "Unlock left and right to prove either side of P ∨ Q."
      propName := ``p_le_7, binderNames := [`x, `y, `h]
      allowedTactics := ["rfl", "cases", "left", "right", "exact"], allowedRules := aaddDone
      unlockBanner := "Unlocked: left & right branch blocks"
      hint := "Snap cases h: in the left branch snap right and exact h1; in the right branch snap left and exact h2."
    },
    {
      packId := "nng4", worldId := "less_or_equal", id := 8, slug := "L8"
      title := "le_total", subtitle := "For any two natural numbers, either x ≤ y or y ≤ x."
      propName := ``p_le_8, ownTheoremName := some ``NNG.le_total, binderNames := [`x, `y]
      allowedTactics := ["rfl", "rw", "induction", "cases", "use", "left", "right", "exact", "apply", "have"]
      allowedRules := aaddDone ++ ["le_refl", "zero_le", "le_succ_self", "le_trans", "le_zero", "le_antisymm"]
      allowAtHyp := true
      unlockBanner := "Unlocked: le_antisymm"
      hint := "Induction on y. Base: right, exact zero_le x. Step: cases hd; on x ≤ d chain le_trans with le_succ_self; on d ≤ x unpack h2 and split its witness with cases."
    },
    {
      packId := "nng4", worldId := "less_or_equal", id := 9, slug := "L9"
      title := "succ_le_succ", subtitle := "If succ x ≤ succ y, then x ≤ y."
      propName := ``p_le_9, ownTheoremName := some ``NNG.succ_le_succ, binderNames := [`x, `y, `hx]
      allowedTactics := ["rfl", "rw", "cases", "use", "exact", "apply"]
      allowedRules := aaddDone ++ ["le_refl", "zero_le", "le_succ_self", "le_trans", "le_zero", "le_antisymm", "le_total"]
      allowAtHyp := true
      unlockBanner := "Unlocked: le_total"
      hint := "Snap cases hx, use c, rewrite succ_add at hc, apply succ_inj, then exact hc."
    },
    {
      packId := "nng4", worldId := "less_or_equal", id := 10, slug := "L10"
      title := "le_one", subtitle := "If x ≤ 1, then x = 0 or x = 1."
      propName := ``p_le_10, ownTheoremName := some ``NNG.le_one, binderNames := [`x, `hx]
      allowedTactics := ["rfl", "rw", "cases", "left", "right", "exact", "apply", "have"]
      allowedRules := aaddDone ++ ["le_refl", "zero_le", "le_succ_self", "le_trans", "le_zero", "le_antisymm", "le_total", "succ_le_succ"]
      allowAtHyp := true
      unlockBanner := "Unlocked: succ_le_succ"
      hint := "Split x with cases x. Case 0: left, rfl. Case succ d: right, rewrite one_eq_succ_zero at hx, then derive d = 0 with succ_le_succ and le_zero."
    },
    {
      packId := "nng4", worldId := "less_or_equal", id := 11, slug := "L11", isBoss := true
      title := "Boss: le_two", subtitle := "If x ≤ 2, then x = 0, x = 1, or x = 2."
      propName := ``p_le_11, ownTheoremName := some ``NNG.le_two, binderNames := [`x, `hx]
      allowedTactics := ["rfl", "rw", "cases", "left", "right", "exact", "apply", "have"]
      allowedRules := aaddDone ++ ["le_refl", "zero_le", "le_succ_self", "le_trans", "le_zero", "le_antisymm", "le_total", "succ_le_succ", "le_one"]
      allowAtHyp := true
      unlockBanner := "Unlocked: le_one"
      hint := "Split x with cases x. For 0, choose left and rfl. For succ d, choose right, rewrite two_eq_succ_one at hx, build have hd := succ_le_succ d 1 hx and have ho := le_one d hd, then split ho with cases ho."
    }
  ]
}

/-! ### World 9: Advanced Multiplication World (10 levels) -/

def advMultiplicationWorld : WorldSpec := {
  id := "adv_multiplication", title := "Advanced Multiplication World", shortTitle := "Adv. Mult"
  description := "Prove the zero-product property and multiplicative cancellation."
  icon := "🏔️", tier := 4, requires := ["multiplication", "less_or_equal"]
  levels := [
    {
      packId := "nng4", worldId := "adv_multiplication", id := 1, slug := "L1"
      title := "mul_le_mul_right", subtitle := "Multiplying preserves ≤ on the right."
      propName := ``p_amul_1, ownTheoremName := some ``NNG.mul_le_mul_right, binderNames := [`a, `b, `t, `h]
      allowedTactics := ["rfl", "rw", "cases", "use"], allowedRules := amulBase
      allowAtHyp := true
      unlockBanner := "Combining Multiplication + ≤ World"
      hint := "Snap cases h, use c * t, rewrite hc and add_mul, then rfl."
    },
    {
      packId := "nng4", worldId := "adv_multiplication", id := 2, slug := "L2"
      title := "mul_left_ne_zero", subtitle := "If a * b ≠ 0, then b ≠ 0."
      propName := ``p_amul_2, ownTheoremName := some ``NNG.mul_left_ne_zero, binderNames := [`a, `b, `h]
      allowedTactics := ["rfl", "rw", "intro", "apply", "exact", "contrapose"], allowedRules := amulBase ++ ["mul_le_mul_right"]
      allowAtHyp := true
      unlockBanner := "Unlocked: mul_le_mul_right"
      hint := "Snap intro hb, rewrite hb and mul_zero at h, apply h, then rfl (or start with contrapose at h)."
    },
    {
      packId := "nng4", worldId := "adv_multiplication", id := 3, slug := "L3"
      title := "eq_succ_of_ne_zero", subtitle := "Every nonzero natural number is succ n for some n."
      propName := ``p_amul_3, ownTheoremName := some ``NNG.eq_succ_of_ne_zero, binderNames := [`a, `ha]
      allowedTactics := ["rfl", "rw", "cases", "use", "exact", "apply", "contradiction"]
      allowedRules := amulBase ++ ["mul_le_mul_right", "mul_left_ne_zero"]
      allowAtHyp := true
      unlockBanner := "Unlocked: mul_left_ne_zero"
      hint := "Split a with cases a: case 0 contradicts ha (snap contradiction); case succ d closes with use d and rfl."
    },
    {
      packId := "nng4", worldId := "adv_multiplication", id := 4, slug := "L4"
      title := "one_le_of_ne_zero", subtitle := "Every nonzero natural number is ≥ 1."
      propName := ``p_amul_4, ownTheoremName := some ``NNG.one_le_of_ne_zero, binderNames := [`a, `ha]
      allowedTactics := ["rfl", "rw", "cases", "use", "have"]
      allowedRules := amulBase ++ ["mul_le_mul_right", "mul_left_ne_zero", "eq_succ_of_ne_zero"]
      allowAtHyp := true
      unlockBanner := "Unlocked: eq_succ_of_ne_zero"
      hint := "Build have hs := eq_succ_of_ne_zero a ha, unpack with cases hs, snap use c, rewrite hc, succ_eq_add_one, add_comm, then rfl."
    },
    {
      packId := "nng4", worldId := "adv_multiplication", id := 5, slug := "L5"
      title := "le_mul_right", subtitle := "If a * b ≠ 0, then a ≤ a * b."
      propName := ``p_amul_5, ownTheoremName := some ``NNG.le_mul_right, binderNames := [`a, `b, `h]
      allowedTactics := ["rfl", "rw", "have", "exact", "apply"]
      allowedRules := amulBase ++ ["mul_le_mul_right", "mul_left_ne_zero", "eq_succ_of_ne_zero", "one_le_of_ne_zero"]
      allowAtHyp := true
      unlockBanner := "Unlocked: one_le_of_ne_zero"
      hint := "Derive hb := mul_left_ne_zero a b h, h1 := one_le_of_ne_zero b hb, hm := mul_le_mul_right 1 b a h1, rewrite one_mul and mul_comm b a at hm, then exact hm."
    },
    {
      packId := "nng4", worldId := "adv_multiplication", id := 6, slug := "L6"
      title := "mul_right_eq_one", subtitle := "If x * y = 1, then x = 1."
      propName := ``p_amul_6, ownTheoremName := some ``NNG.mul_right_eq_one, binderNames := [`x, `y, `h]
      allowedTactics := ["rfl", "rw", "cases", "have", "exact", "apply", "contradiction"]
      allowedRules := amulBase ++ ["mul_le_mul_right", "mul_left_ne_zero", "eq_succ_of_ne_zero", "one_le_of_ne_zero", "le_mul_right"]
      allowAtHyp := true
      unlockBanner := "Unlocked: le_mul_right"
      hint := "Build have hne := one_ne_zero and rewrite ← h at hne so hne : x * y ≠ 0. Then derive hle := le_mul_right x y hne, rewrite h at hle, split ho := le_one x hle with cases ho, and refute x = 0 via zero_mul and zero_ne_one."
    },
    {
      packId := "nng4", worldId := "adv_multiplication", id := 7, slug := "L7"
      title := "mul_ne_zero", subtitle := "The product of two nonzero numbers is nonzero."
      propName := ``p_amul_7, ownTheoremName := some ``NNG.mul_ne_zero, binderNames := [`a, `b, `ha, `hb]
      allowedTactics := ["rfl", "rw", "cases", "have", "exact", "apply"]
      allowedRules := amulBase ++ ["mul_le_mul_right", "mul_left_ne_zero", "eq_succ_of_ne_zero", "one_le_of_ne_zero", "le_mul_right", "mul_right_eq_one"]
      allowAtHyp := true
      unlockBanner := "Unlocked: mul_right_eq_one"
      hint := "Call eq_succ_of_ne_zero on a and b, unpack both, rewrite mul_succ and add_succ, then close with succ_ne_zero."
    },
    {
      packId := "nng4", worldId := "adv_multiplication", id := 8, slug := "L8"
      title := "mul_eq_zero", subtitle := "Zero-product property: a * b = 0 → a = 0 ∨ b = 0."
      propName := ``p_amul_8, ownTheoremName := some ``NNG.mul_eq_zero, binderNames := [`a, `b, `h]
      allowedTactics := ["rfl", "rw", "cases", "left", "right", "exact", "apply", "contradiction"]
      allowedRules := amulBase ++ ["mul_le_mul_right", "mul_left_ne_zero", "eq_succ_of_ne_zero", "one_le_of_ne_zero", "le_mul_right", "mul_right_eq_one", "mul_ne_zero"]
      allowAtHyp := true
      unlockBanner := "Unlocked: mul_ne_zero"
      hint := "Snap cases a, then inside succ d snap cases b. In succ d * succ d1 = 0, rewrite mul_succ and add_succ at h, then cases h."
    },
    {
      packId := "nng4", worldId := "adv_multiplication", id := 9, slug := "L9", isBoss := true
      title := "Boss: mul_left_cancel", subtitle := "If a ≠ 0 and a * b = a * c, then b = c."
      propName := ``p_amul_9, ownTheoremName := some ``NNG.mul_left_cancel, binderNames := [`a, `b, `ha]
      allowedTactics := ["rfl", "rw", "induction", "cases", "intro", "symm", "have", "exact", "apply", "contradiction"]
      allowedRules := amulBase ++ ["mul_le_mul_right", "mul_left_ne_zero", "eq_succ_of_ne_zero", "one_le_of_ne_zero", "le_mul_right", "mul_right_eq_one", "mul_ne_zero", "mul_eq_zero"]
      allowAtHyp := true
      unlockBanner := "Unlocked: mul_eq_zero"
      hint := "Notice c is still quantified. Induct on b first, then snap intro c and intro h inside each branch, and combine mul_eq_zero with add_right_cancel."
    },
    {
      packId := "nng4", worldId := "adv_multiplication", id := 10, slug := "L10"
      title := "mul_right_eq_self", subtitle := "If a ≠ 0 and a * b = a, then b = 1."
      propName := ``p_amul_10, ownTheoremName := some ``NNG.mul_right_eq_self, binderNames := [`a, `b, `ha, `h]
      allowedTactics := ["rfl", "rw", "apply", "exact"]
      allowedRules := amulBase ++ ["mul_le_mul_right", "mul_left_ne_zero", "eq_succ_of_ne_zero", "one_le_of_ne_zero", "le_mul_right", "mul_right_eq_one", "mul_ne_zero", "mul_eq_zero", "mul_left_cancel"]
      allowAtHyp := true
      unlockBanner := "Unlocked: mul_left_cancel"
      hint := "Snap apply mul_left_cancel a b ha 1, rewrite mul_one, then exact h."
    }
  ]
}

def nng4Pack : GamePack := {
  id := "nng4"
  title := "Natural Number Game 4"
  subtitle := "Peano arithmetic from addition and powers to inequalities."
  openNamespaces := [`NNG]
  operators := ["succ", "+", "*", "^", "pred", "is_zero"]
  operatorSpecs := [
    { symbol := "succ", constName := ``NNG.succ, arity := 1, notationKind := .fnApp },
    { symbol := "pred", constName := ``NNG.pred, arity := 1, notationKind := .fnApp },
    { symbol := "is_zero", constName := ``NNG.is_zero, arity := 1, notationKind := .fnApp },
    { symbol := "+", constName := ``HAdd.hAdd, arity := 2, notationKind := .binaryInfix },
    { symbol := "*", constName := ``HMul.hMul, arity := 2, notationKind := .binaryInfix },
    { symbol := "^", constName := ``HPow.hPow, arity := 2, notationKind := .binaryInfix }
  ]
  hintObjectLabel := "natural number (ℕ)"
  rules := nngRules
  worlds := [
    tutorialWorld,
    additionWorld,
    multiplicationWorld,
    implicationWorld,
    algorithmWorld,
    advAdditionWorld,
    powerWorld,
    lessOrEqualWorld,
    advMultiplicationWorld
  ]
}

end ProofScratch.Packs.NNG4
