/-
  ProofScratch.NNGTheorems
  Complete library of kernel-proved NNG4 theorems across all 9 worlds (0 axioms, 0 sorry, 0 @[simp]).
  Used strictly as unlockable rule chips for later levels/worlds via per-level allowlists.
-/
import ProofScratch.MyNat

namespace NNG

/-! ### Tutorial World (L7) -/

theorem succ_eq_add_one (n : ℕ) : succ n = n + 1 := by
  rewrite [one_eq_succ_zero, add_succ, add_zero]
  rfl

/-! ### Addition World (L1–L5) -/

theorem zero_add (n : ℕ) : 0 + n = n := by
  induction n with
  | zero => rewrite [add_zero]; rfl
  | succ d hd => rewrite [add_succ, hd]; rfl

theorem succ_add (a b : ℕ) : succ a + b = succ (a + b) := by
  induction b with
  | zero => rewrite [add_zero, add_zero]; rfl
  | succ d hd => rewrite [add_succ, add_succ, hd]; rfl

theorem add_comm (a b : ℕ) : a + b = b + a := by
  induction b with
  | zero => rewrite [add_zero, zero_add]; rfl
  | succ d hd => rewrite [add_succ, succ_add, hd]; rfl

theorem add_assoc (a b c : ℕ) : a + b + c = a + (b + c) := by
  induction c with
  | zero => rewrite [add_zero, add_zero]; rfl
  | succ d hd => rewrite [add_succ, add_succ, add_succ, hd]; rfl

theorem add_right_comm (a b c : ℕ) : a + b + c = a + c + b := by
  rewrite [add_assoc, add_comm b c, ← add_assoc]
  rfl

/-! ### Multiplication World (L1–L9) -/

theorem mul_one (m : ℕ) : m * 1 = m := by
  rewrite [one_eq_succ_zero, mul_succ, mul_zero, zero_add]
  rfl

theorem zero_mul (m : ℕ) : 0 * m = 0 := by
  induction m with
  | zero => rewrite [mul_zero]; rfl
  | succ d hd => rewrite [mul_succ, hd, add_zero]; rfl

theorem succ_mul (a b : ℕ) : succ a * b = a * b + b := by
  induction b with
  | zero => rewrite [mul_zero, mul_zero, add_zero]; rfl
  | succ d hd =>
    rewrite [mul_succ, mul_succ, hd, add_succ, add_succ, add_right_comm]
    rfl

theorem mul_comm (a b : ℕ) : a * b = b * a := by
  induction b with
  | zero => rewrite [mul_zero, zero_mul]; rfl
  | succ d hd => rewrite [mul_succ, succ_mul, hd]; rfl

theorem one_mul (m : ℕ) : 1 * m = m := by
  rewrite [mul_comm, mul_one]
  rfl

theorem two_mul (m : ℕ) : 2 * m = m + m := by
  rewrite [two_eq_succ_one, succ_mul, one_mul]
  rfl

theorem mul_add (a b c : ℕ) : a * (b + c) = a * b + a * c := by
  induction c with
  | zero => rewrite [add_zero, mul_zero, add_zero]; rfl
  | succ d hd => rewrite [add_succ, mul_succ, mul_succ, hd, add_assoc]; rfl

theorem add_mul (a b c : ℕ) : (a + b) * c = a * c + b * c := by
  rewrite [mul_comm, mul_add, mul_comm c a, mul_comm c b]
  rfl

theorem mul_assoc (a b c : ℕ) : a * b * c = a * (b * c) := by
  induction c with
  | zero => rewrite [mul_zero, mul_zero, mul_zero]; rfl
  | succ d hd => rewrite [mul_succ, mul_succ, mul_add, hd]; rfl

/-! ### Power World (L1–L9) -/

theorem zero_pow_zero : (0 : ℕ) ^ (0 : ℕ) = 1 := by
  rewrite [pow_zero]
  rfl

theorem zero_pow_succ (m : ℕ) : (0 : ℕ) ^ (succ m) = 0 := by
  rewrite [pow_succ, mul_zero]
  rfl

theorem pow_one (a : ℕ) : a ^ (1 : ℕ) = a := by
  rewrite [one_eq_succ_zero, pow_succ, pow_zero, one_mul]
  rfl

theorem one_pow (m : ℕ) : (1 : ℕ) ^ m = 1 := by
  induction m with
  | zero => rewrite [pow_zero]; rfl
  | succ d hd => rewrite [pow_succ, hd, mul_one]; rfl

theorem pow_two (a : ℕ) : a ^ (2 : ℕ) = a * a := by
  rewrite [two_eq_succ_one, pow_succ, pow_one]
  rfl

theorem pow_add (a m n : ℕ) : a ^ (m + n) = a ^ m * a ^ n := by
  induction n with
  | zero => rewrite [add_zero, pow_zero, mul_one]; rfl
  | succ d hd => rewrite [add_succ, pow_succ, pow_succ, hd, mul_assoc]; rfl

theorem mul_pow (a b n : ℕ) : (a * b) ^ n = a ^ n * b ^ n := by
  induction n with
  | zero => rewrite [pow_zero, pow_zero, pow_zero, mul_one]; rfl
  | succ d hd =>
    rewrite [pow_succ, pow_succ, pow_succ, hd]
    rewrite [mul_assoc, ← mul_assoc (b ^ d) a b, mul_comm (b ^ d) a, mul_assoc, ← mul_assoc]
    rfl

theorem pow_mul (a m n : ℕ) : (a ^ m) ^ n = a ^ (m * n) := by
  induction n with
  | zero => rewrite [pow_zero, mul_zero, pow_zero]; rfl
  | succ d hd => rewrite [pow_succ, mul_succ, pow_add, hd]; rfl

theorem add_sq (a b : ℕ) : (a + b) ^ (2 : ℕ) = a ^ (2 : ℕ) + b ^ (2 : ℕ) + 2 * a * b := by
  rewrite [pow_two, pow_two, pow_two, add_mul, mul_add, mul_add, mul_comm b a]
  rewrite [add_assoc (a * a) (a * b), ← add_assoc (a * b) (a * b), add_comm (a * b + a * b)]
  rewrite [← add_assoc, ← two_mul, ← mul_assoc]
  rfl

/-! ### Implication & Algorithm World Helpers -/

theorem zero_ne_one : (0 : ℕ) ≠ 1 := by
  intro h
  rewrite [one_eq_succ_zero] at h
  exact zero_ne_succ 0 h

theorem one_ne_zero : (1 : ℕ) ≠ 0 := by
  exact Ne.symm zero_ne_one

theorem add_left_comm (a b c : ℕ) : a + (b + c) = b + (a + c) := by
  rewrite [← add_assoc, add_comm a b, add_assoc]
  rfl

theorem succ_ne_succ (m n : ℕ) (h : m ≠ n) : succ m ≠ succ n := by
  intro hs
  exact h (succ_inj hs)

/-! ### Advanced Addition World (L1–L6) -/

theorem add_right_cancel (a b n : ℕ) (h : a + n = b + n) : a = b := by
  induction n with
  | zero =>
    rewrite [add_zero, add_zero] at h
    exact h
  | succ d hd =>
    rewrite [add_succ, add_succ] at h
    exact hd (succ_inj h)

theorem add_left_cancel (a b n : ℕ) (h : n + a = n + b) : a = b := by
  rewrite [add_comm n a, add_comm n b] at h
  exact add_right_cancel a b n h

theorem add_left_eq_self (x y : ℕ) (h : x + y = y) : x = 0 := by
  exact add_right_cancel x 0 y (by rewrite [zero_add]; exact h)

theorem add_right_eq_self (x y : ℕ) (h : x + y = x) : y = 0 := by
  rewrite [add_comm] at h
  exact add_left_eq_self y x h

theorem add_right_eq_zero (a b : ℕ) (h : a + b = 0) : a = 0 := by
  cases b with
  | zero =>
    rewrite [add_zero] at h
    exact h
  | succ d =>
    rewrite [add_succ] at h
    exfalso
    exact succ_ne_zero (a + d) h

theorem add_left_eq_zero (a b : ℕ) (h : a + b = 0) : b = 0 := by
  rewrite [add_comm] at h
  exact add_right_eq_zero b a h

/-! ### ≤ World (L1–L11) -/

theorem le_refl (x : ℕ) : x ≤ x := by
  refine ⟨0, ?_⟩
  rewrite [add_zero]
  rfl

theorem zero_le (x : ℕ) : 0 ≤ x := by
  refine ⟨x, ?_⟩
  rewrite [zero_add]
  rfl

theorem le_succ_self (x : ℕ) : x ≤ succ x := by
  refine ⟨1, ?_⟩
  rewrite [succ_eq_add_one]
  rfl

theorem le_trans (x y z : ℕ) (hxy : x ≤ y) (hyz : y ≤ z) : x ≤ z := by
  cases hxy with
  | intro a ha =>
    cases hyz with
    | intro b hb =>
      refine ⟨a + b, ?_⟩
      rewrite [hb, ha, add_assoc]
      rfl

theorem le_zero (x : ℕ) (hx : x ≤ 0) : x = 0 := by
  cases hx with
  | intro a ha =>
    have h2 := Eq.symm ha
    exact add_right_eq_zero x a h2

theorem le_antisymm (x y : ℕ) (hxy : x ≤ y) (hyx : y ≤ x) : x = y := by
  cases hxy with
  | intro a ha =>
    cases hyx with
    | intro b hb =>
      rewrite [ha] at hb
      rewrite [add_assoc] at hb
      have h0 := add_right_eq_self x (a + b) (Eq.symm hb)
      have ha0 := add_right_eq_zero a b h0
      rewrite [ha, ha0, add_zero]
      rfl

theorem le_total (x y : ℕ) : x ≤ y ∨ y ≤ x := by
  induction y with
  | zero =>
    apply Or.inr
    exact zero_le x
  | succ d hd =>
    cases hd with
    | inl h1 =>
      apply Or.inl
      exact le_trans x d (succ d) h1 (le_succ_self d)
    | inr h2 =>
      cases h2 with
      | intro e he =>
        cases e with
        | zero =>
          apply Or.inl
          rewrite [add_zero] at he
          rewrite [he]
          exact le_succ_self d
        | succ f =>
          apply Or.inr
          refine ⟨f, ?_⟩
          rewrite [he, add_succ, succ_add]
          rfl

theorem succ_le_succ (x y : ℕ) (hx : succ x ≤ succ y) : x ≤ y := by
  cases hx with
  | intro d hd =>
    refine ⟨d, ?_⟩
    rewrite [succ_add] at hd
    exact succ_inj hd

theorem le_one (x : ℕ) (hx : x ≤ 1) : x = 0 ∨ x = 1 := by
  cases x with
  | zero => apply Or.inl; rfl
  | succ y =>
    apply Or.inr
    rewrite [one_eq_succ_zero] at hx
    have hy := succ_le_succ y 0 hx
    have hy0 := le_zero y hy
    rewrite [hy0, one_eq_succ_zero]
    rfl

theorem le_two (x : ℕ) (hx : x ≤ 2) : x = 0 ∨ x = 1 ∨ x = 2 := by
  cases x with
  | zero => apply Or.inl; rfl
  | succ y =>
    apply Or.inr
    rewrite [two_eq_succ_one] at hx
    have hy := succ_le_succ y 1 hx
    cases le_one y hy with
    | inl h0 =>
      apply Or.inl
      rewrite [h0, one_eq_succ_zero]
      rfl
    | inr h1 =>
      apply Or.inr
      rewrite [h1, two_eq_succ_one]
      rfl

/-! ### Advanced Multiplication World (L1–L10) -/

theorem mul_le_mul_right (a b t : ℕ) (h : a ≤ b) : a * t ≤ b * t := by
  cases h with
  | intro d hd =>
    refine ⟨d * t, ?_⟩
    rewrite [hd, add_mul]
    rfl

theorem mul_left_ne_zero (a b : ℕ) (h : a * b ≠ 0) : b ≠ 0 := by
  intro hb
  rewrite [hb, mul_zero] at h
  exact h rfl

theorem eq_succ_of_ne_zero (a : ℕ) (ha : a ≠ 0) : ∃ n, a = succ n := by
  cases a with
  | zero =>
    exfalso
    exact ha rfl
  | succ d =>
    refine ⟨d, ?_⟩
    rfl

theorem one_le_of_ne_zero (a : ℕ) (ha : a ≠ 0) : 1 ≤ a := by
  cases eq_succ_of_ne_zero a ha with
  | intro d hd =>
    refine ⟨d, ?_⟩
    rewrite [hd, succ_eq_add_one, add_comm]
    rfl

theorem le_mul_right (a b : ℕ) (h : a * b ≠ 0) : a ≤ a * b := by
  have hb := mul_left_ne_zero a b h
  have h1 := one_le_of_ne_zero b hb
  have hm := mul_le_mul_right 1 b a h1
  rewrite [one_mul, mul_comm b a] at hm
  exact hm

theorem mul_right_eq_one (x y : ℕ) (h : x * y = 1) : x = 1 := by
  have hne : x * y ≠ 0 := by
    rewrite [h]
    exact one_ne_zero
  have hle := le_mul_right x y hne
  rewrite [h] at hle
  cases le_one x hle with
  | inl hx0 =>
    rewrite [hx0, zero_mul] at h
    exfalso
    exact zero_ne_one h
  | inr hx1 => exact hx1

theorem mul_ne_zero (a b : ℕ) (ha : a ≠ 0) (hb : b ≠ 0) : a * b ≠ 0 := by
  cases eq_succ_of_ne_zero a ha with
  | intro c hc =>
    cases eq_succ_of_ne_zero b hb with
    | intro d hd =>
      rewrite [hc, hd, mul_succ, add_succ]
      exact succ_ne_zero (succ c * d + c)

theorem mul_eq_zero (a b : ℕ) (h : a * b = 0) : a = 0 ∨ b = 0 := by
  cases a with
  | zero => apply Or.inl; rfl
  | succ c =>
    cases b with
    | zero => apply Or.inr; rfl
    | succ d =>
      rewrite [mul_succ, add_succ] at h
      exfalso
      exact succ_ne_zero (succ c * d + c) h

theorem mul_left_cancel (a b : ℕ) (ha : a ≠ 0) : ∀ c : ℕ, a * b = a * c → b = c := by
  induction b with
  | zero =>
    intro c h
    rewrite [mul_zero] at h
    have hc := mul_eq_zero a c (Eq.symm h)
    cases hc with
    | inl ha0 => exfalso; exact ha ha0
    | inr hc0 => rewrite [hc0]; rfl
  | succ d hd =>
    intro c h
    cases c with
    | zero =>
      rewrite [mul_zero] at h
      have h0 := mul_eq_zero a (succ d) h
      cases h0 with
      | inl ha0 => exfalso; exact ha ha0
      | inr hs0 => exfalso; exact succ_ne_zero d hs0
    | succ e =>
      rewrite [mul_succ, mul_succ] at h
      have hde := add_right_cancel (a * d) (a * e) a h
      have h2 := hd e hde
      rewrite [h2]
      rfl

theorem mul_right_eq_self (a b : ℕ) (ha : a ≠ 0) (h : a * b = a) : b = 1 := by
  have h2 : a * b = a * 1 := by
    rewrite [mul_one]
    exact h
  exact mul_left_cancel a b ha 1 h2

end NNG
