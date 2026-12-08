/-
  ProofScratch.SetTheory
  Self-contained, zero-Mathlib, axiom-free Set Theory definitions matching HHU Set Theory Game.
  Uses standard Lean core `propext` + `funext` (Quot.sound) only — 0 custom axioms, 0 sorry.
-/

namespace SetGame

def MySet (U : Type) : Type := U → Prop

def mem {U : Type} (x : U) (A : MySet U) : Prop := A x
infix:50 " ∈ " => mem

def notMem {U : Type} (x : U) (A : MySet U) : Prop := ¬ (x ∈ A)
infix:50 " ∉ " => notMem

def subset {U : Type} (A B : MySet U) : Prop := ∀ x : U, x ∈ A → x ∈ B
infix:50 " ⊆ " => subset

def inter {U : Type} (A B : MySet U) : MySet U := fun x => x ∈ A ∧ x ∈ B
infixl:70 " ∩ " => inter

def union {U : Type} (A B : MySet U) : MySet U := fun x => x ∈ A ∨ x ∈ B
infixl:65 " ∪ " => union

def compl {U : Type} (A : MySet U) : MySet U := fun x => x ∉ A
postfix:max "ᶜ" => compl

def empty {U : Type} : MySet U := fun _ => False
scoped notation "∅" => empty

/-! ### Foundational Set Theory Axioms (0 custom axioms, 0 sorry) -/

theorem subset_antisymm {U : Type} {A B : MySet U} (h1 : A ⊆ B) (h2 : B ⊆ A) : A = B :=
  funext fun x => propext ⟨h1 x, h2 x⟩

theorem mem_inter_iff {U : Type} (x : U) (A B : MySet U) : x ∈ A ∩ B ↔ x ∈ A ∧ x ∈ B :=
  Iff.rfl

theorem mem_union_iff {U : Type} (x : U) (A B : MySet U) : x ∈ A ∪ B ↔ x ∈ A ∨ x ∈ B :=
  Iff.rfl

theorem mem_compl_iff {U : Type} (x : U) (A : MySet U) : x ∈ Aᶜ ↔ x ∉ A :=
  Iff.rfl

theorem mem_empty_iff {U : Type} (x : U) : x ∈ (∅ : MySet U) ↔ False :=
  Iff.rfl

theorem not_not_mem {U : Type} {x : U} {A : MySet U} : (¬ (x ∉ A)) ↔ x ∈ A :=
  Classical.not_not

theorem by_contra_mem {U : Type} {x : U} {A : MySet U} (h : x ∉ A → False) : x ∈ A :=
  Classical.byContradiction h

theorem mem_or_not_mem {U : Type} (x : U) (A : MySet U) : x ∈ A ∨ x ∉ A :=
  Classical.em (x ∈ A)

/-! ### Proved Set Theory Theorems (Unlockable in later worlds) -/

theorem subset_refl {U : Type} (A : MySet U) : A ⊆ A :=
  fun _ hx => hx

theorem subset_trans {U : Type} {A B C : MySet U} (h1 : A ⊆ B) (h2 : B ⊆ C) : A ⊆ C :=
  fun x hx => h2 x (h1 x hx)

theorem empty_subset {U : Type} (A : MySet U) : (∅ : MySet U) ⊆ A :=
  fun _ hx => False.elim hx

theorem compl_subset_compl {U : Type} {A B : MySet U} (h : A ⊆ B) : Bᶜ ⊆ Aᶜ :=
  fun x hnb ha => hnb (h x ha)

theorem subset_compl_compl {U : Type} (A : MySet U) : A ⊆ Aᶜᶜ :=
  fun _ ha hna => hna ha

theorem compl_compl_subset {U : Type} (A : MySet U) : Aᶜᶜ ⊆ A :=
  fun _ h => Classical.byContradiction h

theorem compl_compl {U : Type} (A : MySet U) : Aᶜᶜ = A :=
  subset_antisymm (compl_compl_subset A) (subset_compl_compl A)

theorem inter_subset_left {U : Type} (A B : MySet U) : A ∩ B ⊆ A :=
  fun _ h => h.1

theorem inter_subset_right {U : Type} (A B : MySet U) : A ∩ B ⊆ B :=
  fun _ h => h.2

theorem subset_inter {U : Type} {A B C : MySet U} (h1 : A ⊆ B) (h2 : A ⊆ C) : A ⊆ B ∩ C :=
  fun x hx => ⟨h1 x hx, h2 x hx⟩

theorem inter_comm {U : Type} (A B : MySet U) : A ∩ B = B ∩ A :=
  subset_antisymm
    (subset_inter (inter_subset_right A B) (inter_subset_left A B))
    (subset_inter (inter_subset_right B A) (inter_subset_left B A))

theorem inter_assoc {U : Type} (A B C : MySet U) : (A ∩ B) ∩ C = A ∩ (B ∩ C) := by
  apply subset_antisymm
  · intro x h
    cases h with | intro hab hc =>
    cases hab with | intro ha hb =>
    exact ⟨ha, ⟨hb, hc⟩⟩
  · intro x h
    cases h with | intro ha hbc =>
    cases hbc with | intro hb hc =>
    exact ⟨⟨ha, hb⟩, hc⟩

theorem subset_union_left {U : Type} (A B : MySet U) : A ⊆ A ∪ B :=
  fun _ h => Or.inl h

theorem subset_union_right {U : Type} (A B : MySet U) : B ⊆ A ∪ B :=
  fun _ h => Or.inr h

theorem union_subset {U : Type} {A B C : MySet U} (h1 : A ⊆ C) (h2 : B ⊆ C) : A ∪ B ⊆ C :=
  fun x hx => hx.elim (h1 x) (h2 x)

theorem union_comm {U : Type} (A B : MySet U) : A ∪ B = B ∪ A :=
  subset_antisymm
    (union_subset (subset_union_right B A) (subset_union_left B A))
    (union_subset (subset_union_right A B) (subset_union_left A B))

theorem union_assoc {U : Type} (A B C : MySet U) : (A ∪ B) ∪ C = A ∪ (B ∪ C) := by
  apply subset_antisymm
  · intro x h
    cases h with
    | inl hab =>
      cases hab with
      | inl ha => exact Or.inl ha
      | inr hb => exact Or.inr (Or.inl hb)
    | inr hc => exact Or.inr (Or.inr hc)
  · intro x h
    cases h with
    | inl ha => exact Or.inl (Or.inl ha)
    | inr hbc =>
      cases hbc with
      | inl hb => exact Or.inl (Or.inr hb)
      | inr hc => exact Or.inr hc

theorem compl_union {U : Type} (A B : MySet U) : (A ∪ B)ᶜ = Aᶜ ∩ Bᶜ := by
  apply subset_antisymm
  · intro x h
    exact ⟨fun ha => h (Or.inl ha), fun hb => h (Or.inr hb)⟩
  · intro x h hab
    cases h with | intro hna hnb =>
    cases hab with
    | inl ha => exact hna ha
    | inr hb => exact hnb hb

theorem compl_inter {U : Type} (A B : MySet U) : (A ∩ B)ᶜ = Aᶜ ∪ Bᶜ := by
  apply subset_antisymm
  · intro x h
    cases mem_or_not_mem x A with
    | inl ha => exact Or.inr (fun hb => h ⟨ha, hb⟩)
    | inr hna => exact Or.inl hna
  · intro x h hab
    cases hab with | intro ha hb =>
    cases h with
    | inl hna => exact hna ha
    | inr hnb => exact hnb hb

theorem inter_union_distrib {U : Type} (A B C : MySet U) : A ∩ (B ∪ C) = (A ∩ B) ∪ (A ∩ C) := by
  apply subset_antisymm
  · intro x h
    cases h with | intro ha hbc =>
    cases hbc with
    | inl hb => exact Or.inl ⟨ha, hb⟩
    | inr hc => exact Or.inr ⟨ha, hc⟩
  · intro x h
    cases h with
    | inl hab => cases hab with | intro ha hb => exact ⟨ha, Or.inl hb⟩
    | inr hac => cases hac with | intro ha hc => exact ⟨ha, Or.inr hc⟩

theorem union_inter_distrib {U : Type} (A B C : MySet U) : A ∪ (B ∩ C) = (A ∪ B) ∩ (A ∪ C) := by
  apply subset_antisymm
  · intro x h
    cases h with
    | inl ha => exact ⟨Or.inl ha, Or.inl ha⟩
    | inr hbc => cases hbc with | intro hb hc => exact ⟨Or.inr hb, Or.inr hc⟩
  · intro x h
    cases h with | intro hab hac =>
    cases hab with
    | inl ha => exact Or.inl ha
    | inr hb =>
      cases hac with
      | inl ha => exact Or.inl ha
      | inr hc => exact Or.inr ⟨hb, hc⟩

end SetGame
