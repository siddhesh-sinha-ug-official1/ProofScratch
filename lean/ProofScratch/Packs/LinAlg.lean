/-
  ProofScratch.Packs.LinAlg
  Game Pack 4: Linear Algebra Game (4 Worlds, 22 Levels).
    World 1: Vector Spaces (8)
    World 2: Subspaces (5)
    World 3: Linear Maps & Kernel (5)
    World 4: Inner Products & Orthogonality (4)
  Independent zero-Mathlib axiomatic curriculum inspired by Sheldon Axler's
  "Linear Algebra Done Right" and the Duke University MATH+ Linear Algebra Game
  (ZRTMRH/LinearAlgebraGame, MIT; Prof. Colleen Robles, Huiyu Chen, Adam Kern,
  Justin Morrill, Letian Yang, Daniel Zhou, and the 2023 Lean 3 team).
-/
import ProofScratch.LinAlg
import ProofScratch.GameSchema

namespace ProofScratch.Packs.LinAlgPack

open LinAlg

set_option linter.unusedVariables false

-- World 1: Vector Spaces (8)
def prop_la_1 : Prop := ∀ (V : Type) [VecGroup V] (v : V), v + (0 : V) = v + (0 : V)
def prop_la_2 : Prop := ∀ (V : Type) [VecGroup V] (v : V), v + (0 : V) = v
def prop_la_3 : Prop := ∀ (V : Type) [VecGroup V] (v : V), (0 : V) + v = v
def prop_la_4 : Prop := ∀ (V : Type) [VecGroup V] (u v w : V) (h : u + v = u + w), v = w
def prop_la_5 : Prop := ∀ (V : Type) [VecGroup V] (v z : V) (h : v + z = v), z = (0 : V)
def prop_la_6 : Prop := ∀ (ℝ V : Type) [Scalar ℝ] [VecGroup V] [VecSpace ℝ V] (v : V), (0 : ℝ) • v = (0 : V)
def prop_la_7 : Prop := ∀ (ℝ V : Type) [Scalar ℝ] [VecGroup V] [VecSpace ℝ V] (c : ℝ), c • (0 : V) = (0 : V)
def prop_la_8 : Prop := ∀ (V : Type) [VecGroup V] (u v : V) (h : u + v = (0 : V)), v = -u

-- World 2: Subspaces (5)
def prop_sub_1 : Prop := ∀ (ℝ V : Type) [Scalar ℝ] [VecGroup V] [VecSpace ℝ V] (W : Subspace ℝ V), subMem (0 : V) W
def prop_sub_2 : Prop := ∀ (ℝ V : Type) [Scalar ℝ] [VecGroup V] [VecSpace ℝ V] (W : Subspace ℝ V) (u v : V) (hu : subMem u W) (hv : subMem v W), subMem (u + v) W
def prop_sub_3 : Prop := ∀ (ℝ V : Type) [Scalar ℝ] [VecGroup V] [VecSpace ℝ V] (W : Subspace ℝ V) (c : ℝ) (v : V) (hv : subMem v W), subMem (c • v) W
def prop_sub_4 : Prop := ∀ (ℝ V : Type) [Scalar ℝ] [VecGroup V] [VecSpace ℝ V] (W1 W2 : Subspace ℝ V), subInterMem (0 : V) W1 W2
def prop_sub_5 : Prop := ∀ (ℝ V : Type) [Scalar ℝ] [VecGroup V] [VecSpace ℝ V] (W1 W2 : Subspace ℝ V) (u v : V) (hu : subInterMem u W1 W2) (hv : subInterMem v W1 W2), subInterMem (u + v) W1 W2

-- World 3: Linear Maps & Kernel (5)
def prop_map_1 : Prop := ∀ (ℝ V : Type) [Scalar ℝ] [VecGroup V] [VecSpace ℝ V] (f : LinMap ℝ V), applyMap f (0 : V) = (0 : V)
def prop_map_2 : Prop := ∀ (ℝ V : Type) [Scalar ℝ] [VecGroup V] [VecSpace ℝ V] (f : LinMap ℝ V) (v : V), applyMap f (-v) = -(applyMap f v)
def prop_map_3 : Prop := ∀ (ℝ V : Type) [Scalar ℝ] [VecGroup V] [VecSpace ℝ V] (f : LinMap ℝ V) (v : V) (hv : inKer f v), inKer f (-v)
def prop_map_4 : Prop := ∀ (ℝ V : Type) [Scalar ℝ] [VecGroup V] [VecSpace ℝ V] (f : LinMap ℝ V) (u v : V) (hu : applyMap f u = (0 : V)) (hv : applyMap f v = (0 : V)), applyMap f (u + v) = (0 : V)
def prop_map_5 : Prop := ∀ (ℝ V : Type) [Scalar ℝ] [VecGroup V] [VecSpace ℝ V] (f : LinMap ℝ V) (c : ℝ) (v : V) (hv : applyMap f v = (0 : V)), applyMap f (c • v) = (0 : V)

-- World 4: Inner Products & Orthogonality (4)
def prop_ip_1 : Prop := ∀ (ℝ V : Type) [Scalar ℝ] [VecGroup V] [VecSpace ℝ V] [InnerProd ℝ V] (v : V), InnerProd.inner v (0 : V) = (0 : ℝ)
def prop_ip_2 : Prop := ∀ (ℝ V : Type) [Scalar ℝ] [VecGroup V] [VecSpace ℝ V] [InnerProd ℝ V] (u v : V) (h : InnerProd.inner u v = (0 : ℝ)), InnerProd.inner v u = (0 : ℝ)
def prop_ip_3 : Prop := ∀ (ℝ V : Type) [Scalar ℝ] [VecGroup V] [VecSpace ℝ V] [InnerProd ℝ V] (u v : V), InnerProd.inner (u + v) (u + v) = (InnerProd.inner u u + InnerProd.inner u v) + (InnerProd.inner v u + InnerProd.inner v v)
def prop_ip_4 : Prop := ∀ (ℝ V : Type) [Scalar ℝ] [VecGroup V] [VecSpace ℝ V] [InnerProd ℝ V] (u v : V) (h : InnerProd.inner u v = (0 : ℝ)), normSq (u + v) = normSq u + normSq v

def laRules : List RuleMeta := [
  { id := "vadd_zero", constName := ``LinAlg.vadd_zero, label := "vadd_zero", statement := "v + 0 = v", arity := 1, category := "axiom" },
  { id := "vadd_comm", constName := ``LinAlg.vadd_comm, label := "vadd_comm", statement := "u + v = v + u", arity := 2, category := "axiom" },
  { id := "vadd_assoc", constName := ``LinAlg.vadd_assoc, label := "vadd_assoc", statement := "u + v + w = u + (v + w)", arity := 3, category := "axiom" },
  { id := "vadd_neg", constName := ``LinAlg.vadd_neg, label := "vadd_neg", statement := "v + -v = 0", arity := 1, category := "axiom" },
  { id := "vadd_left_congr", constName := ``LinAlg.vadd_left_congr, label := "vadd_left_congr", statement := "u = v → k + u = k + v", arity := 2, category := "axiom" },
  { id := "smul_add", constName := ``LinAlg.smul_add, label := "smul_add", statement := "c • (u + v) = c • u + c • v", arity := 3, category := "axiom" },
  { id := "add_smul", constName := ``LinAlg.add_smul, label := "add_smul", statement := "(a + b) • v = a • v + b • v", arity := 3, category := "axiom" },
  { id := "one_smul", constName := ``LinAlg.one_smul, label := "one_smul", statement := "1 • v = v", arity := 1, category := "axiom" },
  { id := "zero_sadd", constName := ``LinAlg.zero_sadd, label := "zero_sadd", statement := "0 + a = a", arity := 1, category := "axiom" },
  { id := "sadd_zero", constName := ``LinAlg.sadd_zero, label := "sadd_zero", statement := "a + 0 = a", arity := 1, category := "axiom" },
  { id := "map_add", constName := ``LinAlg.map_add, label := "map_add", statement := "f (u + v) = f u + f v", arity := 3, category := "axiom" },
  { id := "map_smul", constName := ``LinAlg.map_smul, label := "map_smul", statement := "f (c • v) = c • f v", arity := 3, category := "axiom" },
  { id := "inKer_iff", constName := ``LinAlg.inKer_iff, label := "inKer_iff", statement := "inKer f v ↔ f v = 0", arity := 2, category := "axiom" },
  { id := "sub_zero_mem", constName := ``LinAlg.sub_zero_mem, label := "sub_zero_mem", statement := "0 ∈ W", arity := 1, category := "axiom" },
  { id := "sub_add_mem", constName := ``LinAlg.sub_add_mem, label := "sub_add_mem", statement := "u ∈ W → v ∈ W → u + v ∈ W", arity := 3, category := "axiom" },
  { id := "sub_smul_mem", constName := ``LinAlg.sub_smul_mem, label := "sub_smul_mem", statement := "v ∈ W → c • v ∈ W", arity := 3, category := "axiom" },
  { id := "inner_symm", constName := ``LinAlg.inner_symm, label := "inner_symm", statement := "⟨u, v⟩ = ⟨v, u⟩", arity := 2, category := "axiom" },
  { id := "inner_add_left", constName := ``LinAlg.inner_add_left, label := "inner_add_left", statement := "⟨u + v, w⟩ = ⟨u, w⟩ + ⟨v, w⟩", arity := 3, category := "axiom" },
  { id := "inner_add_right", constName := ``LinAlg.inner_add_right, label := "inner_add_right", statement := "⟨u, v + w⟩ = ⟨u, v⟩ + ⟨u, w⟩", arity := 3, category := "axiom" },
  { id := "inner_zero_left", constName := ``LinAlg.inner_zero_left, label := "inner_zero_left", statement := "⟨0, v⟩ = 0", arity := 1, category := "axiom" },
  { id := "normSq_def", constName := ``LinAlg.normSq_def, label := "normSq_def", statement := "‖v‖² = ⟨v, v⟩", arity := 1, category := "axiom" },
  -- Proved theorems
  { id := "vec_zero_add", constName := ``LinAlg.vec_zero_add, label := "vec_zero_add", statement := "0 + v = v", arity := 1 },
  { id := "neg_vadd", constName := ``LinAlg.neg_vadd, label := "neg_vadd", statement := "-v + v = 0", arity := 1 },
  { id := "vec_add_left_cancel", constName := ``LinAlg.vec_add_left_cancel, label := "vec_add_left_cancel", statement := "u + v = u + w → v = w", arity := 4 },
  { id := "vec_zero_unique", constName := ``LinAlg.vec_zero_unique, label := "vec_zero_unique", statement := "v + z = v → z = 0", arity := 3 },
  { id := "vec_neg_unique", constName := ``LinAlg.vec_neg_unique, label := "vec_neg_unique", statement := "u + v = 0 → v = -u", arity := 3 },
  { id := "zero_smul_vec", constName := ``LinAlg.zero_smul_vec, label := "zero_smul_vec", statement := "0 • v = 0", arity := 1 },
  { id := "smul_zero_vec", constName := ``LinAlg.smul_zero_vec, label := "smul_zero_vec", statement := "c • 0 = 0", arity := 1 },
  { id := "linmap_zero", constName := ``LinAlg.linmap_zero, label := "linmap_zero", statement := "f 0 = 0", arity := 1 },
  { id := "linmap_neg", constName := ``LinAlg.linmap_neg, label := "linmap_neg", statement := "f (-v) = -(f v)", arity := 2 },
  { id := "inner_zero_right", constName := ``LinAlg.inner_zero_right, label := "inner_zero_right", statement := "⟨v, 0⟩ = 0", arity := 1 },
  { id := "ortho_symm", constName := ``LinAlg.ortho_symm, label := "ortho_symm", statement := "⟨u, v⟩ = 0 → ⟨v, u⟩ = 0", arity := 3 }
]

private def vsDone : List String :=
  ["vadd_zero", "vadd_comm", "vadd_assoc", "vadd_neg", "vadd_left_congr", "smul_add", "add_smul", "one_smul", "zero_sadd", "sadd_zero", "vec_zero_add", "neg_vadd", "vec_add_left_cancel", "vec_zero_unique", "vec_neg_unique", "zero_smul_vec", "smul_zero_vec"]

def vectorSpaceWorld : WorldSpec := {
  id := "vector_spaces", title := "Vector Space World", shortTitle := "Vector Spaces"
  description := "Prove foundational vector space theorems from the axioms."
  icon := "🧭", tier := 0, requires := []
  levels := [
    {
      packId := "linalg", worldId := "vector_spaces", id := 1, slug := "L1"
      title := "Vector Reflexivity", subtitle := "Warm up with rfl in an abstract vector space V."
      propName := ``prop_la_1, binderNames := [`V, `_vg, `v]
      allowedTactics := ["rfl"], allowedRules := []
      allowReverse := false, allowArgs := false
      unlockBanner := "Unlocked: rfl on vectors"
      hint := "Both sides are identical. Click rfl."
    },
    {
      packId := "linalg", worldId := "vector_spaces", id := 2, slug := "L2"
      title := "Zero Vector Identity", subtitle := "Apply the axiom vadd_zero (v + 0 = v)."
      propName := ``prop_la_2, binderNames := [`V, `_vg, `v]
      allowedTactics := ["rfl", "rw"], allowedRules := ["vadd_zero"]
      unlockBanner := "Unlocked: rw & vadd_zero"
      hint := "Rewrite with vadd_zero, then close with rfl."
    },
    {
      packId := "linalg", worldId := "vector_spaces", id := 3, slug := "L3"
      title := "Left Zero Identity", subtitle := "Prove 0 + v = v using commutativity and right identity."
      propName := ``prop_la_3, ownTheoremName := some ``LinAlg.vec_zero_add, binderNames := [`V, `_vg, `v]
      allowedTactics := ["rfl", "rw"], allowedRules := ["vadd_zero", "vadd_comm"]
      unlockBanner := "Unlocked: vadd_comm"
      hint := "Rewrite vadd_comm, then vadd_zero, then rfl."
    },
    {
      packId := "linalg", worldId := "vector_spaces", id := 4, slug := "L4"
      title := "Left Cancellation", subtitle := "Add -u to both sides of u + v = u + w to cancel u."
      propName := ``prop_la_4, ownTheoremName := some ``LinAlg.vec_add_left_cancel, binderNames := [`V, `_vg, `u, `v, `w, `h]
      allowedTactics := ["rfl", "rw", "have", "exact"]
      allowedRules := ["vadd_zero", "vadd_comm", "vadd_assoc", "vadd_neg", "vec_zero_add", "neg_vadd", "vadd_left_congr"]
      allowAtHyp := true
      unlockBanner := "Unlocked: have, exact, rw at h, vadd_left_congr"
      hint := "Build have h2 := vadd_left_congr (-u) h, rewrite ← vadd_assoc twice, neg_vadd, and vec_zero_add twice at h2, then exact h2."
    },
    {
      packId := "linalg", worldId := "vector_spaces", id := 5, slug := "L5"
      title := "Uniqueness of Zero", subtitle := "If v + z = v, then z = 0."
      propName := ``prop_la_5, ownTheoremName := some ``LinAlg.vec_zero_unique, binderNames := [`V, `_vg, `v, `z, `h]
      allowedTactics := ["rfl", "rw", "apply", "exact"]
      allowedRules := ["vadd_zero", "vadd_comm", "vadd_assoc", "vec_zero_add", "vec_add_left_cancel"]
      allowAtHyp := true
      unlockBanner := "Unlocked: apply & vec_add_left_cancel"
      hint := "Snap apply vec_add_left_cancel v z 0, rewrite vadd_zero, then exact h."
    },
    {
      packId := "linalg", worldId := "vector_spaces", id := 6, slug := "L6"
      title := "Zero Scalar Times Vector", subtitle := "Prove 0 • v = 0 from distributivity and uniqueness of zero."
      propName := ``prop_la_6, ownTheoremName := some ``LinAlg.zero_smul_vec, binderNames := [`ℝ, `V, `_sc, `_vg, `_vs, `v]
      allowedTactics := ["rfl", "rw", "apply", "exact"]
      allowedRules := ["vadd_zero", "add_smul", "zero_sadd", "vec_zero_unique"]
      allowAtHyp := true
      unlockBanner := "Unlocked: add_smul, zero_sadd, vec_zero_unique"
      hint := "Snap apply vec_zero_unique (0 • v) (0 • v), rewrite ← add_smul, rewrite zero_sadd, then rfl."
    },
    {
      packId := "linalg", worldId := "vector_spaces", id := 7, slug := "L7"
      title := "Scalar Times Zero Vector", subtitle := "Prove c • 0 = 0."
      propName := ``prop_la_7, ownTheoremName := some ``LinAlg.smul_zero_vec, binderNames := [`ℝ, `V, `_sc, `_vg, `_vs, `c]
      allowedTactics := ["rfl", "rw", "apply", "exact"]
      allowedRules := ["vadd_zero", "smul_add", "add_smul", "zero_sadd", "vec_zero_unique", "zero_smul_vec"]
      allowAtHyp := true
      unlockBanner := "Unlocked: smul_add"
      hint := "Snap apply vec_zero_unique (c • 0) (c • 0), rewrite ← smul_add, rewrite vadd_zero, then rfl."
    },
    {
      packId := "linalg", worldId := "vector_spaces", id := 8, slug := "L8", isBoss := true
      title := "Boss: Uniqueness of Inverses", subtitle := "Prove that if u + v = 0, then v = -u."
      propName := ``prop_la_8, ownTheoremName := some ``LinAlg.vec_neg_unique, binderNames := [`V, `_vg, `u, `v, `h]
      allowedTactics := ["rfl", "rw", "apply", "exact"]
      allowedRules := ["vadd_zero", "vadd_neg", "vec_add_left_cancel", "vec_zero_unique"]
      allowAtHyp := true
      unlockBanner := "Vector Space Boss"
      hint := "Snap apply vec_add_left_cancel u v (-u), rewrite vadd_neg, then exact h."
    }
  ]
}

def subspaceWorld : WorldSpec := {
  id := "subspaces", title := "Subspace World", shortTitle := "Subspaces"
  description := "Prove closure under 0, +, • and that intersections of subspaces are subspaces."
  icon := "🔷", tier := 1, requires := ["vector_spaces"]
  levels := [
    {
      packId := "linalg", worldId := "subspaces", id := 1, slug := "L1"
      title := "Zero in a Subspace", subtitle := "Every subspace W contains the zero vector."
      propName := ``prop_sub_1, binderNames := [`ℝ, `V, `_sc, `_vg, `_vs, `W]
      allowedTactics := ["exact", "apply"], allowedRules := vsDone ++ ["sub_zero_mem"]
      unlockBanner := "Unlocked: sub_zero_mem"
      hint := "Snap exact sub_zero_mem W."
    },
    {
      packId := "linalg", worldId := "subspaces", id := 2, slug := "L2"
      title := "Closure Under Addition", subtitle := "If u, v ∈ W then u + v ∈ W."
      propName := ``prop_sub_2, binderNames := [`ℝ, `V, `_sc, `_vg, `_vs, `W, `u, `v, `hu, `hv]
      allowedTactics := ["exact", "apply"], allowedRules := vsDone ++ ["sub_zero_mem", "sub_add_mem"]
      unlockBanner := "Unlocked: sub_add_mem"
      hint := "Snap exact sub_add_mem W hu hv."
    },
    {
      packId := "linalg", worldId := "subspaces", id := 3, slug := "L3"
      title := "Closure Under Scaling", subtitle := "If v ∈ W then c • v ∈ W."
      propName := ``prop_sub_3, binderNames := [`ℝ, `V, `_sc, `_vg, `_vs, `W, `c, `v, `hv]
      allowedTactics := ["exact", "apply"], allowedRules := vsDone ++ ["sub_zero_mem", "sub_add_mem", "sub_smul_mem"]
      unlockBanner := "Unlocked: sub_smul_mem"
      hint := "Snap exact sub_smul_mem W c hv."
    },
    {
      packId := "linalg", worldId := "subspaces", id := 4, slug := "L4"
      title := "Intersection Contains 0", subtitle := "Split 0 ∈ W1 ∩ W2 with C-block constructor."
      propName := ``prop_sub_4, binderNames := [`ℝ, `V, `_sc, `_vg, `_vs, `W1, `W2]
      allowedTactics := ["constructor", "exact", "apply"], allowedRules := vsDone ++ ["sub_zero_mem", "sub_add_mem", "sub_smul_mem"]
      unlockBanner := "Unlocked: C-block constructor"
      hint := "Snap constructor to split into Branch 1 (exact sub_zero_mem W1) and Branch 2 (exact sub_zero_mem W2)."
    },
    {
      packId := "linalg", worldId := "subspaces", id := 5, slug := "L5", isBoss := true
      title := "Boss: Intersection Closed Under +", subtitle := "Unpack hu and hv with flat cases, then prove u + v ∈ W1 ∩ W2."
      propName := ``prop_sub_5, binderNames := [`ℝ, `V, `_sc, `_vg, `_vs, `W1, `W2, `u, `v, `hu, `hv]
      allowedTactics := ["cases", "constructor", "exact", "apply"]
      allowedRules := vsDone ++ ["sub_zero_mem", "sub_add_mem", "sub_smul_mem"]
      unlockBanner := "Unlocked: flat cases unpack"
      hint := "Snap cases hu, cases hv, constructor; left branch exact sub_add_mem W1 h1 h3, right branch exact sub_add_mem W2 h2 h4."
    }
  ]
}

def linearMapsWorld : WorldSpec := {
  id := "linear_maps", title := "Linear Maps & Kernel World", shortTitle := "Linear Maps"
  description := "Prove linear maps preserve 0 and negatives, and that ker(f) is a subspace."
  icon := "🎯", tier := 1, requires := ["vector_spaces"]
  levels := [
    {
      packId := "linalg", worldId := "linear_maps", id := 1, slug := "L1"
      title := "Linear Maps Preserve Zero", subtitle := "Prove f 0 = 0 using map_add and vec_zero_unique."
      propName := ``prop_map_1, ownTheoremName := some ``LinAlg.linmap_zero, binderNames := [`ℝ, `V, `_sc, `_vg, `_vs, `f]
      allowedTactics := ["rfl", "rw", "apply", "exact"], allowedRules := vsDone ++ ["map_add"]
      unlockBanner := "Unlocked: map_add"
      hint := "Snap apply vec_zero_unique (applyMap f 0) (applyMap f 0), rewrite ← map_add, rewrite vadd_zero, then rfl."
    },
    {
      packId := "linalg", worldId := "linear_maps", id := 2, slug := "L2"
      title := "Linear Maps Preserve Negatives", subtitle := "Prove f (-v) = -(f v)."
      propName := ``prop_map_2, ownTheoremName := some ``LinAlg.linmap_neg, binderNames := [`ℝ, `V, `_sc, `_vg, `_vs, `f, `v]
      allowedTactics := ["rfl", "rw", "apply", "exact"], allowedRules := vsDone ++ ["map_add", "linmap_zero"]
      unlockBanner := "Unlocked: linmap_zero"
      hint := "Snap apply vec_neg_unique (applyMap f v) (applyMap f (-v)), rewrite ← map_add, rewrite vadd_neg, rewrite linmap_zero, then rfl."
    },
    {
      packId := "linalg", worldId := "linear_maps", id := 3, slug := "L3"
      title := "Kernel Closed Under Negation", subtitle := "If v is in ker(f), prove that -v is also in ker(f)."
      propName := ``prop_map_3, binderNames := [`ℝ, `V, `_sc, `_vg, `_vs, `f, `v, `hv]
      allowedTactics := ["rfl", "rw", "apply", "exact"]
      allowedRules := vsDone ++ ["map_add", "linmap_zero", "linmap_neg", "inKer_iff"]
      allowAtHyp := true
      unlockBanner := "Unlocked: inKer_iff (inKer f v ↔ f v = 0)"
      hint := "Rewrite inKer_iff in the goal and at hv, rewrite linmap_neg and hv, then apply vec_zero_unique 0 (-0), rewrite vadd_neg, and finish with rfl."
    },
    {
      packId := "linalg", worldId := "linear_maps", id := 4, slug := "L4"
      title := "Kernel Closed Under +", subtitle := "If f u = 0 and f v = 0, then f (u + v) = 0."
      propName := ``prop_map_4, binderNames := [`ℝ, `V, `_sc, `_vg, `_vs, `f, `u, `v, `hu, `hv]
      allowedTactics := ["rfl", "rw", "exact"], allowedRules := vsDone ++ ["map_add", "map_smul", "linmap_zero", "linmap_neg"]
      unlockBanner := "Kernel Subspace Step 2"
      hint := "Rewrite map_add, hu, hv, and vadd_zero, then close with rfl."
    },
    {
      packId := "linalg", worldId := "linear_maps", id := 5, slug := "L5", isBoss := true
      title := "Boss: Kernel Closed Under •", subtitle := "If f v = 0, then f (c • v) = 0, showing ker(f) is closed under scaling."
      propName := ``prop_map_5, binderNames := [`ℝ, `V, `_sc, `_vg, `_vs, `f, `c, `v, `hv]
      allowedTactics := ["rfl", "rw", "exact"], allowedRules := vsDone ++ ["map_add", "map_smul", "linmap_zero", "linmap_neg"]
      unlockBanner := "Unlocked: map_smul"
      hint := "Rewrite map_smul, hv, and smul_zero_vec, then close with rfl."
    }
  ]
}

def innerProdWorld : WorldSpec := {
  id := "inner_products", title := "Inner Product & Orthogonality World", shortTitle := "Inner Products"
  description := "Unlock ⟨u, v⟩ bilinearity and prove the Pythagorean Theorem."
  icon := "📐", tier := 2, requires := ["subspaces", "linear_maps"]
  levels := [
    {
      packId := "linalg", worldId := "inner_products", id := 1, slug := "L1"
      title := "Zero on the Right", subtitle := "Prove ⟨v, 0⟩ = 0 from symmetry and ⟨0, v⟩ = 0."
      propName := ``prop_ip_1, ownTheoremName := some ``LinAlg.inner_zero_right, binderNames := [`ℝ, `V, `_sc, `_vg, `_vs, `_ip, `v]
      allowedTactics := ["rfl", "rw"], allowedRules := vsDone ++ ["inner_symm", "inner_zero_left"]
      unlockBanner := "Unlocked: inner_symm & inner_zero_left"
      hint := "Rewrite inner_symm, rewrite inner_zero_left, then rfl."
    },
    {
      packId := "linalg", worldId := "inner_products", id := 2, slug := "L2"
      title := "Orthogonality is Symmetric", subtitle := "If ⟨u, v⟩ = 0 then ⟨v, u⟩ = 0."
      propName := ``prop_ip_2, ownTheoremName := some ``LinAlg.ortho_symm, binderNames := [`ℝ, `V, `_sc, `_vg, `_vs, `_ip, `u, `v, `h]
      allowedTactics := ["rfl", "rw", "exact"], allowedRules := vsDone ++ ["inner_symm", "inner_zero_left", "inner_zero_right"]
      unlockBanner := "Unlocked: inner_zero_right"
      hint := "Rewrite inner_symm, then exact h."
    },
    {
      packId := "linalg", worldId := "inner_products", id := 3, slug := "L3"
      title := "Expanding ⟨u + v, u + v⟩", subtitle := "Expand the squared norm using bilinearity (inner_add_left and inner_add_right)."
      propName := ``prop_ip_3, binderNames := [`ℝ, `V, `_sc, `_vg, `_vs, `_ip, `u, `v]
      allowedTactics := ["rfl", "rw"], allowedRules := vsDone ++ ["inner_symm", "inner_add_left", "inner_add_right", "inner_zero_left", "inner_zero_right", "ortho_symm"]
      unlockBanner := "Unlocked: inner_add_left & inner_add_right"
      hint := "Rewrite inner_add_left, then inner_add_right twice, then rfl."
    },
    {
      packId := "linalg", worldId := "inner_products", id := 4, slug := "L4", isBoss := true
      title := "Boss: Pythagorean Theorem", subtitle := "If ⟨u, v⟩ = 0, prove ‖u + v‖² = ‖u‖² + ‖v‖²."
      propName := ``prop_ip_4, ownTheoremName := some ``LinAlg.pythagoras, binderNames := [`ℝ, `V, `_sc, `_vg, `_vs, `_ip, `u, `v, `h]
      allowedTactics := ["rfl", "rw"], allowedRules := vsDone ++ ["inner_symm", "inner_add_left", "inner_add_right", "inner_zero_left", "inner_zero_right", "ortho_symm", "normSq_def"]
      unlockBanner := "Unlocked: normSq_def"
      hint := "Expand normSq_def three times, rewrite inner_add_left and inner_add_right twice, rewrite h and ortho_symm u v h, clean zeros with sadd_zero and zero_sadd, then rfl."
    }
  ]
}

def linalgPack : GamePack := {
  id := "linalg"
  title := "Linear Algebra Game"
  subtitle := "Vector spaces, subspaces, linear maps, kernels, and inner products."
  openNamespaces := [`LinAlg]
  operators := ["+", "-", "•", "applyMap"]
  operatorSpecs := [
    { symbol := "+", constName := ``HAdd.hAdd, arity := 2, notationKind := .binaryInfix },
    { symbol := "-", constName := ``Neg.neg, arity := 1, notationKind := .unaryPrefix },
    { symbol := "•", constName := ``LinAlg.VecSpace.smul, arity := 2, notationKind := .binaryInfix, leanRenderName := some "VecSpace.smul" },
    { symbol := "applyMap", constName := ``LinAlg.applyMap, arity := 2, notationKind := .fnApp }
  ]
  hintObjectLabel := "vector or scalar"
  rules := laRules
  worlds := [vectorSpaceWorld, subspaceWorld, linearMapsWorld, innerProdWorld]
}

end ProofScratch.Packs.LinAlgPack
