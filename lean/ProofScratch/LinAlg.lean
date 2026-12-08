/-
  ProofScratch.LinAlg
  Self-contained, zero-Mathlib pedagogical algebraic interfaces for Linear Algebra
  (additive scalar/vector groups, scalar action `•`, subspaces, linear maps, and
  symmetric bi-additive inner products — with a concrete non-trivial `Int` model below).
  Powers Game Pack 4 (4 Worlds, 22 Kernel-Verified Levels):
    1. Vector Spaces (Axler Ch. 1)
    2. Subspaces
    3. Linear Maps & Kernel
    4. Inner Products & Orthogonality (Pythagorean Theorem!)
-/

namespace LinAlg

class Scalar (F : Type) where
  szero : F
  sone : F
  sadd : F → F → F
  sneg : F → F
  sadd_comm : ∀ a b : F, sadd a b = sadd b a
  sadd_assoc : ∀ a b c : F, sadd (sadd a b) c = sadd a (sadd b c)
  sadd_zero : ∀ a : F, sadd a szero = a
  zero_sadd : ∀ a : F, sadd szero a = a
  sadd_neg : ∀ a : F, sadd a (sneg a) = szero

instance {F : Type} [Scalar F] : OfNat F 0 := ⟨Scalar.szero⟩
instance {F : Type} [Scalar F] : OfNat F 1 := ⟨Scalar.sone⟩
instance {F : Type} [Scalar F] : Add F := ⟨Scalar.sadd⟩
instance {F : Type} [Scalar F] : Neg F := ⟨Scalar.sneg⟩

class VecGroup (V : Type) where
  vzero : V
  vadd : V → V → V
  vneg : V → V
  vadd_comm : ∀ u v : V, vadd u v = vadd v u
  vadd_assoc : ∀ u v w : V, vadd (vadd u v) w = vadd u (vadd v w)
  vadd_zero : ∀ v : V, vadd v vzero = v
  vadd_neg : ∀ v : V, vadd v (vneg v) = vzero

instance {V : Type} [VecGroup V] : OfNat V 0 := ⟨VecGroup.vzero⟩
instance {V : Type} [VecGroup V] : Add V := ⟨VecGroup.vadd⟩
instance {V : Type} [VecGroup V] : Neg V := ⟨VecGroup.vneg⟩

class VecSpace (F : outParam Type) [Scalar F] (V : Type) [VecGroup V] where
  smul : F → V → V
  smul_add : ∀ (c : F) (u v : V), smul c (u + v) = smul c u + smul c v
  add_smul : ∀ (a b : F) (v : V), smul (a + b) v = smul a v + smul b v
  one_smul : ∀ v : V, smul (1 : F) v = v

infixr:73 " • " => VecSpace.smul

/-! ### Subspaces -/

structure Subspace (F : Type) [Scalar F] (V : Type) [VecGroup V] [VecSpace F V] where
  mem : V → Prop
  zero_mem : mem 0
  add_mem : ∀ {u v : V}, mem u → mem v → mem (u + v)
  smul_mem : ∀ (c : F) {v : V}, mem v → mem (c • v)

def subMem {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] (v : V) (W : Subspace F V) : Prop :=
  W.mem v

def subInterMem {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V]
    (v : V) (W1 W2 : Subspace F V) : Prop :=
  W1.mem v ∧ W2.mem v

/-! ### Linear Maps & Kernel -/

structure LinMap (F : Type) [Scalar F] (V : Type) [VecGroup V] [VecSpace F V] where
  toFun : V → V
  map_add : ∀ u v : V, toFun (u + v) = toFun u + toFun v
  map_smul : ∀ (c : F) (v : V), toFun (c • v) = c • toFun v

def applyMap {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] (f : LinMap F V) (v : V) : V :=
  f.toFun v

abbrev inKer {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] (f : LinMap F V) (v : V) : Prop :=
  applyMap f v = (0 : V)

/-! ### Inner Product Spaces -/

class InnerProd (F : outParam Type) [Scalar F] (V : Type) [VecGroup V] [VecSpace F V] where
  inner : V → V → F
  inner_symm : ∀ u v : V, inner u v = inner v u
  inner_add_left : ∀ u v w : V, inner (u + v) w = inner u w + inner v w
  inner_add_right : ∀ u v w : V, inner u (v + w) = inner u v + inner u w
  inner_zero_left : ∀ v : V, inner (0 : V) v = (0 : F)

def normSq {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] [InnerProd F V] (v : V) : F :=
  InnerProd.inner v v

/-! ### Clean Axiom Wrappers -/

theorem sadd_comm {F : Type} [Scalar F] (a b : F) : a + b = b + a := Scalar.sadd_comm a b
theorem sadd_assoc {F : Type} [Scalar F] (a b c : F) : a + b + c = a + (b + c) := Scalar.sadd_assoc a b c
theorem sadd_zero {F : Type} [Scalar F] (a : F) : a + (0 : F) = a := Scalar.sadd_zero a
theorem zero_sadd {F : Type} [Scalar F] (a : F) : (0 : F) + a = a := Scalar.zero_sadd a
theorem sadd_neg {F : Type} [Scalar F] (a : F) : a + -a = (0 : F) := Scalar.sadd_neg a

theorem vadd_comm {V : Type} [VecGroup V] (u v : V) : u + v = v + u := VecGroup.vadd_comm u v
theorem vadd_assoc {V : Type} [VecGroup V] (u v w : V) : u + v + w = u + (v + w) := VecGroup.vadd_assoc u v w
theorem vadd_zero {V : Type} [VecGroup V] (v : V) : v + (0 : V) = v := VecGroup.vadd_zero v
theorem vadd_neg {V : Type} [VecGroup V] (v : V) : v + -v = (0 : V) := VecGroup.vadd_neg v

theorem smul_add {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] (c : F) (u v : V) :
    c • (u + v) = c • u + c • v := VecSpace.smul_add c u v
theorem add_smul {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] (a b : F) (v : V) :
    (a + b) • v = a • v + b • v := VecSpace.add_smul a b v
theorem one_smul {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] (v : V) :
    (1 : F) • v = v := VecSpace.one_smul v

theorem map_add {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] (f : LinMap F V) (u v : V) :
    applyMap f (u + v) = applyMap f u + applyMap f v := f.map_add u v
theorem map_smul {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] (f : LinMap F V) (c : F) (v : V) :
    applyMap f (c • v) = c • applyMap f v := f.map_smul c v

theorem sub_zero_mem {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] (W : Subspace F V) :
    subMem (0 : V) W := W.zero_mem
theorem sub_add_mem {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] (W : Subspace F V)
    {u v : V} (hu : subMem u W) (hv : subMem v W) : subMem (u + v) W := W.add_mem hu hv
theorem sub_smul_mem {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] (W : Subspace F V)
    (c : F) {v : V} (hv : subMem v W) : subMem (c • v) W := W.smul_mem c hv

theorem inner_symm {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] [InnerProd F V] (u v : V) :
    InnerProd.inner u v = InnerProd.inner v u := InnerProd.inner_symm u v
theorem inner_add_left {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] [InnerProd F V] (u v w : V) :
    InnerProd.inner (u + v) w = InnerProd.inner u w + InnerProd.inner v w := InnerProd.inner_add_left u v w
theorem inner_add_right {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] [InnerProd F V] (u v w : V) :
    InnerProd.inner u (v + w) = InnerProd.inner u v + InnerProd.inner u w := InnerProd.inner_add_right u v w
theorem inner_zero_left {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] [InnerProd F V] (v : V) :
    InnerProd.inner (0 : V) v = (0 : F) := InnerProd.inner_zero_left v
theorem normSq_def {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] [InnerProd F V] (v : V) :
    normSq v = InnerProd.inner v v := rfl

theorem vadd_left_congr {V : Type} [VecGroup V] (k : V) {u v : V} (h : u = v) :
    k + u = k + v := by rewrite [h]; rfl

/-! ### Proved Theorems Across All 4 Linear Algebra Worlds -/

theorem vec_zero_add {V : Type} [VecGroup V] (v : V) : (0 : V) + v = v := by
  rewrite [vadd_comm, vadd_zero]; rfl

theorem neg_vadd {V : Type} [VecGroup V] (v : V) : -v + v = (0 : V) := by
  rewrite [vadd_comm, vadd_neg]; rfl

theorem vec_add_left_cancel {V : Type} [VecGroup V] (u v w : V) (h : u + v = u + w) : v = w := by
  have h2 := vadd_left_congr (-u) h
  rewrite [← vadd_assoc, ← vadd_assoc, neg_vadd, vec_zero_add, vec_zero_add] at h2
  exact h2

theorem vec_zero_unique {V : Type} [VecGroup V] (v z : V) (h : v + z = v) : z = (0 : V) := by
  apply vec_add_left_cancel v z (0 : V)
  rewrite [vadd_zero]; exact h

theorem vec_neg_unique {V : Type} [VecGroup V] (u v : V) (h : u + v = (0 : V)) : v = -u := by
  apply vec_add_left_cancel u v (-u)
  rewrite [vadd_neg]; exact h

theorem zero_smul_vec {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] (v : V) :
    (0 : F) • v = (0 : V) := by
  apply vec_zero_unique ((0 : F) • v) ((0 : F) • v)
  rewrite [← add_smul, zero_sadd]; rfl

theorem smul_zero_vec {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] (c : F) :
    c • (0 : V) = (0 : V) := by
  apply vec_zero_unique (c • (0 : V)) (c • (0 : V))
  rewrite [← smul_add, vadd_zero]; rfl

theorem linmap_zero {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] (f : LinMap F V) :
    applyMap f (0 : V) = (0 : V) := by
  apply vec_zero_unique (applyMap f (0 : V)) (applyMap f (0 : V))
  rewrite [← map_add, vadd_zero]; rfl

theorem linmap_neg {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] (f : LinMap F V) (v : V) :
    applyMap f (-v) = -(applyMap f v) := by
  apply vec_neg_unique (applyMap f v) (applyMap f (-v))
  rewrite [← map_add, vadd_neg, linmap_zero]; rfl

theorem inner_zero_right {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] [InnerProd F V] (v : V) :
    InnerProd.inner v (0 : V) = (0 : F) := by
  rewrite [inner_symm, inner_zero_left]; rfl

theorem ortho_symm {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] [InnerProd F V] (u v : V)
    (h : InnerProd.inner u v = (0 : F)) : InnerProd.inner v u = (0 : F) := by
  rewrite [inner_symm]; exact h

theorem pythagoras {F V : Type} [Scalar F] [VecGroup V] [VecSpace F V] [InnerProd F V] (u v : V)
    (h : InnerProd.inner u v = (0 : F)) : normSq (u + v) = normSq u + normSq v := by
  rewrite [normSq_def, normSq_def, normSq_def]
  rewrite [inner_add_left, inner_add_right, inner_add_right]
  rewrite [h, ortho_symm u v h, sadd_zero, zero_sadd]
  rfl

/-! ### Concrete Non-Trivial Consistency Model (`Int`, 1 ≠ 0) -/

/-- Non-trivial concrete model (`Int`) proving the `Scalar`, `VecGroup`, `VecSpace`,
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
