/-
  ProofScratch.Tactics
  Tiny zero-Mathlib helper lemmas for core Lean 4.33.1 contrapose support.
-/
namespace ProofScratch

theorem contrapose_imp {P Q : Prop} (h : ¬Q → ¬P) : P → Q :=
  fun hp => Classical.byContradiction fun hnq => h hnq hp

theorem not_ne_iff {α : Sort _} {a b : α} : (¬ a ≠ b) ↔ a = b :=
  Classical.not_not

theorem eq_symm_apply {α : Sort _} {a b : α} (h : b = a) : a = b :=
  Eq.symm h

theorem ne_symm_apply {α : Sort _} {a b : α} (h : b ≠ a) : a ≠ b :=
  Ne.symm h

end ProofScratch
