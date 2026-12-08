/-
  ProofScratch.Packs.SetTheory
  Game Pack 2: Set Theory Game (5 Worlds, 24 Levels).
  Clean-room zero-Mathlib predicate-set curriculum (MySet U := U → Prop).
  Topic progression inspired by Daniel J. Velleman's "How to Prove It" and
  djvelleman/STG4 (GPL-3.0); no STG4 source code or prose is copied.
-/
import ProofScratch.SetTheory
import ProofScratch.GameSchema

namespace ProofScratch.Packs.SetTheoryPack

open SetGame

set_option linter.unusedVariables false

-- 1. Subset World (5)
def p_set_1_1 : Prop := ∀ (U : Type) (x : U) (A : MySet U) (h : x ∈ A), x ∈ A
def p_set_1_2 : Prop := ∀ (U : Type) (A : MySet U), A ⊆ A
def p_set_1_3 : Prop := ∀ (U : Type) (A B C : MySet U) (h1 : A ⊆ B) (h2 : B ⊆ C), A ⊆ C
def p_set_1_4 : Prop := ∀ (U : Type) (A B : MySet U) (h1 : A ⊆ B) (h2 : B ⊆ A), A = B
def p_set_1_5 : Prop := ∀ (U : Type) (A : MySet U), (∅ : MySet U) ⊆ A

-- 2. Complement World (5)
def p_set_2_1 : Prop := ∀ (U : Type) (x : U) (A : MySet U) (h : x ∉ A), x ∈ Aᶜ
def p_set_2_2 : Prop := ∀ (U : Type) (A B : MySet U) (h : A ⊆ B), Bᶜ ⊆ Aᶜ
def p_set_2_3 : Prop := ∀ (U : Type) (A : MySet U), A ⊆ Aᶜᶜ
def p_set_2_4 : Prop := ∀ (U : Type) (A : MySet U), Aᶜᶜ ⊆ A
def p_set_2_5 : Prop := ∀ (U : Type) (A : MySet U), Aᶜᶜ = A

-- 3. Intersection World (5)
def p_set_3_1 : Prop := ∀ (U : Type) (A B : MySet U), A ∩ B ⊆ A
def p_set_3_2 : Prop := ∀ (U : Type) (A B : MySet U), A ∩ B ⊆ B
def p_set_3_3 : Prop := ∀ (U : Type) (A B C : MySet U) (h1 : A ⊆ B) (h2 : A ⊆ C), A ⊆ B ∩ C
def p_set_3_4 : Prop := ∀ (U : Type) (A B : MySet U), A ∩ B = B ∩ A
def p_set_3_5 : Prop := ∀ (U : Type) (A B C : MySet U), (A ∩ B) ∩ C = A ∩ (B ∩ C)

-- 4. Union World (5)
def p_set_4_1 : Prop := ∀ (U : Type) (A B : MySet U), A ⊆ A ∪ B
def p_set_4_2 : Prop := ∀ (U : Type) (A B : MySet U), B ⊆ A ∪ B
def p_set_4_3 : Prop := ∀ (U : Type) (A B C : MySet U) (h1 : A ⊆ C) (h2 : B ⊆ C), A ∪ B ⊆ C
def p_set_4_4 : Prop := ∀ (U : Type) (A B : MySet U), A ∪ B = B ∪ A
def p_set_4_5 : Prop := ∀ (U : Type) (A B C : MySet U), (A ∪ B) ∪ C = A ∪ (B ∪ C)

-- 5. De Morgan & Distributivity World (4)
def p_set_5_1 : Prop := ∀ (U : Type) (A B : MySet U), (A ∪ B)ᶜ = Aᶜ ∩ Bᶜ
def p_set_5_2 : Prop := ∀ (U : Type) (A B : MySet U), (A ∩ B)ᶜ = Aᶜ ∪ Bᶜ
def p_set_5_3 : Prop := ∀ (U : Type) (A B C : MySet U), A ∩ (B ∪ C) = (A ∩ B) ∪ (A ∩ C)
def p_set_5_4 : Prop := ∀ (U : Type) (A B C : MySet U), A ∪ (B ∩ C) = (A ∪ B) ∩ (A ∪ C)

def setRules : List RuleMeta := [
  { id := "subset_antisymm", constName := ``SetGame.subset_antisymm, label := "subset_antisymm", statement := "A ⊆ B → B ⊆ A → A = B", arity := 2, category := "axiom" },
  { id := "mem_inter_iff", constName := ``SetGame.mem_inter_iff, label := "mem_inter_iff", statement := "x ∈ A ∩ B ↔ x ∈ A ∧ x ∈ B", arity := 3, category := "axiom" },
  { id := "mem_union_iff", constName := ``SetGame.mem_union_iff, label := "mem_union_iff", statement := "x ∈ A ∪ B ↔ x ∈ A ∨ x ∈ B", arity := 3, category := "axiom" },
  { id := "mem_compl_iff", constName := ``SetGame.mem_compl_iff, label := "mem_compl_iff", statement := "x ∈ Aᶜ ↔ x ∉ A", arity := 2, category := "axiom" },
  { id := "mem_empty_iff", constName := ``SetGame.mem_empty_iff, label := "mem_empty_iff", statement := "x ∈ ∅ ↔ False", arity := 1, category := "axiom" },
  { id := "by_contra_mem", constName := ``SetGame.by_contra_mem, label := "by_contra_mem", statement := "(x ∉ A → False) → x ∈ A", arity := 1, category := "axiom" },
  { id := "mem_or_not_mem", constName := ``SetGame.mem_or_not_mem, label := "mem_or_not_mem", statement := "x ∈ A ∨ x ∉ A", arity := 2, category := "axiom" },
  { id := "subset_refl", constName := ``SetGame.subset_refl, label := "subset_refl", statement := "A ⊆ A", arity := 1 },
  { id := "subset_trans", constName := ``SetGame.subset_trans, label := "subset_trans", statement := "A ⊆ B → B ⊆ C → A ⊆ C", arity := 2 },
  { id := "empty_subset", constName := ``SetGame.empty_subset, label := "empty_subset", statement := "∅ ⊆ A", arity := 1 },
  { id := "compl_subset_compl", constName := ``SetGame.compl_subset_compl, label := "compl_subset_compl", statement := "A ⊆ B → Bᶜ ⊆ Aᶜ", arity := 1 },
  { id := "subset_compl_compl", constName := ``SetGame.subset_compl_compl, label := "subset_compl_compl", statement := "A ⊆ Aᶜᶜ", arity := 1 },
  { id := "compl_compl_subset", constName := ``SetGame.compl_compl_subset, label := "compl_compl_subset", statement := "Aᶜᶜ ⊆ A", arity := 1 },
  { id := "compl_compl", constName := ``SetGame.compl_compl, label := "compl_compl", statement := "Aᶜᶜ = A", arity := 1 },
  { id := "inter_subset_left", constName := ``SetGame.inter_subset_left, label := "inter_subset_left", statement := "A ∩ B ⊆ A", arity := 2 },
  { id := "inter_subset_right", constName := ``SetGame.inter_subset_right, label := "inter_subset_right", statement := "A ∩ B ⊆ B", arity := 2 },
  { id := "subset_inter", constName := ``SetGame.subset_inter, label := "subset_inter", statement := "A ⊆ B → A ⊆ C → A ⊆ B ∩ C", arity := 2 },
  { id := "inter_comm", constName := ``SetGame.inter_comm, label := "inter_comm", statement := "A ∩ B = B ∩ A", arity := 2 },
  { id := "inter_assoc", constName := ``SetGame.inter_assoc, label := "inter_assoc", statement := "(A ∩ B) ∩ C = A ∩ (B ∩ C)", arity := 3 },
  { id := "subset_union_left", constName := ``SetGame.subset_union_left, label := "subset_union_left", statement := "A ⊆ A ∪ B", arity := 2 },
  { id := "subset_union_right", constName := ``SetGame.subset_union_right, label := "subset_union_right", statement := "B ⊆ A ∪ B", arity := 2 },
  { id := "union_subset", constName := ``SetGame.union_subset, label := "union_subset", statement := "A ⊆ C → B ⊆ C → A ∪ B ⊆ C", arity := 2 },
  { id := "union_comm", constName := ``SetGame.union_comm, label := "union_comm", statement := "A ∪ B = B ∪ A", arity := 2 },
  { id := "union_assoc", constName := ``SetGame.union_assoc, label := "union_assoc", statement := "(A ∪ B) ∪ C = A ∪ (B ∪ C)", arity := 3 },
  { id := "compl_union", constName := ``SetGame.compl_union, label := "compl_union", statement := "(A ∪ B)ᶜ = Aᶜ ∩ Bᶜ", arity := 2 },
  { id := "compl_inter", constName := ``SetGame.compl_inter, label := "compl_inter", statement := "(A ∩ B)ᶜ = Aᶜ ∪ Bᶜ", arity := 2 },
  { id := "inter_union_distrib", constName := ``SetGame.inter_union_distrib, label := "inter_union_distrib", statement := "A ∩ (B ∪ C) = (A ∩ B) ∪ (A ∩ C)", arity := 3 }
]

private def setBase : List String :=
  ["subset_antisymm", "mem_inter_iff", "mem_union_iff", "mem_compl_iff", "mem_empty_iff", "by_contra_mem", "mem_or_not_mem"]

private def subDone : List String := setBase ++ ["subset_refl", "subset_trans", "empty_subset"]
private def compDone : List String := subDone ++ ["compl_subset_compl", "subset_compl_compl", "compl_compl_subset", "compl_compl"]
private def interDone : List String := compDone ++ ["inter_subset_left", "inter_subset_right", "subset_inter", "inter_comm", "inter_assoc"]
private def unionDone : List String := interDone ++ ["subset_union_left", "subset_union_right", "union_subset", "union_comm", "union_assoc"]

def subsetWorld : WorldSpec := {
  id := "subset", title := "Subset World", shortTitle := "Subsets"
  description := "Learn set membership ∈, subset inclusion ⊆, and extensionality."
  icon := "⭕", tier := 0, requires := []
  levels := [
    {
      packId := "set_theory", worldId := "subset", id := 1, slug := "L1"
      title := "Membership exact", subtitle := "Close the goal with exact when x ∈ A is already assumed."
      propName := ``p_set_1_1, binderNames := [`U, `x, `A, `h]
      allowedTactics := ["exact"], allowedRules := []
      unlockBanner := "Unlocked: exact on set membership"
      hint := "Snap exact h."
    },
    {
      packId := "set_theory", worldId := "subset", id := 2, slug := "L2"
      title := "subset_refl", subtitle := "A ⊆ A means ∀ x, x ∈ A → x ∈ A. Pull x and h into scope with intro."
      propName := ``p_set_1_2, ownTheoremName := some ``SetGame.subset_refl, binderNames := [`U, `A]
      allowedTactics := ["intro", "exact"], allowedRules := []
      unlockBanner := "Unlocked: intro block"
      hint := "Snap intro twice (for x and h), then exact h."
    },
    {
      packId := "set_theory", worldId := "subset", id := 3, slug := "L3"
      title := "subset_trans", subtitle := "Chain two subset inclusions A ⊆ B and B ⊆ C."
      propName := ``p_set_1_3, ownTheoremName := some ``SetGame.subset_trans, binderNames := [`U, `A, `B, `C, `h1, `h2]
      allowedTactics := ["intro", "apply", "exact"], allowedRules := ["subset_refl"]
      unlockBanner := "Unlocked: apply block"
      hint := "Snap intro x, intro hx, apply h2, apply h1, and exact hx."
    },
    {
      packId := "set_theory", worldId := "subset", id := 4, slug := "L4"
      title := "Set Equality", subtitle := "Two sets are equal if each is a subset of the other."
      propName := ``p_set_1_4, binderNames := [`U, `A, `B, `h1, `h2]
      allowedTactics := ["intro", "apply", "exact"], allowedRules := ["subset_antisymm", "subset_refl", "subset_trans"]
      unlockBanner := "Unlocked: subset_antisymm"
      hint := "Snap exact subset_antisymm h1 h2."
    },
    {
      packId := "set_theory", worldId := "subset", id := 5, slug := "L5", isBoss := true
      title := "Boss: empty_subset", subtitle := "The empty set ∅ is a subset of every set A."
      propName := ``p_set_1_5, ownTheoremName := some ``SetGame.empty_subset, binderNames := [`U, `A]
      allowedTactics := ["intro", "cases", "exact", "contradiction"], allowedRules := ["subset_antisymm", "mem_empty_iff"]
      unlockBanner := "Unlocked: cases (on ∅ / False)"
      hint := "Snap intro x, intro h, then cases h (since x ∈ ∅ is False)."
    }
  ]
}

def complementWorld : WorldSpec := {
  id := "complement", title := "Complement World", shortTitle := "Complements"
  description := "Reason about Aᶜ, negation, and double complement Aᶜᶜ = A."
  icon := "🌗", tier := 1, requires := ["subset"]
  levels := [
    {
      packId := "set_theory", worldId := "complement", id := 1, slug := "L1"
      title := "Inside a Complement", subtitle := "x ∈ Aᶜ is definitionally x ∉ A."
      propName := ``p_set_2_1, binderNames := [`U, `x, `A, `h]
      allowedTactics := ["exact", "rw"], allowedRules := subDone
      allowAtHyp := true
      unlockBanner := "Unlocked: mem_compl_iff"
      hint := "Snap exact h."
    },
    {
      packId := "set_theory", worldId := "complement", id := 2, slug := "L2"
      title := "compl_subset_compl", subtitle := "Complements reverse subset inclusion: A ⊆ B → Bᶜ ⊆ Aᶜ."
      propName := ``p_set_2_2, ownTheoremName := some ``SetGame.compl_subset_compl, binderNames := [`U, `A, `B, `h]
      allowedTactics := ["intro", "apply", "exact", "rw"], allowedRules := subDone
      allowAtHyp := true
      unlockBanner := "Practice: intro on negation (x ∈ Aᶜ → x ∈ A → False)"
      hint := "Snap intro x, intro hnb, intro ha, apply hnb, apply h, and exact ha."
    },
    {
      packId := "set_theory", worldId := "complement", id := 3, slug := "L3"
      title := "subset_compl_compl", subtitle := "Every set is contained in its double complement."
      propName := ``p_set_2_3, ownTheoremName := some ``SetGame.subset_compl_compl, binderNames := [`U, `A]
      allowedTactics := ["intro", "apply", "exact"], allowedRules := subDone ++ ["compl_subset_compl"]
      unlockBanner := "Unlocked: compl_subset_compl"
      hint := "Snap intro x, intro ha, intro hna, apply hna, and exact ha."
    },
    {
      packId := "set_theory", worldId := "complement", id := 4, slug := "L4"
      title := "compl_compl_subset", subtitle := "Prove Aᶜᶜ ⊆ A by contradiction with by_contra_mem."
      propName := ``p_set_2_4, ownTheoremName := some ``SetGame.compl_compl_subset, binderNames := [`U, `A]
      allowedTactics := ["intro", "apply", "exact"], allowedRules := subDone ++ ["compl_subset_compl", "subset_compl_compl"]
      unlockBanner := "Unlocked: by_contra_mem"
      hint := "Snap intro x, intro h, apply by_contra_mem, and exact h."
    },
    {
      packId := "set_theory", worldId := "complement", id := 5, slug := "L5", isBoss := true
      title := "Boss: compl_compl", subtitle := "Prove Aᶜᶜ = A with subset_antisymm."
      propName := ``p_set_2_5, ownTheoremName := some ``SetGame.compl_compl, binderNames := [`U, `A]
      allowedTactics := ["apply", "exact"], allowedRules := subDone ++ ["compl_subset_compl", "subset_compl_compl", "compl_compl_subset"]
      unlockBanner := "Unlocked: compl_compl_subset"
      hint := "Snap exact subset_antisymm (compl_compl_subset A) (subset_compl_compl A)."
    }
  ]
}

def intersectionWorld : WorldSpec := {
  id := "intersection", title := "Intersection World", shortTitle := "Intersection ∩"
  description := "Build and unpack conjunctions with constructor and cases to prove intersection laws."
  icon := "∩", tier := 1, requires := ["subset"]
  levels := [
    {
      packId := "set_theory", worldId := "intersection", id := 1, slug := "L1"
      title := "inter_subset_left", subtitle := "Unpack x ∈ A ∩ B with flat cases."
      propName := ``p_set_3_1, ownTheoremName := some ``SetGame.inter_subset_left, binderNames := [`U, `A, `B]
      allowedTactics := ["intro", "cases", "exact"], allowedRules := compDone
      unlockBanner := "Unlocked: flat cases unpack on A ∩ B (∧)"
      hint := "Snap intro x, intro h, cases h (gives h1 : x ∈ A, h2 : x ∈ B), then exact h1."
    },
    {
      packId := "set_theory", worldId := "intersection", id := 2, slug := "L2"
      title := "inter_subset_right", subtitle := "Extract the right side of A ∩ B."
      propName := ``p_set_3_2, ownTheoremName := some ``SetGame.inter_subset_right, binderNames := [`U, `A, `B]
      allowedTactics := ["intro", "cases", "exact"], allowedRules := compDone ++ ["inter_subset_left"]
      unlockBanner := "Unlocked: inter_subset_left"
      hint := "Snap intro x, intro h, cases h, and exact h2."
    },
    {
      packId := "set_theory", worldId := "intersection", id := 3, slug := "L3"
      title := "subset_inter", subtitle := "Split x ∈ B ∩ C into two branches with constructor."
      propName := ``p_set_3_3, ownTheoremName := some ``SetGame.subset_inter, binderNames := [`U, `A, `B, `C, `h1, `h2]
      allowedTactics := ["intro", "constructor", "apply", "exact"], allowedRules := compDone ++ ["inter_subset_left", "inter_subset_right"]
      unlockBanner := "Unlocked: C-shaped constructor block"
      hint := "Snap intro x, intro hx, constructor. In the left branch apply h1 and exact hx; in the right branch apply h2 and exact hx."
    },
    {
      packId := "set_theory", worldId := "intersection", id := 4, slug := "L4"
      title := "inter_comm", subtitle := "Prove A ∩ B = B ∩ A."
      propName := ``p_set_3_4, ownTheoremName := some ``SetGame.inter_comm, binderNames := [`U, `A, `B]
      allowedTactics := ["intro", "cases", "constructor", "apply", "exact"]
      allowedRules := compDone ++ ["inter_subset_left", "inter_subset_right", "subset_inter"]
      unlockBanner := "Unlocked: subset_inter"
      hint := "Apply subset_antisymm, then combine subset_inter with inter_subset_right and inter_subset_left."
    },
    {
      packId := "set_theory", worldId := "intersection", id := 5, slug := "L5", isBoss := true
      title := "Boss: inter_assoc", subtitle := "Prove (A ∩ B) ∩ C = A ∩ (B ∩ C)."
      propName := ``p_set_3_5, ownTheoremName := some ``SetGame.inter_assoc, binderNames := [`U, `A, `B, `C]
      allowedTactics := ["intro", "cases", "constructor", "apply", "exact"]
      allowedRules := compDone ++ ["inter_subset_left", "inter_subset_right", "subset_inter", "inter_comm"]
      unlockBanner := "Unlocked: inter_comm"
      hint := "Apply subset_antisymm (two goals). In each direction snap intro x, intro h, unpack with cases, and rebuild with constructor."
    }
  ]
}

def unionWorld : WorldSpec := {
  id := "union", title := "Union World", shortTitle := "Union ∪"
  description := "Prove union laws with left, right, and two-branch cases on ∨."
  icon := "∪", tier := 2, requires := ["intersection"]
  levels := [
    {
      packId := "set_theory", worldId := "union", id := 1, slug := "L1"
      title := "subset_union_left", subtitle := "Prove A ⊆ A ∪ B with left."
      propName := ``p_set_4_1, ownTheoremName := some ``SetGame.subset_union_left, binderNames := [`U, `A, `B]
      allowedTactics := ["intro", "left", "exact"], allowedRules := interDone
      unlockBanner := "Unlocked: left block (for ∪)"
      hint := "Snap intro x, intro h, left, and exact h."
    },
    {
      packId := "set_theory", worldId := "union", id := 2, slug := "L2"
      title := "subset_union_right", subtitle := "Prove B ⊆ A ∪ B with right."
      propName := ``p_set_4_2, ownTheoremName := some ``SetGame.subset_union_right, binderNames := [`U, `A, `B]
      allowedTactics := ["intro", "right", "exact"], allowedRules := interDone ++ ["subset_union_left"]
      unlockBanner := "Unlocked: right block (for ∪)"
      hint := "Snap intro x, intro h, right, and exact h."
    },
    {
      packId := "set_theory", worldId := "union", id := 3, slug := "L3"
      title := "union_subset", subtitle := "Split x ∈ A ∪ B into two cases with C-block cases."
      propName := ``p_set_4_3, ownTheoremName := some ``SetGame.union_subset, binderNames := [`U, `A, `B, `C, `h1, `h2]
      allowedTactics := ["intro", "cases", "apply", "exact"], allowedRules := interDone ++ ["subset_union_left", "subset_union_right"]
      unlockBanner := "Unlocked: 2-branch cases on A ∪ B"
      hint := "Snap intro x, intro h, cases h. In the left branch apply h1 and exact h3; in the right branch apply h2 and exact h3."
    },
    {
      packId := "set_theory", worldId := "union", id := 4, slug := "L4"
      title := "union_comm", subtitle := "Prove A ∪ B = B ∪ A."
      propName := ``p_set_4_4, ownTheoremName := some ``SetGame.union_comm, binderNames := [`U, `A, `B]
      allowedTactics := ["intro", "cases", "left", "right", "apply", "exact"]
      allowedRules := interDone ++ ["subset_union_left", "subset_union_right", "union_subset"]
      unlockBanner := "Unlocked: union_subset"
      hint := "Combine subset_antisymm and union_subset with subset_union_right and subset_union_left."
    },
    {
      packId := "set_theory", worldId := "union", id := 5, slug := "L5", isBoss := true
      title := "Boss: union_assoc", subtitle := "Prove (A ∪ B) ∪ C = A ∪ (B ∪ C)."
      propName := ``p_set_4_5, ownTheoremName := some ``SetGame.union_assoc, binderNames := [`U, `A, `B, `C]
      allowedTactics := ["intro", "cases", "left", "right", "apply", "exact"]
      allowedRules := interDone ++ ["subset_union_left", "subset_union_right", "union_subset", "union_comm"]
      unlockBanner := "Unlocked: union_comm"
      hint := "Apply subset_antisymm, then split nested unions with cases and route each element with left and right."
    }
  ]
}

def demorganWorld : WorldSpec := {
  id := "demorgan", title := "De Morgan & Distributivity World", shortTitle := "De Morgan"
  description := "Prove De Morgan's laws and distributivity of ∩ and ∪."
  icon := "🏛️", tier := 3, requires := ["complement", "union"]
  levels := [
    {
      packId := "set_theory", worldId := "demorgan", id := 1, slug := "L1"
      title := "De Morgan I: (A ∪ B)ᶜ", subtitle := "Prove (A ∪ B)ᶜ = Aᶜ ∩ Bᶜ."
      propName := ``p_set_5_1, ownTheoremName := some ``SetGame.compl_union, binderNames := [`U, `A, `B]
      allowedTactics := ["intro", "cases", "constructor", "left", "right", "apply", "exact", "have"]
      allowedRules := unionDone
      unlockBanner := "De Morgan I (constructive)"
      hint := "Apply subset_antisymm. Forward builds Aᶜ ∩ Bᶜ with constructor, apply h, and left/right; backward unpacks ∧ and ∨."
    },
    {
      packId := "set_theory", worldId := "demorgan", id := 2, slug := "L2"
      title := "De Morgan II: (A ∩ B)ᶜ", subtitle := "Prove (A ∩ B)ᶜ = Aᶜ ∪ Bᶜ with excluded middle (mem_or_not_mem)."
      propName := ``p_set_5_2, ownTheoremName := some ``SetGame.compl_inter, binderNames := [`U, `A, `B]
      allowedTactics := ["intro", "cases", "constructor", "left", "right", "apply", "exact", "have"]
      allowedRules := unionDone ++ ["compl_union"]
      unlockBanner := "Tip: have hem := mem_or_not_mem x A, then cases hem"
      hint := "Forward: build have hem := mem_or_not_mem x A and split with cases hem. If x ∈ A go right (show x ∉ B); otherwise go left."
    },
    {
      packId := "set_theory", worldId := "demorgan", id := 3, slug := "L3"
      title := "∩ Distributes Over ∪", subtitle := "Prove A ∩ (B ∪ C) = (A ∩ B) ∪ (A ∩ C)."
      propName := ``p_set_5_3, ownTheoremName := some ``SetGame.inter_union_distrib, binderNames := [`U, `A, `B, `C]
      allowedTactics := ["intro", "cases", "constructor", "left", "right", "apply", "exact"]
      allowedRules := unionDone ++ ["compl_union", "compl_inter"]
      unlockBanner := "Distributivity I"
      hint := "Apply subset_antisymm, then unpack ∩ and ∪ with cases and rebuild with left/right and constructor."
    },
    {
      packId := "set_theory", worldId := "demorgan", id := 4, slug := "L4", isBoss := true
      title := "Boss: ∪ Distributes Over ∩", subtitle := "Prove A ∪ (B ∩ C) = (A ∪ B) ∩ (A ∪ C)."
      propName := ``p_set_5_4, ownTheoremName := some ``SetGame.union_inter_distrib, binderNames := [`U, `A, `B, `C]
      allowedTactics := ["intro", "cases", "constructor", "left", "right", "apply", "exact"]
      allowedRules := unionDone ++ ["compl_union", "compl_inter", "inter_union_distrib"]
      unlockBanner := "Set Theory Final Boss"
      hint := "Apply subset_antisymm. In the reverse direction unpack ∧, then split both ∨ assumptions with nested cases."
    }
  ]
}

def setTheoryPack : GamePack := {
  id := "set_theory"
  title := "Set Theory Game"
  subtitle := "Subsets, complements, unions, intersections, and De Morgan's laws."
  openNamespaces := [`SetGame]
  operators := ["∩", "∪"]
  operatorSpecs := [
    { symbol := "∩", constName := ``SetGame.inter, arity := 2, notationKind := .binaryInfix },
    { symbol := "∪", constName := ``SetGame.union, arity := 2, notationKind := .binaryInfix }
  ]
  hintObjectLabel := "set"
  rules := setRules
  worlds := [subsetWorld, complementWorld, intersectionWorld, unionWorld, demorganWorld]
}

end ProofScratch.Packs.SetTheoryPack
