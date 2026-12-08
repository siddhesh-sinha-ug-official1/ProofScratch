/-
  ProofScratchConsistency
  Compile-time consistency witnesses for the `LinAlg` and `RealAnal` typeclass interfaces.
  Built as a separate library target so `lake build` checks both models without loading them
  into the runtime `ProofScratch` proof environment.
-/
import ProofScratch.LinAlg
import ProofScratch.RealAnalysis

namespace LinAlg

/-- Non-trivial concrete model (`Int`) showing the `Scalar`, `VecGroup`, `VecSpace`,
    and `InnerProd` typeclass interfaces are jointly consistent (`1 ≠ 0`). -/
theorem linAlg_nontrivial_consistent :
    ∃ (_ : Scalar Int) (_ : VecGroup Int),
      ∃ (_ : VecSpace Int Int), Nonempty (InnerProd Int Int) ∧ (1 : Int) ≠ (0 : Int) := by
  letI sc : Scalar Int := {
    szero := 0
    sone := 1
    sadd := Int.add
    sneg := Int.neg
    sadd_comm := Int.add_comm
    sadd_assoc := Int.add_assoc
    sadd_zero := Int.add_zero
    zero_sadd := Int.zero_add
    sadd_neg := Int.add_right_neg
  }
  letI vg : VecGroup Int := {
    vzero := 0
    vadd := Int.add
    vneg := Int.neg
    vadd_comm := Int.add_comm
    vadd_assoc := Int.add_assoc
    vadd_zero := Int.add_zero
    vadd_neg := Int.add_right_neg
  }
  letI vs : VecSpace Int Int := {
    smul := Int.mul
    smul_add := Int.mul_add
    add_smul := Int.add_mul
    one_smul := Int.one_mul
  }
  let ip : InnerProd Int Int := {
    inner := Int.mul
    inner_symm := Int.mul_comm
    inner_add_left := Int.add_mul
    inner_add_right := Int.mul_add
    inner_zero_left := Int.zero_mul
  }
  exact ⟨sc, vg, vs, ⟨ip⟩, by decide⟩

end LinAlg

namespace RealAnal

/-! ### Non-Trivial Consistency Model (Dyadic Rationals `m / 2^k`, `0 < 1`) -/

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

/-- Quotient of dyadic rationals `m / 2^k` providing a non-trivial model of `RealField`. -/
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

/-- Non-trivial consistency witness: the dyadic rationals satisfy every
    `RealField` axiom with a strictly positive element (`0 < 1`, hence `1 ≠ 0`). -/
theorem realField_nontrivial_consistent :
    ∃ (R : Type) (rf : RealField R) (one : R), @RealField.rlt R rf rf.rzero one := by
  let dyadicRealField : RealField Dyadic := {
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
  }
  exact ⟨Dyadic, dyadicRealField, dOne, by
    show dLt dZero dOne
    change (0 : Int) * (2 : Int) ^ 0 < (1 : Int) * (2 : Int) ^ 0
    decide⟩

end RealAnal
