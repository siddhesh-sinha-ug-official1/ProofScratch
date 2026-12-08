/-
  ProofScratch.Tactics
  Helper lemmas for contrapose and symmetry tactics.
-/
namespace ProofScratch

theorem contrapose_imp {P Q : Prop} (h : ¬Q → ¬P) : P → Q :=
  fun hp => Classical.byContradiction fun hnq => h hnq hp

theorem eq_symm_apply {α : Sort _} {a b : α} (h : b = a) : a = b :=
  Eq.symm h

theorem ne_symm_apply {α : Sort _} {a b : α} (h : b ≠ a) : a ≠ b :=
  Ne.symm h

end ProofScratch
