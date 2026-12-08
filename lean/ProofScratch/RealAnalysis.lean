/-
  ProofScratch.RealAnalysis
  Self-contained, zero-Mathlib pedagogical ordered metric-group interface for Real Analysis
  (ordered additive group with absolute value, halving, and ε-N sequence limits `Tendsto`).
  Note: To avoid a multi-gigabyte Mathlib dependency while keeping cold builds under ~25s,
  `RealField` packages the standard metric/order identities (without requiring ring
  multiplication or division) as a lightweight typeclass interface — backed by a genuine
  non-trivial Dyadic rational (`m / 2^k`, `0 < 1`) consistency witness below — so students
  focus on formal ε-N quantifier proofs, Limit Laws, Squeeze Theorem, and Uniqueness of Limits.
  Powers Game Pack 5: Real Analysis — 3 Worlds, 14 Kernel-Verified Levels!
-/

namespace RealAnal

class RealField (R : Type) where
  rzero : R
  radd : R → R → R
  rsub : R → R → R
  rneg : R → R
  rle : R → R → Prop
  rlt : R → R → Prop
  rabs : R → R
  rhalf : R → R
  -- Order & metric axioms
  rle_refl : ∀ x : R, rle x x
  rle_trans : ∀ {x y z : R}, rle x y → rle y z → rle x z
  rle_antisymm : ∀ {x y : R}, rle x y → rle y x → x = y
  rlt_of_le_of_lt : ∀ {x y z : R}, rle x y → rlt y z → rlt x z
  rlt_trans : ∀ {x y z : R}, rlt x y → rlt y z → rlt x z
  radd_le_add : ∀ {a b c d : R}, rle a b → rle c d → rle (radd a c) (radd b d)
  radd_lt_add : ∀ {a b c d : R}, rlt a b → rlt c d → rlt (radd a c) (radd b d)
  -- Arithmetic & abs identities
  rsub_self : ∀ x : R, rsub x x = rzero
  rabs_zero : rabs rzero = rzero
  rabs_neg : ∀ x : R, rabs (rneg x) = rabs x
  rabs_sub_comm : ∀ x y : R, rabs (rsub x y) = rabs (rsub y x)
  rabs_add_le : ∀ x y : R, rle (rabs (radd x y)) (radd (rabs x) (rabs y))
  rsub_add_cancel_eq : ∀ a b c : R, rsub (radd a c) (radd b c) = rsub a b
  rsub_zero : ∀ x : R, rsub x rzero = x
  rneg_sub_neg : ∀ x y : R, rsub (rneg x) (rneg y) = rneg (rsub x y)
  rsub_add_sub : ∀ a b L M : R, rsub (radd a b) (radd L M) = radd (rsub a L) (rsub b M)
  rsub_tri_eq : ∀ x y z : R, rsub x z = radd (rsub x y) (rsub y z)
  rhalf_pos : ∀ {ε : R}, rlt rzero ε → rlt rzero (rhalf ε)
  rhalf_add_half : ∀ ε : R, radd (rhalf ε) (rhalf ε) = ε
  rabs_le_of_squeeze : ∀ {a b c L ε : R}, rle a b → rle b c → rlt (rabs (rsub a L)) ε → rlt (rabs (rsub c L)) ε → rlt (rabs (rsub b L)) ε
  req_of_forall_abs_sub_lt : ∀ {L M : R}, (∀ ε : R, rlt rzero ε → rlt (rabs (rsub L M)) ε) → L = M

instance {R : Type} [RealField R] : OfNat R 0 := ⟨RealField.rzero⟩
instance {R : Type} [RealField R] : Add R := ⟨RealField.radd⟩
instance {R : Type} [RealField R] : Sub R := ⟨RealField.rsub⟩
instance {R : Type} [RealField R] : Neg R := ⟨RealField.rneg⟩
instance {R : Type} [RealField R] : LE R := ⟨RealField.rle⟩
instance {R : Type} [RealField R] : LT R := ⟨RealField.rlt⟩

def rabs {R : Type} [RealField R] (x : R) : R := RealField.rabs x
def rhalf {R : Type} [RealField R] (x : R) : R := RealField.rhalf x

/-- Standard ε-N definition of sequence convergence: a_n → L. -/
def Tendsto {R : Type} [RealField R] (a : Nat → R) (L : R) : Prop :=
  ∀ ε : R, (0 : R) < ε → ∃ N : Nat, ∀ n : Nat, N ≤ n → rabs (a n - L) < ε

/-! ### Clean Real Analysis Axiom Wrappers -/

theorem rle_refl {R : Type} [RealField R] (x : R) : x ≤ x := RealField.rle_refl x
theorem rle_trans {R : Type} [RealField R] {x y z : R} (h1 : x ≤ y) (h2 : y ≤ z) : x ≤ z := RealField.rle_trans h1 h2
theorem rle_antisymm {R : Type} [RealField R] {x y : R} (h1 : x ≤ y) (h2 : y ≤ x) : x = y := RealField.rle_antisymm h1 h2
theorem rlt_of_le_of_lt {R : Type} [RealField R] {x y z : R} (h1 : x ≤ y) (h2 : y < z) : x < z := RealField.rlt_of_le_of_lt h1 h2
theorem radd_le_add {R : Type} [RealField R] {a b c d : R} (h1 : a ≤ b) (h2 : c ≤ d) : a + c ≤ b + d := RealField.radd_le_add h1 h2
theorem radd_lt_add {R : Type} [RealField R] {a b c d : R} (h1 : a < b) (h2 : c < d) : a + c < b + d := RealField.radd_lt_add h1 h2

theorem rsub_self {R : Type} [RealField R] (x : R) : x - x = (0 : R) := RealField.rsub_self x
theorem rabs_zero {R : Type} [RealField R] : rabs (0 : R) = (0 : R) := RealField.rabs_zero
theorem rabs_neg {R : Type} [RealField R] (x : R) : rabs (-x) = rabs x := RealField.rabs_neg x
theorem rabs_sub_comm {R : Type} [RealField R] (x y : R) : rabs (x - y) = rabs (y - x) := RealField.rabs_sub_comm x y
theorem rabs_add_le {R : Type} [RealField R] (x y : R) : rabs (x + y) ≤ rabs x + rabs y := RealField.rabs_add_le x y
theorem rsub_add_cancel_eq {R : Type} [RealField R] (a b c : R) : (a + c) - (b + c) = a - b := RealField.rsub_add_cancel_eq a b c
theorem rsub_zero {R : Type} [RealField R] (x : R) : x - (0 : R) = x := RealField.rsub_zero x
theorem rneg_sub_neg {R : Type} [RealField R] (x y : R) : (-x) - (-y) = -(x - y) := RealField.rneg_sub_neg x y
theorem rsub_add_sub {R : Type} [RealField R] (a b L M : R) : (a + b) - (L + M) = (a - L) + (b - M) := RealField.rsub_add_sub a b L M
theorem rsub_tri_eq {R : Type} [RealField R] (x y z : R) : x - z = (x - y) + (y - z) := RealField.rsub_tri_eq x y z
theorem rhalf_pos {R : Type} [RealField R] {ε : R} (h : (0 : R) < ε) : (0 : R) < rhalf ε := RealField.rhalf_pos h
theorem rhalf_add_half {R : Type} [RealField R] (ε : R) : rhalf ε + rhalf ε = ε := RealField.rhalf_add_half ε
theorem rabs_le_of_squeeze {R : Type} [RealField R] {a b c L ε : R}
    (h1 : a ≤ b) (h2 : b ≤ c) (ha : rabs (a - L) < ε) (hc : rabs (c - L) < ε) : rabs (b - L) < ε :=
  RealField.rabs_le_of_squeeze h1 h2 ha hc
theorem req_of_forall_abs_sub_lt {R : Type} [RealField R] {L M : R}
    (h : ∀ ε : R, (0 : R) < ε → rabs (L - M) < ε) : L = M :=
  RealField.req_of_forall_abs_sub_lt h

-- Tiny Nat index helpers for ε-N proofs (zero Mathlib!)
theorem nat_le_succ_of_le {N n : Nat} (h : N ≤ n) : N ≤ n + 1 := Nat.le_succ_of_le h
theorem nat_le_max_left (N1 N2 : Nat) : N1 ≤ Nat.max N1 N2 := Nat.le_max_left N1 N2
theorem nat_le_max_right (N1 N2 : Nat) : N2 ≤ Nat.max N1 N2 := Nat.le_max_right N1 N2
theorem nat_le_trans {a b c : Nat} (h1 : a ≤ b) (h2 : b ≤ c) : a ≤ c := Nat.le_trans h1 h2
theorem nat_le_refl (n : Nat) : n ≤ n := Nat.le_refl n

/-! ### Proved Real Analysis Theorems -/

theorem abs_sub_self {R : Type} [RealField R] (x : R) : rabs (x - x) = (0 : R) := by
  rewrite [rsub_self, rabs_zero]; rfl

theorem tendsto_const {R : Type} [RealField R] (c : R) : Tendsto (fun _ => c) c := by
  intro ε hε
  refine ⟨0, ?_⟩
  intro n _
  rewrite [rsub_self, rabs_zero]
  exact hε

theorem tendsto_shift {R : Type} [RealField R] (a : Nat → R) (L : R) (h : Tendsto a L) :
    Tendsto (fun n => a (n + 1)) L := by
  intro ε hε
  cases h ε hε with | intro N hN =>
  refine ⟨N, ?_⟩
  intro n hn
  exact hN (n + 1) (nat_le_succ_of_le hn)

theorem tendsto_add_const {R : Type} [RealField R] (a : Nat → R) (L c : R) (h : Tendsto a L) :
    Tendsto (fun n => a n + c) (L + c) := by
  intro ε hε
  cases h ε hε with | intro N hN =>
  refine ⟨N, ?_⟩
  intro n hn
  rewrite [rsub_add_cancel_eq]
  exact hN n hn

theorem tendsto_neg {R : Type} [RealField R] (a : Nat → R) (L : R) (h : Tendsto a L) :
    Tendsto (fun n => -(a n)) (-L) := by
  intro ε hε
  cases h ε hε with | intro N hN =>
  refine ⟨N, ?_⟩
  intro n hn
  rewrite [rneg_sub_neg, rabs_neg]
  exact hN n hn

theorem tendsto_sub_zero {R : Type} [RealField R] (a : Nat → R) (L : R) (h : Tendsto a L) :
    Tendsto (fun n => a n - L) (0 : R) := by
  intro ε hε
  cases h ε hε with | intro N hN =>
  refine ⟨N, ?_⟩
  intro n hn
  rewrite [rsub_zero]
  exact hN n hn

theorem tendsto_add {R : Type} [RealField R] (a b : Nat → R) (L M : R)
    (ha : Tendsto a L) (hb : Tendsto b M) : Tendsto (fun n => a n + b n) (L + M) := by
  intro ε hε
  have h2 := rhalf_pos hε
  cases ha (rhalf ε) h2 with | intro N1 hN1 =>
  cases hb (rhalf ε) h2 with | intro N2 hN2 =>
  refine ⟨Nat.max N1 N2, ?_⟩
  intro n hn
  rewrite [rsub_add_sub, ← rhalf_add_half ε]
  have h1 := hN1 n (nat_le_trans (nat_le_max_left N1 N2) hn)
  have h3 := hN2 n (nat_le_trans (nat_le_max_right N1 N2) hn)
  exact rlt_of_le_of_lt (rabs_add_le (a n - L) (b n - M)) (radd_lt_add h1 h3)

theorem tendsto_squeeze {R : Type} [RealField R] (a b c : Nat → R) (L : R)
    (hab : ∀ n, a n ≤ b n) (hbc : ∀ n, b n ≤ c n)
    (ha : Tendsto a L) (hc : Tendsto c L) : Tendsto b L := by
  intro ε hε
  cases ha ε hε with | intro N1 hN1 =>
  cases hc ε hε with | intro N2 hN2 =>
  refine ⟨Nat.max N1 N2, ?_⟩
  intro n hn
  have h1 := hN1 n (nat_le_trans (nat_le_max_left N1 N2) hn)
  have h2 := hN2 n (nat_le_trans (nat_le_max_right N1 N2) hn)
  exact rabs_le_of_squeeze (hab n) (hbc n) h1 h2

theorem tendsto_unique {R : Type} [RealField R] (a : Nat → R) (L M : R)
    (hL : Tendsto a L) (hM : Tendsto a M) : L = M := by
  apply req_of_forall_abs_sub_lt
  intro ε hε
  have h2 := rhalf_pos hε
  cases hL (rhalf ε) h2 with | intro N1 hN1 =>
  cases hM (rhalf ε) h2 with | intro N2 hN2 =>
  have h1 := hN1 (Nat.max N1 N2) (nat_le_max_left N1 N2)
  have h3 := hN2 (Nat.max N1 N2) (nat_le_max_right N1 N2)
  rewrite [rabs_sub_comm] at h1
  rewrite [rsub_tri_eq L (a (Nat.max N1 N2)) M, ← rhalf_add_half ε]
  exact rlt_of_le_of_lt (rabs_add_le (L - a (Nat.max N1 N2)) (a (Nat.max N1 N2) - M)) (radd_lt_add h1 h3)

/-! ### Non-Trivial Formal Consistency Model (Dyadic Rationals `m / 2^k`, `0 < 1`) -/

/-- Raw dyadic rational pair `(m, k)` representing `m / 2^k`. -/
private structure DyadicRaw where
  num : Int
  exp : Nat

private def dyadicRel (a b : DyadicRaw) : Prop :=
  a.num * ((2 : Int) ^ b.exp) = b.num * ((2 : Int) ^ a.exp)

private theorem two_pow_pos (k : Nat) : (0 : Int) < (2 : Int) ^ k := by
  induction k with
  | zero => decide
  | succ k ih =>
    have hpow : (2 : Int) ^ (k + 1) = (2 : Int) ^ k * 2 := Int.pow_succ 2 k
    omega

private theorem two_pow_ne_zero (k : Nat) : (2 : Int) ^ k ≠ 0 := by
  have h := two_pow_pos k
  omega

private theorem int_mul_cancel_right {a b c : Int} (hc : c ≠ 0) (h : a * c = b * c) : a = b := by
  have hsub : (a - b) * c = 0 := by
    rw [Int.sub_mul, h, Int.sub_self]
  cases Int.mul_eq_zero.mp hsub with
  | inl hab => omega
  | inr hcz => exact absurd hcz hc

private theorem int_mul_le_mul_right_pos {a b c : Int} (hc : 0 < c) : a ≤ b ↔ a * c ≤ b * c := by
  constructor
  · intro hab
    exact Int.mul_le_mul_of_nonneg_right hab (Int.le_of_lt hc)
  · intro hmul
    by_cases h : a ≤ b
    · exact h
    · have hgt : b < a := by omega
      have h1 : b * c < a * c := Int.mul_lt_mul_of_pos_right hgt hc
      omega

private theorem int_mul_lt_mul_right_pos {a b c : Int} (hc : 0 < c) : a < b ↔ a * c < b * c := by
  constructor
  · intro hab
    exact Int.mul_lt_mul_of_pos_right hab hc
  · intro hmul
    by_cases h : a < b
    · exact h
    · have hge : b ≤ a := by omega
      have h1 : b * c ≤ a * c := Int.mul_le_mul_of_nonneg_right hge (Int.le_of_lt hc)
      omega

private theorem int_ofNat_natAbs_of_nonneg {x : Int} (hx : 0 ≤ x) : Int.ofNat x.natAbs = x := by
  cases x with
  | ofNat n => rfl
  | negSucc n => omega

private theorem int_le_natAbs (x : Int) : x ≤ Int.ofNat x.natAbs := by
  cases x with
  | ofNat n => exact Int.le_refl _
  | negSucc n =>
    change Int.negSucc n ≤ Int.ofNat (n + 1)
    simp only [Int.ofNat_eq_natCast]
    omega

private theorem int_neg_le_natAbs (x : Int) : -x ≤ Int.ofNat x.natAbs := by
  cases x with
  | ofNat n =>
    change -(Int.ofNat n) ≤ Int.ofNat n
    simp only [Int.ofNat_eq_natCast]
    omega
  | negSucc n =>
    change -(Int.negSucc n) ≤ Int.ofNat (n + 1)
    simp only [Int.ofNat_eq_natCast]
    omega

private theorem int_natAbs_le_of_bounds {x d : Int} (h1 : x ≤ d) (h2 : -x ≤ d) :
    Int.ofNat x.natAbs ≤ d := by
  cases x with
  | ofNat n => exact h1
  | negSucc n =>
    change Int.ofNat (n + 1) ≤ d
    change -(Int.negSucc n) ≤ d at h2
    simp only [Int.ofNat_eq_natCast]
    omega

private theorem int_natAbs_lt_of_bounds {x d : Int} (hlow : -d < x) (hhi : x < d) :
    Int.ofNat x.natAbs < d := by
  cases x with
  | ofNat n => exact hhi
  | negSucc n =>
    change Int.ofNat (n + 1) < d
    change -d < Int.negSucc n at hlow
    simp only [Int.ofNat_eq_natCast]
    omega

private theorem int_ofNat_pos_of_pos {n : Nat} (h : 0 < n) : (0 : Int) < Int.ofNat n := by
  simp only [Int.ofNat_eq_natCast]
  omega

private theorem int_natAbs_mul_nonneg (m : Int) {c : Int} (hc : 0 ≤ c) :
    Int.ofNat m.natAbs * c = Int.ofNat (m * c).natAbs := by
  have hc_abs : Int.ofNat c.natAbs = c := int_ofNat_natAbs_of_nonneg hc
  have hmul : Int.ofNat (m.natAbs * c.natAbs) = Int.ofNat m.natAbs * Int.ofNat c.natAbs := rfl
  rw [Int.natAbs_mul, hmul, hc_abs]

private theorem int_natAbs_mul_pos (m : Int) (k : Nat) :
    Int.ofNat m.natAbs * (2 : Int) ^ k = Int.ofNat (m * (2 : Int) ^ k).natAbs :=
  int_natAbs_mul_nonneg m (Int.le_of_lt (two_pow_pos k))

private theorem dyadicRel_equiv : Equivalence dyadicRel := {
  refl := fun _ => rfl
  symm := fun h => h.symm
  trans := fun {a b c} hab hbc => by
    change a.num * (2 : Int) ^ b.exp = b.num * (2 : Int) ^ a.exp at hab
    change b.num * (2 : Int) ^ c.exp = c.num * (2 : Int) ^ b.exp at hbc
    change a.num * (2 : Int) ^ c.exp = c.num * (2 : Int) ^ a.exp
    have h2 : a.num * (2 : Int) ^ c.exp * (2 : Int) ^ b.exp =
              c.num * (2 : Int) ^ a.exp * (2 : Int) ^ b.exp := by
      calc a.num * (2 : Int) ^ c.exp * (2 : Int) ^ b.exp
          = (a.num * (2 : Int) ^ b.exp) * (2 : Int) ^ c.exp := by ac_rfl
        _ = (b.num * (2 : Int) ^ a.exp) * (2 : Int) ^ c.exp := by rw [hab]
        _ = (b.num * (2 : Int) ^ c.exp) * (2 : Int) ^ a.exp := by ac_rfl
        _ = (c.num * (2 : Int) ^ b.exp) * (2 : Int) ^ a.exp := by rw [hbc]
        _ = c.num * (2 : Int) ^ a.exp * (2 : Int) ^ b.exp := by ac_rfl
    exact int_mul_cancel_right (two_pow_ne_zero b.exp) h2
}

private def dyadicSetoid : Setoid DyadicRaw := ⟨dyadicRel, dyadicRel_equiv⟩

/-- Quotient of dyadic rationals `m / 2^k` providing a genuine non-trivial model of `RealField`. -/
def Dyadic : Type := Quotient dyadicSetoid

private def dZero : Dyadic := Quotient.mk dyadicSetoid ⟨0, 0⟩
private def dOne : Dyadic := Quotient.mk dyadicSetoid ⟨1, 0⟩

private def dAddRaw (a b : DyadicRaw) : DyadicRaw :=
  ⟨a.num * (2 : Int) ^ b.exp + b.num * (2 : Int) ^ a.exp, a.exp + b.exp⟩

private def dNegRaw (a : DyadicRaw) : DyadicRaw := ⟨-a.num, a.exp⟩

private def dAbsRaw (a : DyadicRaw) : DyadicRaw := ⟨Int.ofNat a.num.natAbs, a.exp⟩

private def dHalfRaw (a : DyadicRaw) : DyadicRaw := ⟨a.num, a.exp + 1⟩

private def dAdd : Dyadic → Dyadic → Dyadic :=
  Quotient.lift₂ (fun a b => Quotient.mk dyadicSetoid (dAddRaw a b)) fun a1 b1 a2 b2 ha hb => by
    apply Quotient.sound
    change a1.num * (2 : Int) ^ a2.exp = a2.num * (2 : Int) ^ a1.exp at ha
    change b1.num * (2 : Int) ^ b2.exp = b2.num * (2 : Int) ^ b1.exp at hb
    change (a1.num * (2 : Int) ^ b1.exp + b1.num * (2 : Int) ^ a1.exp) * (2 : Int) ^ (a2.exp + b2.exp) =
           (a2.num * (2 : Int) ^ b2.exp + b2.num * (2 : Int) ^ a2.exp) * (2 : Int) ^ (a1.exp + b1.exp)
    rw [Int.pow_add, Int.pow_add, Int.add_mul, Int.add_mul]
    have t1 : a1.num * (2 : Int) ^ b1.exp * ((2 : Int) ^ a2.exp * (2 : Int) ^ b2.exp) =
              a2.num * (2 : Int) ^ b2.exp * ((2 : Int) ^ a1.exp * (2 : Int) ^ b1.exp) := by
      calc a1.num * (2 : Int) ^ b1.exp * ((2 : Int) ^ a2.exp * (2 : Int) ^ b2.exp)
          = (a1.num * (2 : Int) ^ a2.exp) * ((2 : Int) ^ b1.exp * (2 : Int) ^ b2.exp) := by ac_rfl
        _ = (a2.num * (2 : Int) ^ a1.exp) * ((2 : Int) ^ b1.exp * (2 : Int) ^ b2.exp) := by rw [ha]
        _ = a2.num * (2 : Int) ^ b2.exp * ((2 : Int) ^ a1.exp * (2 : Int) ^ b1.exp) := by ac_rfl
    have t2 : b1.num * (2 : Int) ^ a1.exp * ((2 : Int) ^ a2.exp * (2 : Int) ^ b2.exp) =
              b2.num * (2 : Int) ^ a2.exp * ((2 : Int) ^ a1.exp * (2 : Int) ^ b1.exp) := by
      calc b1.num * (2 : Int) ^ a1.exp * ((2 : Int) ^ a2.exp * (2 : Int) ^ b2.exp)
          = (b1.num * (2 : Int) ^ b2.exp) * ((2 : Int) ^ a1.exp * (2 : Int) ^ a2.exp) := by ac_rfl
        _ = (b2.num * (2 : Int) ^ b1.exp) * ((2 : Int) ^ a1.exp * (2 : Int) ^ a2.exp) := by rw [hb]
        _ = b2.num * (2 : Int) ^ a2.exp * ((2 : Int) ^ a1.exp * (2 : Int) ^ b1.exp) := by ac_rfl
    rw [t1, t2]

private def dNeg : Dyadic → Dyadic :=
  Quotient.lift (fun a => Quotient.mk dyadicSetoid (dNegRaw a)) fun a1 a2 ha => by
    apply Quotient.sound
    change a1.num * (2 : Int) ^ a2.exp = a2.num * (2 : Int) ^ a1.exp at ha
    change (-a1.num) * (2 : Int) ^ a2.exp = (-a2.num) * (2 : Int) ^ a1.exp
    rw [Int.neg_mul, Int.neg_mul, ha]

private def dSub (a b : Dyadic) : Dyadic := dAdd a (dNeg b)

private def dAbs : Dyadic → Dyadic :=
  Quotient.lift (fun a => Quotient.mk dyadicSetoid (dAbsRaw a)) fun a1 a2 ha => by
    apply Quotient.sound
    change a1.num * (2 : Int) ^ a2.exp = a2.num * (2 : Int) ^ a1.exp at ha
    change Int.ofNat a1.num.natAbs * (2 : Int) ^ a2.exp = Int.ofNat a2.num.natAbs * (2 : Int) ^ a1.exp
    rw [int_natAbs_mul_pos, int_natAbs_mul_pos, ha]

private def dHalf : Dyadic → Dyadic :=
  Quotient.lift (fun a => Quotient.mk dyadicSetoid (dHalfRaw a)) fun a1 a2 ha => by
    apply Quotient.sound
    change a1.num * (2 : Int) ^ a2.exp = a2.num * (2 : Int) ^ a1.exp at ha
    change a1.num * (2 : Int) ^ (a2.exp + 1) = a2.num * (2 : Int) ^ (a1.exp + 1)
    rw [Int.pow_succ, Int.pow_succ, ← Int.mul_assoc, ← Int.mul_assoc, ha]

private def dLe : Dyadic → Dyadic → Prop :=
  Quotient.lift₂ (fun a b => a.num * (2 : Int) ^ b.exp ≤ b.num * (2 : Int) ^ a.exp) fun a1 b1 a2 b2 ha hb => by
    apply propext
    change a1.num * (2 : Int) ^ a2.exp = a2.num * (2 : Int) ^ a1.exp at ha
    change b1.num * (2 : Int) ^ b2.exp = b2.num * (2 : Int) ^ b1.exp at hb
    have hpos1 : (0 : Int) < (2 : Int) ^ a2.exp * (2 : Int) ^ b2.exp :=
      Int.mul_pos (two_pow_pos a2.exp) (two_pow_pos b2.exp)
    have hpos2 : (0 : Int) < (2 : Int) ^ a1.exp * (2 : Int) ^ b1.exp :=
      Int.mul_pos (two_pow_pos a1.exp) (two_pow_pos b1.exp)
    have lhsEq : a1.num * (2 : Int) ^ b1.exp * ((2 : Int) ^ a2.exp * (2 : Int) ^ b2.exp) =
                 a2.num * (2 : Int) ^ b2.exp * ((2 : Int) ^ a1.exp * (2 : Int) ^ b1.exp) := by
      calc a1.num * (2 : Int) ^ b1.exp * ((2 : Int) ^ a2.exp * (2 : Int) ^ b2.exp)
          = (a1.num * (2 : Int) ^ a2.exp) * ((2 : Int) ^ b1.exp * (2 : Int) ^ b2.exp) := by ac_rfl
        _ = (a2.num * (2 : Int) ^ a1.exp) * ((2 : Int) ^ b1.exp * (2 : Int) ^ b2.exp) := by rw [ha]
        _ = a2.num * (2 : Int) ^ b2.exp * ((2 : Int) ^ a1.exp * (2 : Int) ^ b1.exp) := by ac_rfl
    have rhsEq : b1.num * (2 : Int) ^ a1.exp * ((2 : Int) ^ a2.exp * (2 : Int) ^ b2.exp) =
                 b2.num * (2 : Int) ^ a2.exp * ((2 : Int) ^ a1.exp * (2 : Int) ^ b1.exp) := by
      calc b1.num * (2 : Int) ^ a1.exp * ((2 : Int) ^ a2.exp * (2 : Int) ^ b2.exp)
          = (b1.num * (2 : Int) ^ b2.exp) * ((2 : Int) ^ a1.exp * (2 : Int) ^ a2.exp) := by ac_rfl
        _ = (b2.num * (2 : Int) ^ b1.exp) * ((2 : Int) ^ a1.exp * (2 : Int) ^ a2.exp) := by rw [hb]
        _ = b2.num * (2 : Int) ^ a2.exp * ((2 : Int) ^ a1.exp * (2 : Int) ^ b1.exp) := by ac_rfl
    constructor
    · intro h
      have h1 := (int_mul_le_mul_right_pos hpos1).mp h
      rw [lhsEq, rhsEq] at h1
      exact (int_mul_le_mul_right_pos hpos2).mpr h1
    · intro h
      have h1 := (int_mul_le_mul_right_pos hpos2).mp h
      rw [← lhsEq, ← rhsEq] at h1
      exact (int_mul_le_mul_right_pos hpos1).mpr h1

private def dLt : Dyadic → Dyadic → Prop :=
  Quotient.lift₂ (fun a b => a.num * (2 : Int) ^ b.exp < b.num * (2 : Int) ^ a.exp) fun a1 b1 a2 b2 ha hb => by
    apply propext
    change a1.num * (2 : Int) ^ a2.exp = a2.num * (2 : Int) ^ a1.exp at ha
    change b1.num * (2 : Int) ^ b2.exp = b2.num * (2 : Int) ^ b1.exp at hb
    have hpos1 : (0 : Int) < (2 : Int) ^ a2.exp * (2 : Int) ^ b2.exp :=
      Int.mul_pos (two_pow_pos a2.exp) (two_pow_pos b2.exp)
    have hpos2 : (0 : Int) < (2 : Int) ^ a1.exp * (2 : Int) ^ b1.exp :=
      Int.mul_pos (two_pow_pos a1.exp) (two_pow_pos b1.exp)
    have lhsEq : a1.num * (2 : Int) ^ b1.exp * ((2 : Int) ^ a2.exp * (2 : Int) ^ b2.exp) =
                 a2.num * (2 : Int) ^ b2.exp * ((2 : Int) ^ a1.exp * (2 : Int) ^ b1.exp) := by
      calc a1.num * (2 : Int) ^ b1.exp * ((2 : Int) ^ a2.exp * (2 : Int) ^ b2.exp)
          = (a1.num * (2 : Int) ^ a2.exp) * ((2 : Int) ^ b1.exp * (2 : Int) ^ b2.exp) := by ac_rfl
        _ = (a2.num * (2 : Int) ^ a1.exp) * ((2 : Int) ^ b1.exp * (2 : Int) ^ b2.exp) := by rw [ha]
        _ = a2.num * (2 : Int) ^ b2.exp * ((2 : Int) ^ a1.exp * (2 : Int) ^ b1.exp) := by ac_rfl
    have rhsEq : b1.num * (2 : Int) ^ a1.exp * ((2 : Int) ^ a2.exp * (2 : Int) ^ b2.exp) =
                 b2.num * (2 : Int) ^ a2.exp * ((2 : Int) ^ a1.exp * (2 : Int) ^ b1.exp) := by
      calc b1.num * (2 : Int) ^ a1.exp * ((2 : Int) ^ a2.exp * (2 : Int) ^ b2.exp)
          = (b1.num * (2 : Int) ^ b2.exp) * ((2 : Int) ^ a1.exp * (2 : Int) ^ a2.exp) := by ac_rfl
        _ = (b2.num * (2 : Int) ^ b1.exp) * ((2 : Int) ^ a1.exp * (2 : Int) ^ a2.exp) := by rw [hb]
        _ = b2.num * (2 : Int) ^ a2.exp * ((2 : Int) ^ a1.exp * (2 : Int) ^ b1.exp) := by ac_rfl
    constructor
    · intro h
      have h1 := (int_mul_lt_mul_right_pos hpos1).mp h
      rw [lhsEq, rhsEq] at h1
      exact (int_mul_lt_mul_right_pos hpos2).mpr h1
    · intro h
      have h1 := (int_mul_lt_mul_right_pos hpos2).mp h
      rw [← lhsEq, ← rhsEq] at h1
      exact (int_mul_lt_mul_right_pos hpos1).mpr h1

/-- Non-trivial concrete `RealField` instance over the Dyadic rationals `Dyadic` (`m / 2^k`). -/
@[instance_reducible]
def dyadicRealField : RealField Dyadic where
  rzero := dZero
  radd := dAdd
  rsub := dSub
  rneg := dNeg
  rle := dLe
  rlt := dLt
  rabs := dAbs
  rhalf := dHalf
  rle_refl := by
    intro x
    induction x using Quotient.ind with
    | _ a => exact Int.le_refl _
  rle_trans := by
    intro x y z
    induction x using Quotient.ind with | _ a =>
    induction y using Quotient.ind with | _ b =>
    induction z using Quotient.ind with | _ c =>
    intro hab hbc
    change a.num * (2 : Int) ^ c.exp ≤ c.num * (2 : Int) ^ a.exp
    change a.num * (2 : Int) ^ b.exp ≤ b.num * (2 : Int) ^ a.exp at hab
    change b.num * (2 : Int) ^ c.exp ≤ c.num * (2 : Int) ^ b.exp at hbc
    rw [int_mul_le_mul_right_pos (two_pow_pos b.exp)]
    have h1 := Int.mul_le_mul_of_nonneg_right hab (Int.le_of_lt (two_pow_pos c.exp))
    have h2 := Int.mul_le_mul_of_nonneg_right hbc (Int.le_of_lt (two_pow_pos a.exp))
    calc a.num * (2 : Int) ^ c.exp * (2 : Int) ^ b.exp
        = a.num * (2 : Int) ^ b.exp * (2 : Int) ^ c.exp := by ac_rfl
      _ ≤ b.num * (2 : Int) ^ a.exp * (2 : Int) ^ c.exp := h1
      _ = b.num * (2 : Int) ^ c.exp * (2 : Int) ^ a.exp := by ac_rfl
      _ ≤ c.num * (2 : Int) ^ b.exp * (2 : Int) ^ a.exp := h2
      _ = c.num * (2 : Int) ^ a.exp * (2 : Int) ^ b.exp := by ac_rfl
  rle_antisymm := by
    intro x y
    induction x using Quotient.ind with | _ a =>
    induction y using Quotient.ind with | _ b =>
    intro hab hba
    apply Quotient.sound
    change a.num * (2 : Int) ^ b.exp = b.num * (2 : Int) ^ a.exp
    change a.num * (2 : Int) ^ b.exp ≤ b.num * (2 : Int) ^ a.exp at hab
    change b.num * (2 : Int) ^ a.exp ≤ a.num * (2 : Int) ^ b.exp at hba
    omega
  rlt_of_le_of_lt := by
    intro x y z
    induction x using Quotient.ind with | _ a =>
    induction y using Quotient.ind with | _ b =>
    induction z using Quotient.ind with | _ c =>
    intro hab hbc
    change a.num * (2 : Int) ^ c.exp < c.num * (2 : Int) ^ a.exp
    change a.num * (2 : Int) ^ b.exp ≤ b.num * (2 : Int) ^ a.exp at hab
    change b.num * (2 : Int) ^ c.exp < c.num * (2 : Int) ^ b.exp at hbc
    rw [int_mul_lt_mul_right_pos (two_pow_pos b.exp)]
    have h1 := Int.mul_le_mul_of_nonneg_right hab (Int.le_of_lt (two_pow_pos c.exp))
    have h2 := Int.mul_lt_mul_of_pos_right hbc (two_pow_pos a.exp)
    calc a.num * (2 : Int) ^ c.exp * (2 : Int) ^ b.exp
        = a.num * (2 : Int) ^ b.exp * (2 : Int) ^ c.exp := by ac_rfl
      _ ≤ b.num * (2 : Int) ^ a.exp * (2 : Int) ^ c.exp := h1
      _ = b.num * (2 : Int) ^ c.exp * (2 : Int) ^ a.exp := by ac_rfl
      _ < c.num * (2 : Int) ^ b.exp * (2 : Int) ^ a.exp := h2
      _ = c.num * (2 : Int) ^ a.exp * (2 : Int) ^ b.exp := by ac_rfl
  rlt_trans := by
    intro x y z
    induction x using Quotient.ind with | _ a =>
    induction y using Quotient.ind with | _ b =>
    induction z using Quotient.ind with | _ c =>
    intro hab hbc
    change a.num * (2 : Int) ^ c.exp < c.num * (2 : Int) ^ a.exp
    change a.num * (2 : Int) ^ b.exp < b.num * (2 : Int) ^ a.exp at hab
    change b.num * (2 : Int) ^ c.exp < c.num * (2 : Int) ^ b.exp at hbc
    rw [int_mul_lt_mul_right_pos (two_pow_pos b.exp)]
    have h1 := Int.mul_lt_mul_of_pos_right hab (two_pow_pos c.exp)
    have h2 := Int.mul_lt_mul_of_pos_right hbc (two_pow_pos a.exp)
    calc a.num * (2 : Int) ^ c.exp * (2 : Int) ^ b.exp
        = a.num * (2 : Int) ^ b.exp * (2 : Int) ^ c.exp := by ac_rfl
      _ < b.num * (2 : Int) ^ a.exp * (2 : Int) ^ c.exp := h1
      _ = b.num * (2 : Int) ^ c.exp * (2 : Int) ^ a.exp := by ac_rfl
      _ < c.num * (2 : Int) ^ b.exp * (2 : Int) ^ a.exp := h2
      _ = c.num * (2 : Int) ^ a.exp * (2 : Int) ^ b.exp := by ac_rfl
  radd_le_add := by
    intro a b c d
    induction a using Quotient.ind with | _ a =>
    induction b using Quotient.ind with | _ b =>
    induction c using Quotient.ind with | _ c =>
    induction d using Quotient.ind with | _ d =>
    intro hab hcd
    change (a.num * (2 : Int) ^ c.exp + c.num * (2 : Int) ^ a.exp) * (2 : Int) ^ (b.exp + d.exp) ≤
           (b.num * (2 : Int) ^ d.exp + d.num * (2 : Int) ^ b.exp) * (2 : Int) ^ (a.exp + c.exp)
    change a.num * (2 : Int) ^ b.exp ≤ b.num * (2 : Int) ^ a.exp at hab
    change c.num * (2 : Int) ^ d.exp ≤ d.num * (2 : Int) ^ c.exp at hcd
    rw [Int.pow_add, Int.pow_add, Int.add_mul, Int.add_mul]
    have h1 : a.num * (2 : Int) ^ c.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ d.exp) ≤
              b.num * (2 : Int) ^ d.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp) := by
      have p := Int.mul_le_mul_of_nonneg_right hab (Int.le_of_lt (Int.mul_pos (two_pow_pos c.exp) (two_pow_pos d.exp)))
      have eL : a.num * (2 : Int) ^ c.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ d.exp) =
                a.num * (2 : Int) ^ b.exp * ((2 : Int) ^ c.exp * (2 : Int) ^ d.exp) := by ac_rfl
      have eR : b.num * (2 : Int) ^ d.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp) =
                b.num * (2 : Int) ^ a.exp * ((2 : Int) ^ c.exp * (2 : Int) ^ d.exp) := by ac_rfl
      rw [eL, eR]; exact p
    have h2 : c.num * (2 : Int) ^ a.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ d.exp) ≤
              d.num * (2 : Int) ^ b.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp) := by
      have p := Int.mul_le_mul_of_nonneg_right hcd (Int.le_of_lt (Int.mul_pos (two_pow_pos a.exp) (two_pow_pos b.exp)))
      have eL : c.num * (2 : Int) ^ a.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ d.exp) =
                c.num * (2 : Int) ^ d.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) := by ac_rfl
      have eR : d.num * (2 : Int) ^ b.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp) =
                d.num * (2 : Int) ^ c.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) := by ac_rfl
      rw [eL, eR]; exact p
    omega
  radd_lt_add := by
    intro a b c d
    induction a using Quotient.ind with | _ a =>
    induction b using Quotient.ind with | _ b =>
    induction c using Quotient.ind with | _ c =>
    induction d using Quotient.ind with | _ d =>
    intro hab hcd
    change (a.num * (2 : Int) ^ c.exp + c.num * (2 : Int) ^ a.exp) * (2 : Int) ^ (b.exp + d.exp) <
           (b.num * (2 : Int) ^ d.exp + d.num * (2 : Int) ^ b.exp) * (2 : Int) ^ (a.exp + c.exp)
    change a.num * (2 : Int) ^ b.exp < b.num * (2 : Int) ^ a.exp at hab
    change c.num * (2 : Int) ^ d.exp < d.num * (2 : Int) ^ c.exp at hcd
    rw [Int.pow_add, Int.pow_add, Int.add_mul, Int.add_mul]
    have h1 : a.num * (2 : Int) ^ c.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ d.exp) <
              b.num * (2 : Int) ^ d.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp) := by
      have p := Int.mul_lt_mul_of_pos_right hab (Int.mul_pos (two_pow_pos c.exp) (two_pow_pos d.exp))
      have eL : a.num * (2 : Int) ^ c.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ d.exp) =
                a.num * (2 : Int) ^ b.exp * ((2 : Int) ^ c.exp * (2 : Int) ^ d.exp) := by ac_rfl
      have eR : b.num * (2 : Int) ^ d.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp) =
                b.num * (2 : Int) ^ a.exp * ((2 : Int) ^ c.exp * (2 : Int) ^ d.exp) := by ac_rfl
      rw [eL, eR]; exact p
    have h2 : c.num * (2 : Int) ^ a.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ d.exp) <
              d.num * (2 : Int) ^ b.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp) := by
      have p := Int.mul_lt_mul_of_pos_right hcd (Int.mul_pos (two_pow_pos a.exp) (two_pow_pos b.exp))
      have eL : c.num * (2 : Int) ^ a.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ d.exp) =
                c.num * (2 : Int) ^ d.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) := by ac_rfl
      have eR : d.num * (2 : Int) ^ b.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp) =
                d.num * (2 : Int) ^ c.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) := by ac_rfl
      rw [eL, eR]; exact p
    omega
  rsub_self := by
    intro x
    induction x using Quotient.ind with | _ a =>
    apply Quotient.sound
    change (a.num * (2 : Int) ^ a.exp + (-a.num) * (2 : Int) ^ a.exp) * (2 : Int) ^ 0 =
           0 * (2 : Int) ^ (a.exp + a.exp)
    rw [Int.neg_mul, Int.add_right_neg, Int.zero_mul, Int.zero_mul]
  rabs_zero := by
    apply Quotient.sound
    change Int.ofNat (0 : Int).natAbs * (2 : Int) ^ 0 = (0 : Int) * (2 : Int) ^ 0
    decide
  rabs_neg := by
    intro x
    induction x using Quotient.ind with | _ a =>
    apply Quotient.sound
    change Int.ofNat (-a.num).natAbs * (2 : Int) ^ a.exp = Int.ofNat a.num.natAbs * (2 : Int) ^ a.exp
    rw [Int.natAbs_neg]
  rabs_sub_comm := by
    intro x y
    induction x using Quotient.ind with | _ a =>
    induction y using Quotient.ind with | _ b =>
    apply Quotient.sound
    change Int.ofNat (a.num * (2 : Int) ^ b.exp + (-b.num) * (2 : Int) ^ a.exp).natAbs * (2 : Int) ^ (b.exp + a.exp) =
           Int.ofNat (b.num * (2 : Int) ^ a.exp + (-a.num) * (2 : Int) ^ b.exp).natAbs * (2 : Int) ^ (a.exp + b.exp)
    have hneg : b.num * (2 : Int) ^ a.exp + (-a.num) * (2 : Int) ^ b.exp =
                -(a.num * (2 : Int) ^ b.exp + (-b.num) * (2 : Int) ^ a.exp) := by
      rw [Int.neg_mul, Int.neg_mul]; omega
    rw [hneg, Int.natAbs_neg, Nat.add_comm a.exp b.exp]
  rabs_add_le := by
    intro x y
    induction x using Quotient.ind with | _ a =>
    induction y using Quotient.ind with | _ b =>
    change Int.ofNat (a.num * (2 : Int) ^ b.exp + b.num * (2 : Int) ^ a.exp).natAbs * (2 : Int) ^ (a.exp + b.exp) ≤
           (Int.ofNat a.num.natAbs * (2 : Int) ^ b.exp + Int.ofNat b.num.natAbs * (2 : Int) ^ a.exp) * (2 : Int) ^ (a.exp + b.exp)
    rw [← int_mul_le_mul_right_pos (two_pow_pos (a.exp + b.exp))]
    have ha := two_pow_pos a.exp
    have hb := two_pow_pos b.exp
    have h1 : a.num * (2 : Int) ^ b.exp ≤ Int.ofNat a.num.natAbs * (2 : Int) ^ b.exp :=
      Int.mul_le_mul_of_nonneg_right (int_le_natAbs a.num) (Int.le_of_lt hb)
    have h2 : -(a.num * (2 : Int) ^ b.exp) ≤ Int.ofNat a.num.natAbs * (2 : Int) ^ b.exp := by
      rw [← Int.neg_mul]
      exact Int.mul_le_mul_of_nonneg_right (int_neg_le_natAbs a.num) (Int.le_of_lt hb)
    have h3 : b.num * (2 : Int) ^ a.exp ≤ Int.ofNat b.num.natAbs * (2 : Int) ^ a.exp :=
      Int.mul_le_mul_of_nonneg_right (int_le_natAbs b.num) (Int.le_of_lt ha)
    have h4 : -(b.num * (2 : Int) ^ a.exp) ≤ Int.ofNat b.num.natAbs * (2 : Int) ^ a.exp := by
      rw [← Int.neg_mul]
      exact Int.mul_le_mul_of_nonneg_right (int_neg_le_natAbs b.num) (Int.le_of_lt ha)
    exact int_natAbs_le_of_bounds (by omega) (by omega)
  rsub_add_cancel_eq := by
    intro a b c
    induction a using Quotient.ind with | _ a =>
    induction b using Quotient.ind with | _ b =>
    induction c using Quotient.ind with | _ c =>
    apply Quotient.sound
    change ((a.num * (2 : Int) ^ c.exp + c.num * (2 : Int) ^ a.exp) * (2 : Int) ^ (b.exp + c.exp) +
            (-(b.num * (2 : Int) ^ c.exp + c.num * (2 : Int) ^ b.exp)) * (2 : Int) ^ (a.exp + c.exp)) * (2 : Int) ^ (a.exp + b.exp) =
           (a.num * (2 : Int) ^ b.exp + (-b.num) * (2 : Int) ^ a.exp) * (2 : Int) ^ (a.exp + c.exp + (b.exp + c.exp))
    simp only [Int.pow_add, Int.add_mul, Int.neg_add, Int.neg_mul]
    have t1 : a.num * (2 : Int) ^ c.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ c.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) =
              a.num * (2 : Int) ^ b.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ c.exp)) := by ac_rfl
    have t2 : b.num * (2 : Int) ^ c.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) =
              b.num * (2 : Int) ^ a.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ c.exp)) := by ac_rfl
    have t3 : c.num * (2 : Int) ^ a.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ c.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) =
              c.num * (2 : Int) ^ b.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) := by ac_rfl
    rw [t1, t2, t3]
    omega
  rsub_zero := by
    intro x
    induction x using Quotient.ind with | _ a =>
    apply Quotient.sound
    change (a.num * (2 : Int) ^ 0 + (-0) * (2 : Int) ^ a.exp) * (2 : Int) ^ a.exp =
           a.num * (2 : Int) ^ (a.exp + 0)
    simp
  rneg_sub_neg := by
    intro x y
    induction x using Quotient.ind with | _ a =>
    induction y using Quotient.ind with | _ b =>
    apply Quotient.sound
    change ((-a.num) * (2 : Int) ^ b.exp + (- -b.num) * (2 : Int) ^ a.exp) * (2 : Int) ^ (a.exp + b.exp) =
           (-(a.num * (2 : Int) ^ b.exp + (-b.num) * (2 : Int) ^ a.exp)) * (2 : Int) ^ (a.exp + b.exp)
    simp only [Int.neg_mul, Int.neg_neg, Int.neg_add]
  rsub_add_sub := by
    intro a b L M
    induction a using Quotient.ind with | _ a =>
    induction b using Quotient.ind with | _ b =>
    induction L using Quotient.ind with | _ L =>
    induction M using Quotient.ind with | _ M =>
    apply Quotient.sound
    change ((a.num * (2 : Int) ^ b.exp + b.num * (2 : Int) ^ a.exp) * (2 : Int) ^ (L.exp + M.exp) +
            (-(L.num * (2 : Int) ^ M.exp + M.num * (2 : Int) ^ L.exp)) * (2 : Int) ^ (a.exp + b.exp)) *
            (2 : Int) ^ (a.exp + L.exp + (b.exp + M.exp)) =
           ((a.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ a.exp) * (2 : Int) ^ (b.exp + M.exp) +
            (b.num * (2 : Int) ^ M.exp + (-M.num) * (2 : Int) ^ b.exp) * (2 : Int) ^ (a.exp + L.exp)) *
            (2 : Int) ^ (a.exp + b.exp + (L.exp + M.exp))
    simp only [Int.pow_add, Int.add_mul, Int.neg_add, Int.neg_mul]
    have e1 : a.num * (2 : Int) ^ b.exp * ((2 : Int) ^ L.exp * (2 : Int) ^ M.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ L.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ M.exp)) =
              a.num * (2 : Int) ^ L.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ M.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp * ((2 : Int) ^ L.exp * (2 : Int) ^ M.exp)) := by ac_rfl
    have e2 : b.num * (2 : Int) ^ a.exp * ((2 : Int) ^ L.exp * (2 : Int) ^ M.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ L.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ M.exp)) =
              b.num * (2 : Int) ^ M.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ L.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp * ((2 : Int) ^ L.exp * (2 : Int) ^ M.exp)) := by ac_rfl
    have e3 : L.num * (2 : Int) ^ M.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ L.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ M.exp)) =
              L.num * (2 : Int) ^ a.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ M.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp * ((2 : Int) ^ L.exp * (2 : Int) ^ M.exp)) := by ac_rfl
    have e4 : M.num * (2 : Int) ^ L.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ L.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ M.exp)) =
              M.num * (2 : Int) ^ b.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ L.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp * ((2 : Int) ^ L.exp * (2 : Int) ^ M.exp)) := by ac_rfl
    rw [e1, e2, e3, e4]
    omega
  rsub_tri_eq := by
    intro x y z
    induction x using Quotient.ind with | _ a =>
    induction y using Quotient.ind with | _ b =>
    induction z using Quotient.ind with | _ c =>
    apply Quotient.sound
    change (a.num * (2 : Int) ^ c.exp + (-c.num) * (2 : Int) ^ a.exp) * (2 : Int) ^ (a.exp + b.exp + (b.exp + c.exp)) =
           ((a.num * (2 : Int) ^ b.exp + (-b.num) * (2 : Int) ^ a.exp) * (2 : Int) ^ (b.exp + c.exp) +
            (b.num * (2 : Int) ^ c.exp + (-c.num) * (2 : Int) ^ b.exp) * (2 : Int) ^ (a.exp + b.exp)) * (2 : Int) ^ (a.exp + c.exp)
    simp only [Int.pow_add, Int.add_mul, Int.neg_mul]
    have e1 : a.num * (2 : Int) ^ c.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ c.exp)) =
              a.num * (2 : Int) ^ b.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ c.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp) := by ac_rfl
    have e2 : c.num * (2 : Int) ^ a.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ c.exp)) =
              c.num * (2 : Int) ^ b.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp) := by ac_rfl
    have e3 : b.num * (2 : Int) ^ a.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ c.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp) =
              b.num * (2 : Int) ^ c.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp) := by ac_rfl
    rw [e1, e2, e3]
    omega
  rhalf_pos := by
    intro ε
    induction ε using Quotient.ind with | _ e =>
    intro he
    change 0 * (2 : Int) ^ (e.exp + 1) < e.num * (2 : Int) ^ 0
    change 0 * (2 : Int) ^ e.exp < e.num * (2 : Int) ^ 0 at he
    simp at he ⊢
    exact he
  rhalf_add_half := by
    intro ε
    induction ε using Quotient.ind with | _ e =>
    apply Quotient.sound
    change (e.num * (2 : Int) ^ (e.exp + 1) + e.num * (2 : Int) ^ (e.exp + 1)) * (2 : Int) ^ e.exp =
           e.num * (2 : Int) ^ (e.exp + 1 + (e.exp + 1))
    simp only [Int.pow_add, Int.pow_one, Int.add_mul]
    have f1 : e.num * ((2 : Int) ^ e.exp * 2) * (2 : Int) ^ e.exp =
              (e.num * (2 : Int) ^ e.exp * (2 : Int) ^ e.exp) * 2 := by ac_rfl
    have f2 : e.num * ((2 : Int) ^ e.exp * 2 * ((2 : Int) ^ e.exp * 2)) =
              (e.num * (2 : Int) ^ e.exp * (2 : Int) ^ e.exp) * 4 := by
      have h4 : (2 : Int) * 2 = 4 := by decide
      calc e.num * ((2 : Int) ^ e.exp * 2 * ((2 : Int) ^ e.exp * 2))
          = (e.num * (2 : Int) ^ e.exp * (2 : Int) ^ e.exp) * (2 * 2) := by ac_rfl
        _ = (e.num * (2 : Int) ^ e.exp * (2 : Int) ^ e.exp) * 4 := by rw [h4]
    rw [f1, f2]
    omega
  rabs_le_of_squeeze := by
    intro a b c L ε
    induction a using Quotient.ind with | _ a =>
    induction b using Quotient.ind with | _ b =>
    induction c using Quotient.ind with | _ c =>
    induction L using Quotient.ind with | _ L =>
    induction ε using Quotient.ind with | _ e =>
    intro hab hbc ha hc
    change Int.ofNat (b.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ b.exp).natAbs * (2 : Int) ^ e.exp <
           e.num * (2 : Int) ^ (b.exp + L.exp)
    change a.num * (2 : Int) ^ b.exp ≤ b.num * (2 : Int) ^ a.exp at hab
    change b.num * (2 : Int) ^ c.exp ≤ c.num * (2 : Int) ^ b.exp at hbc
    change Int.ofNat (a.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ a.exp).natAbs * (2 : Int) ^ e.exp <
           e.num * (2 : Int) ^ (a.exp + L.exp) at ha
    change Int.ofNat (c.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ c.exp).natAbs * (2 : Int) ^ e.exp <
           e.num * (2 : Int) ^ (c.exp + L.exp) at hc
    have hpa := two_pow_pos a.exp
    have hpb := two_pow_pos b.exp
    have hpc := two_pow_pos c.exp
    have hpL := two_pow_pos L.exp
    have hpe := two_pow_pos e.exp
    have hscale := Int.mul_pos hpa hpc
    rw [int_mul_lt_mul_right_pos hscale]
    have ha' := Int.mul_lt_mul_of_pos_right ha (Int.mul_pos hpb hpc)
    have hc' := Int.mul_lt_mul_of_pos_right hc (Int.mul_pos hpa hpb)
    have hab' := Int.mul_le_mul_of_nonneg_right hab (Int.le_of_lt (Int.mul_pos hpc (Int.mul_pos hpL hpe)))
    have hbc' := Int.mul_le_mul_of_nonneg_right hbc (Int.le_of_lt (Int.mul_pos hpa (Int.mul_pos hpL hpe)))
    have hna : -((a.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ a.exp) * (2 : Int) ^ e.exp) ≤
               Int.ofNat (a.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ a.exp).natAbs * (2 : Int) ^ e.exp := by
      rw [← Int.neg_mul]
      exact Int.mul_le_mul_of_nonneg_right (int_neg_le_natAbs _) (Int.le_of_lt hpe)
    have hpc_le : (c.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ c.exp) * (2 : Int) ^ e.exp ≤
                  Int.ofNat (c.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ c.exp).natAbs * (2 : Int) ^ e.exp :=
      Int.mul_le_mul_of_nonneg_right (int_le_natAbs _) (Int.le_of_lt hpe)
    have hlow_raw : -(e.num * (2 : Int) ^ (a.exp + L.exp) * ((2 : Int) ^ b.exp * (2 : Int) ^ c.exp)) <
                    (a.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ a.exp) * (2 : Int) ^ e.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ c.exp) := by
      have hna' := Int.mul_le_mul_of_nonneg_right hna (Int.le_of_lt (Int.mul_pos hpb hpc))
      rw [Int.neg_mul] at hna'
      omega
    have hhi_raw : (c.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ c.exp) * (2 : Int) ^ e.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) <
                   e.num * (2 : Int) ^ (c.exp + L.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) := by
      have hpc' := Int.mul_le_mul_of_nonneg_right hpc_le (Int.le_of_lt (Int.mul_pos hpa hpb))
      omega
    let D : Int := e.num * (2 : Int) ^ (b.exp + L.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp)
    let B : Int := (b.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ b.exp) * ((2 : Int) ^ e.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp))
    have eD_a : e.num * (2 : Int) ^ (a.exp + L.exp) * ((2 : Int) ^ b.exp * (2 : Int) ^ c.exp) = D := by
      show e.num * (2 : Int) ^ (a.exp + L.exp) * ((2 : Int) ^ b.exp * (2 : Int) ^ c.exp) =
           e.num * (2 : Int) ^ (b.exp + L.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp)
      simp only [Int.pow_add]; ac_rfl
    have eD_c : e.num * (2 : Int) ^ (c.exp + L.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) = D := by
      show e.num * (2 : Int) ^ (c.exp + L.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) =
           e.num * (2 : Int) ^ (b.exp + L.exp) * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp)
      simp only [Int.pow_add]; ac_rfl
    have eAB : (a.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ a.exp) * (2 : Int) ^ e.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ c.exp) ≤ B := by
      show (a.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ a.exp) * (2 : Int) ^ e.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ c.exp) ≤
           (b.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ b.exp) * ((2 : Int) ^ e.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp))
      simp only [Int.add_mul, Int.neg_mul]
      have f1 : a.num * (2 : Int) ^ L.exp * (2 : Int) ^ e.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ c.exp) =
                a.num * (2 : Int) ^ b.exp * ((2 : Int) ^ c.exp * ((2 : Int) ^ L.exp * (2 : Int) ^ e.exp)) := by ac_rfl
      have f2 : b.num * (2 : Int) ^ L.exp * ((2 : Int) ^ e.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp)) =
                b.num * (2 : Int) ^ a.exp * ((2 : Int) ^ c.exp * ((2 : Int) ^ L.exp * (2 : Int) ^ e.exp)) := by ac_rfl
      have f3 : L.num * (2 : Int) ^ a.exp * (2 : Int) ^ e.exp * ((2 : Int) ^ b.exp * (2 : Int) ^ c.exp) =
                L.num * (2 : Int) ^ b.exp * ((2 : Int) ^ e.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp)) := by ac_rfl
      rw [f1, f2, f3]; omega
    have eBC : B ≤ (c.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ c.exp) * (2 : Int) ^ e.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) := by
      show (b.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ b.exp) * ((2 : Int) ^ e.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp)) ≤
           (c.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ c.exp) * (2 : Int) ^ e.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp)
      simp only [Int.add_mul, Int.neg_mul]
      have f1 : b.num * (2 : Int) ^ L.exp * ((2 : Int) ^ e.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp)) =
                b.num * (2 : Int) ^ c.exp * ((2 : Int) ^ a.exp * ((2 : Int) ^ L.exp * (2 : Int) ^ e.exp)) := by ac_rfl
      have f2 : c.num * (2 : Int) ^ L.exp * (2 : Int) ^ e.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) =
                c.num * (2 : Int) ^ b.exp * ((2 : Int) ^ a.exp * ((2 : Int) ^ L.exp * (2 : Int) ^ e.exp)) := by ac_rfl
      have f3 : L.num * (2 : Int) ^ b.exp * ((2 : Int) ^ e.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp)) =
                L.num * (2 : Int) ^ c.exp * (2 : Int) ^ e.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ b.exp) := by ac_rfl
      rw [f1, f2, f3]; omega
    rw [eD_a] at hlow_raw
    rw [eD_c] at hhi_raw
    have hB_low : -D < B := Int.lt_of_lt_of_le hlow_raw eAB
    have hB_hi : B < D := Int.lt_of_le_of_lt eBC hhi_raw
    have hB_abs : Int.ofNat (b.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ b.exp).natAbs * (2 : Int) ^ e.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp) =
                  Int.ofNat B.natAbs := by
      have hposK : (0 : Int) < (2 : Int) ^ e.exp * ((2 : Int) ^ a.exp * (2 : Int) ^ c.exp) :=
        Int.mul_pos hpe hscale
      rw [Int.mul_assoc]
      exact int_natAbs_mul_nonneg (b.num * (2 : Int) ^ L.exp + (-L.num) * (2 : Int) ^ b.exp) (Int.le_of_lt hposK)
    rw [hB_abs]
    exact int_natAbs_lt_of_bounds hB_low hB_hi
  req_of_forall_abs_sub_lt := by
    intro L M
    induction L using Quotient.ind with | _ a =>
    induction M using Quotient.ind with | _ b =>
    intro h
    apply Quotient.sound
    change a.num * (2 : Int) ^ b.exp = b.num * (2 : Int) ^ a.exp
    by_cases heq : a.num * (2 : Int) ^ b.exp = b.num * (2 : Int) ^ a.exp
    · exact heq
    · have hne : a.num * (2 : Int) ^ b.exp + (-b.num) * (2 : Int) ^ a.exp ≠ 0 := by
        rw [Int.neg_mul]; omega
      let eps : Dyadic := dAbs (dSub (Quotient.mk dyadicSetoid a) (Quotient.mk dyadicSetoid b))
      have heps_pos : dLt dZero eps := by
        change 0 * (2 : Int) ^ (a.exp + b.exp) < Int.ofNat (a.num * (2 : Int) ^ b.exp + (-b.num) * (2 : Int) ^ a.exp).natAbs * (2 : Int) ^ 0
        have hpos : 0 < (a.num * (2 : Int) ^ b.exp + (-b.num) * (2 : Int) ^ a.exp).natAbs :=
          Int.natAbs_pos.mpr hne
        have hposI := int_ofNat_pos_of_pos hpos
        simp only [Int.zero_mul, Int.pow_zero, Int.mul_one]
        exact hposI
      have hcontra : dLt eps eps := h eps heps_pos
      have hirr : ¬ dLt eps eps := by
        change ¬ (Int.ofNat (a.num * (2 : Int) ^ b.exp + (-b.num) * (2 : Int) ^ a.exp).natAbs * (2 : Int) ^ (a.exp + b.exp) <
                  Int.ofNat (a.num * (2 : Int) ^ b.exp + (-b.num) * (2 : Int) ^ a.exp).natAbs * (2 : Int) ^ (a.exp + b.exp))
        omega
      exact absurd hcontra hirr

/-- Kernel-verified non-trivial consistency witness: the Dyadic rationals satisfy every
    `RealField` axiom with a strictly positive element (`0 < 1`, hence `1 ≠ 0`). -/
theorem realField_nontrivial_consistent :
    ∃ (R : Type) (rf : RealField R) (one : R), @RealField.rlt R rf rf.rzero one :=
  ⟨Dyadic, dyadicRealField, dOne, by
    show dLt dZero dOne
    change (0 : Int) * (2 : Int) ^ 0 < (1 : Int) * (2 : Int) ^ 0
    decide⟩

/-- Backwards-compatible consistency witness alias pointing to the non-trivial `Dyadic` model. -/
theorem realField_consistent : Nonempty (RealField Dyadic) :=
  ⟨dyadicRealField⟩

end RealAnal
