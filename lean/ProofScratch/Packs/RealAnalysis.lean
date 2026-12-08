/-
  ProofScratch.Packs.RealAnalysis
  Game Pack 5: Real Analysis (3 Worlds, 14 Levels).
    World 1: Inequalities & Absolute Value (5)
    World 2: Constant & Shifted Sequences (5)
    World 3: Limit Laws & Squeeze Theorem (4)
  Independent zero-Mathlib ordered-field and ε-N curriculum inspired by
  Alex Kontorovich's "Real Analysis, The Game" (AlexKontorovich/RealAnalysisGame,
  Apache-2.0, Rutgers Math 311H), Stephen Abbott's "Understanding Analysis", and
  Terence Tao's "Analysis I".
-/
import ProofScratch.RealAnalysis
import ProofScratch.GameSchema

namespace ProofScratch.Packs.RealAnalysisPack

open RealAnal

set_option linter.unusedVariables false

-- World 1: Inequalities & Absolute Value (5)
def p_ra_1_1 : Prop := ∀ (ℝ : Type) [RealField ℝ] (x : ℝ), x ≤ x
def p_ra_1_2 : Prop := ∀ (ℝ : Type) [RealField ℝ] (x y z : ℝ) (h1 : x ≤ y) (h2 : y ≤ z), x ≤ z
def p_ra_1_3 : Prop := ∀ (ℝ : Type) [RealField ℝ] (x y : ℝ) (h1 : x ≤ y) (h2 : y ≤ x), x = y
def p_ra_1_4 : Prop := ∀ (ℝ : Type) [RealField ℝ] (x : ℝ), rabs (x - x) = (0 : ℝ)
def p_ra_1_5 : Prop := ∀ (ℝ : Type) [RealField ℝ] (a b c : ℝ) (h : a ≤ b), a + c ≤ b + c

-- World 2: Constant & Shifted Sequences (5)
def p_ra_2_1 : Prop := ∀ (ℝ : Type) [RealField ℝ] (c : ℝ), Tendsto (fun _ => c) c
def p_ra_2_2 : Prop := ∀ (ℝ : Type) [RealField ℝ] (a : Nat → ℝ) (L : ℝ) (h : Tendsto a L), Tendsto (fun n => a (n + 1)) L
def p_ra_2_3 : Prop := ∀ (ℝ : Type) [RealField ℝ] (a : Nat → ℝ) (L c : ℝ) (h : Tendsto a L), Tendsto (fun n => a n + c) (L + c)
def p_ra_2_4 : Prop := ∀ (ℝ : Type) [RealField ℝ] (a : Nat → ℝ) (L : ℝ) (h : Tendsto a L), Tendsto (fun n => -(a n)) (-L)
def p_ra_2_5 : Prop := ∀ (ℝ : Type) [RealField ℝ] (a : Nat → ℝ) (L : ℝ) (h : Tendsto a L), Tendsto (fun n => a n - L) (0 : ℝ)

-- World 3: Limit Laws & Squeeze Theorem (4)
def p_ra_3_1 : Prop := ∀ (ℝ : Type) [RealField ℝ] (ε : ℝ) (hε : (0 : ℝ) < ε), (0 : ℝ) < rhalf ε
def p_ra_3_2 : Prop := ∀ (ℝ : Type) [RealField ℝ] (a b : Nat → ℝ) (L M : ℝ) (ha : Tendsto a L) (hb : Tendsto b M), Tendsto (fun n => a n + b n) (L + M)
def p_ra_3_3 : Prop := ∀ (ℝ : Type) [RealField ℝ] (a b c : Nat → ℝ) (L : ℝ) (hab : ∀ n, a n ≤ b n) (hbc : ∀ n, b n ≤ c n) (ha : Tendsto a L) (hc : Tendsto c L), Tendsto b L
def p_ra_3_4 : Prop := ∀ (ℝ : Type) [RealField ℝ] (a : Nat → ℝ) (L M : ℝ) (hL : Tendsto a L) (hM : Tendsto a M), L = M

def raRules : List RuleMeta := [
  { id := "rle_refl", constName := ``RealAnal.rle_refl, label := "rle_refl", statement := "x ≤ x", arity := 1, category := "axiom" },
  { id := "rle_trans", constName := ``RealAnal.rle_trans, label := "rle_trans", statement := "x ≤ y → y ≤ z → x ≤ z", arity := 2, category := "axiom" },
  { id := "rle_antisymm", constName := ``RealAnal.rle_antisymm, label := "rle_antisymm", statement := "x ≤ y → y ≤ x → x = y", arity := 2, category := "axiom" },
  { id := "rlt_of_le_of_lt", constName := ``RealAnal.rlt_of_le_of_lt, label := "rlt_of_le_of_lt", statement := "x ≤ y → y < z → x < z", arity := 2, category := "axiom" },
  { id := "radd_le_add", constName := ``RealAnal.radd_le_add, label := "radd_le_add", statement := "a ≤ b → c ≤ d → a + c ≤ b + d", arity := 2, category := "axiom" },
  { id := "radd_lt_add", constName := ``RealAnal.radd_lt_add, label := "radd_lt_add", statement := "a < b → c < d → a + c < b + d", arity := 2, category := "axiom" },
  { id := "rsub_self", constName := ``RealAnal.rsub_self, label := "rsub_self", statement := "x - x = 0", arity := 1, category := "axiom" },
  { id := "rabs_zero", constName := ``RealAnal.rabs_zero, label := "rabs_zero", statement := "|0| = 0", arity := 0, category := "axiom" },
  { id := "rabs_neg", constName := ``RealAnal.rabs_neg, label := "rabs_neg", statement := "|-x| = |x|", arity := 1, category := "axiom" },
  { id := "rabs_sub_comm", constName := ``RealAnal.rabs_sub_comm, label := "rabs_sub_comm", statement := "|x - y| = |y - x|", arity := 2, category := "axiom" },
  { id := "rabs_add_le", constName := ``RealAnal.rabs_add_le, label := "rabs_add_le", statement := "|x + y| ≤ |x| + |y|", arity := 2, category := "axiom" },
  { id := "rsub_add_cancel_eq", constName := ``RealAnal.rsub_add_cancel_eq, label := "rsub_add_cancel_eq", statement := "(a + c) - (b + c) = a - b", arity := 3, category := "axiom" },
  { id := "rsub_zero", constName := ``RealAnal.rsub_zero, label := "rsub_zero", statement := "x - 0 = x", arity := 1, category := "axiom" },
  { id := "rneg_sub_neg", constName := ``RealAnal.rneg_sub_neg, label := "rneg_sub_neg", statement := "(-x) - (-y) = -(x - y)", arity := 2, category := "axiom" },
  { id := "rsub_add_sub", constName := ``RealAnal.rsub_add_sub, label := "rsub_add_sub", statement := "(a + b) - (L + M) = (a - L) + (b - M)", arity := 4, category := "axiom" },
  { id := "rsub_tri_eq", constName := ``RealAnal.rsub_tri_eq, label := "rsub_tri_eq", statement := "x - z = (x - y) + (y - z)", arity := 3, category := "axiom" },
  { id := "rhalf_pos", constName := ``RealAnal.rhalf_pos, label := "rhalf_pos", statement := "0 < ε → 0 < ε/2", arity := 1, category := "axiom" },
  { id := "rhalf_add_half", constName := ``RealAnal.rhalf_add_half, label := "rhalf_add_half", statement := "ε/2 + ε/2 = ε", arity := 1, category := "axiom" },
  { id := "rabs_le_of_squeeze", constName := ``RealAnal.rabs_le_of_squeeze, label := "rabs_le_of_squeeze", statement := "a ≤ b ≤ c → |a-L|<ε → |c-L|<ε → |b-L|<ε", arity := 4, category := "axiom" },
  { id := "req_of_forall_abs_sub_lt", constName := ``RealAnal.req_of_forall_abs_sub_lt, label := "req_of_forall_abs_sub_lt", statement := "(∀ ε > 0, |L - M| < ε) → L = M", arity := 1, category := "axiom" },
  { id := "nat_le_succ_of_le", constName := ``RealAnal.nat_le_succ_of_le, label := "nat_le_succ_of_le", statement := "N ≤ n → N ≤ n + 1", arity := 1, category := "axiom" },
  { id := "nat_le_max_left", constName := ``RealAnal.nat_le_max_left, label := "nat_le_max_left", statement := "N1 ≤ max N1 N2", arity := 2, category := "axiom" },
  { id := "nat_le_max_right", constName := ``RealAnal.nat_le_max_right, label := "nat_le_max_right", statement := "N2 ≤ max N1 N2", arity := 2, category := "axiom" },
  { id := "nat_le_trans", constName := ``RealAnal.nat_le_trans, label := "nat_le_trans", statement := "a ≤ b → b ≤ c → a ≤ c", arity := 2, category := "axiom" }
]

private def seqL1Rules : List String := ["rsub_self", "rabs_zero"]
private def seqL2Rules : List String := seqL1Rules ++ ["nat_le_succ_of_le"]
private def seqL3Rules : List String := seqL2Rules ++ ["rsub_add_cancel_eq"]
private def seqL4Rules : List String := seqL3Rules ++ ["rneg_sub_neg", "rabs_neg"]
private def seqL5Rules : List String := seqL4Rules ++ ["rsub_zero"]

private def limL1Rules : List String := ["rhalf_pos", "rhalf_add_half"]
private def limL2Rules : List String := [
  "rle_refl", "rle_trans", "rlt_of_le_of_lt", "radd_le_add", "radd_lt_add",
  "rabs_add_le", "rsub_add_sub", "rhalf_pos", "rhalf_add_half",
  "nat_le_max_left", "nat_le_max_right", "nat_le_trans"
]
private def limL3Rules : List String := limL2Rules ++ ["rabs_le_of_squeeze"]
private def limL4Rules : List String := limL3Rules ++ ["rabs_sub_comm", "rsub_tri_eq", "req_of_forall_abs_sub_lt"]

def ineqWorld : WorldSpec := {
  id := "inequalities", title := "Inequalities & |x| World", shortTitle := "Inequalities"
  description := "Warm up on ordered real field axioms and absolute value identities."
  icon := "📏", tier := 0, requires := []
  levels := [
    {
      packId := "real_analysis", worldId := "inequalities", id := 1, slug := "L1"
      title := "Reflexivity of ≤", subtitle := "Every real number satisfies x ≤ x."
      propName := ``p_ra_1_1, binderNames := [`ℝ, `_rf, `x]
      allowedTactics := ["exact", "apply"], allowedRules := ["rle_refl"]
      unlockBanner := "Unlocked: rle_refl"
      hint := "Snap exact rle_refl x."
    },
    {
      packId := "real_analysis", worldId := "inequalities", id := 2, slug := "L2"
      title := "Transitivity of ≤", subtitle := "Chain x ≤ y and y ≤ z."
      propName := ``p_ra_1_2, binderNames := [`ℝ, `_rf, `x, `y, `z, `h1, `h2]
      allowedTactics := ["exact", "apply"], allowedRules := ["rle_refl", "rle_trans"]
      unlockBanner := "Unlocked: rle_trans"
      hint := "Snap exact rle_trans h1 h2."
    },
    {
      packId := "real_analysis", worldId := "inequalities", id := 3, slug := "L3"
      title := "Antisymmetry of ≤", subtitle := "From x ≤ y and y ≤ x deduce x = y."
      propName := ``p_ra_1_3, binderNames := [`ℝ, `_rf, `x, `y, `h1, `h2]
      allowedTactics := ["exact", "apply"], allowedRules := ["rle_refl", "rle_trans", "rle_antisymm"]
      unlockBanner := "Unlocked: rle_antisymm"
      hint := "Snap exact rle_antisymm h1 h2."
    },
    {
      packId := "real_analysis", worldId := "inequalities", id := 4, slug := "L4"
      title := "Zero Distance", subtitle := "Prove |x - x| = 0 using rsub_self and rabs_zero."
      propName := ``p_ra_1_4, ownTheoremName := some ``RealAnal.abs_sub_self, binderNames := [`ℝ, `_rf, `x]
      allowedTactics := ["rfl", "rw"], allowedRules := ["rsub_self", "rabs_zero"]
      unlockBanner := "Unlocked: rsub_self & rabs_zero"
      hint := "Rewrite rsub_self, rewrite rabs_zero, then rfl."
    },
    {
      packId := "real_analysis", worldId := "inequalities", id := 5, slug := "L5", isBoss := true
      title := "Boss: Shift Inequality", subtitle := "If a ≤ b then a + c ≤ b + c."
      propName := ``p_ra_1_5, binderNames := [`ℝ, `_rf, `a, `b, `c, `h]
      allowedTactics := ["exact", "apply"], allowedRules := ["rle_refl", "radd_le_add"]
      unlockBanner := "Unlocked: radd_le_add"
      hint := "Snap exact radd_le_add h (rle_refl c)."
    }
  ]
}

def sequencesWorld : WorldSpec := {
  id := "sequences", title := "Sequences & ε-N World", shortTitle := "ε-N Limits"
  description := "Write formal ε-N convergence proofs for constant, shifted, and negated sequences."
  icon := "📈", tier := 1, requires := ["inequalities"]
  levels := [
    {
      packId := "real_analysis", worldId := "sequences", id := 1, slug := "L1"
      title := "Constant Sequence Limit", subtitle := "Prove lim (c) = c directly from the ε-N definition."
      propName := ``p_ra_2_1, ownTheoremName := some ``RealAnal.tendsto_const, binderNames := [`ℝ, `_rf, `c]
      allowedTactics := ["rfl", "rw", "intro", "use", "exact"], allowedRules := seqL1Rules
      unlockBanner := "Unlocked: ε-N workflow (intro ε, intro hε, use N, intro n, intro hn)"
      hint := "Snap intro ε, intro hε, use 0, intro n, intro hn, rewrite rsub_self and rabs_zero, then exact hε."
    },
    {
      packId := "real_analysis", worldId := "sequences", id := 2, slug := "L2"
      title := "Shift Invariance", subtitle := "If a_n → L then a_{n+1} → L."
      propName := ``p_ra_2_2, ownTheoremName := some ``RealAnal.tendsto_shift, binderNames := [`ℝ, `_rf, `a, `L, `h]
      allowedTactics := ["intro", "have", "cases", "use", "exact", "apply"], allowedRules := seqL2Rules
      unlockBanner := "Unlocked: nat_le_succ_of_le & unpacking ∃ N with flat cases"
      hint := "Snap intro ε, intro hε, have h1 := h ε hε, cases h1, use c, intro n, intro hn, then exact hc (n + 1) (nat_le_succ_of_le hn)."
    },
    {
      packId := "real_analysis", worldId := "sequences", id := 3, slug := "L3"
      title := "Adding a Constant", subtitle := "If a_n → L then a_n + c → L + c."
      propName := ``p_ra_2_3, ownTheoremName := some ``RealAnal.tendsto_add_const, binderNames := [`ℝ, `_rf, `a, `L, `c, `h]
      allowedTactics := ["rw", "intro", "have", "cases", "use", "exact"], allowedRules := seqL3Rules
      unlockBanner := "Unlocked: rsub_add_cancel_eq"
      hint := "Snap intro ε, intro hε, have h1 := h ε hε, cases h1, use c1, intro n, intro hn, rewrite rsub_add_cancel_eq, then exact hc n hn."
    },
    {
      packId := "real_analysis", worldId := "sequences", id := 4, slug := "L4"
      title := "Negating a Sequence", subtitle := "If a_n → L then -a_n → -L."
      propName := ``p_ra_2_4, ownTheoremName := some ``RealAnal.tendsto_neg, binderNames := [`ℝ, `_rf, `a, `L, `h]
      allowedTactics := ["rw", "intro", "have", "cases", "use", "exact"], allowedRules := seqL4Rules
      unlockBanner := "Unlocked: rneg_sub_neg & rabs_neg"
      hint := "Unpack h ε hε, snap use c, intro n and hn, rewrite rneg_sub_neg and rabs_neg, then exact hc n hn."
    },
    {
      packId := "real_analysis", worldId := "sequences", id := 5, slug := "L5", isBoss := true
      title := "Boss: Centering at Zero", subtitle := "If a_n → L then (a_n - L) → 0."
      propName := ``p_ra_2_5, ownTheoremName := some ``RealAnal.tendsto_sub_zero, binderNames := [`ℝ, `_rf, `a, `L, `h]
      allowedTactics := ["rw", "intro", "have", "cases", "use", "exact"], allowedRules := seqL5Rules
      unlockBanner := "Unlocked: rsub_zero"
      hint := "Unpack h ε hε, snap use c, intro n and hn, rewrite rsub_zero, then exact hc n hn."
    }
  ]
}

def limitLawsWorld : WorldSpec := {
  id := "limit_laws", title := "Limit Laws & Squeeze World", shortTitle := "Limit Laws"
  description := "Prove the ε/2 trick, the Sum Limit Law, the Squeeze Theorem, and uniqueness of limits."
  icon := "🏔️", tier := 2, requires := ["sequences"]
  levels := [
    {
      packId := "real_analysis", worldId := "limit_laws", id := 1, slug := "L1"
      title := "The ε/2 Trick", subtitle := "If 0 < ε then 0 < ε/2 (rhalf ε)."
      propName := ``p_ra_3_1, binderNames := [`ℝ, `_rf, `ε, `hε]
      allowedTactics := ["exact", "apply"], allowedRules := limL1Rules
      unlockBanner := "Unlocked: rhalf_pos & rhalf_add_half"
      hint := "Snap exact rhalf_pos hε."
    },
    {
      packId := "real_analysis", worldId := "limit_laws", id := 2, slug := "L2"
      title := "Sum of Limits Law", subtitle := "Prove a_n + b_n → L + M with ε/2 and max N1 N2."
      propName := ``p_ra_3_2, ownTheoremName := some ``RealAnal.tendsto_add, binderNames := [`ℝ, `_rf, `a, `b, `L, `M, `ha, `hb]
      allowedTactics := ["rw", "intro", "have", "cases", "use", "exact", "apply"], allowedRules := limL2Rules
      allowAtHyp := true
      unlockBanner := "Unlocked: rsub_add_sub, rabs_add_le, radd_lt_add & max bounds"
      hint := "Build h2 := rhalf_pos hε, unpack ha (rhalf ε) h2 and hb (rhalf ε) h2, snap use (max c c1), rewrite rsub_add_sub and ← rhalf_add_half ε, then combine with rabs_add_le and radd_lt_add."
    },
    {
      packId := "real_analysis", worldId := "limit_laws", id := 3, slug := "L3"
      title := "The Squeeze Theorem", subtitle := "If a_n ≤ b_n ≤ c_n and a_n, c_n → L, then b_n → L."
      propName := ``p_ra_3_3, ownTheoremName := some ``RealAnal.tendsto_squeeze, binderNames := [`ℝ, `_rf, `a, `b, `c, `L, `hab, `hbc, `ha, `hc]
      allowedTactics := ["rw", "intro", "have", "cases", "use", "exact", "apply"], allowedRules := limL3Rules
      allowAtHyp := true
      unlockBanner := "Unlocked: rabs_le_of_squeeze"
      hint := "Unpack ha ε hε and hc ε hε, snap use (max c1 c2), and close with rabs_le_of_squeeze."
    },
    {
      packId := "real_analysis", worldId := "limit_laws", id := 4, slug := "L4", isBoss := true
      title := "Boss: Uniqueness of Limits", subtitle := "If a_n → L and a_n → M, prove L = M."
      propName := ``p_ra_3_4, ownTheoremName := some ``RealAnal.tendsto_unique, binderNames := [`ℝ, `_rf, `a, `L, `M, `hL, `hM]
      allowedTactics := ["rw", "intro", "have", "cases", "use", "exact", "apply"], allowedRules := limL4Rules
      allowAtHyp := true
      unlockBanner := "Unlocked: req_of_forall_abs_sub_lt, rabs_sub_comm & rsub_tri_eq"
      hint := "Snap apply req_of_forall_abs_sub_lt, intro ε and hε, evaluate both limits at max c c1 with rhalf ε, and rewrite rsub_tri_eq."
    }
  ]
}

def realAnalysisPack : GamePack := {
  id := "real_analysis"
  title := "Real Analysis Game"
  subtitle := "Absolute value inequalities, ε-N convergence, and limit laws."
  openNamespaces := [`RealAnal]
  operators := ["+", "-", "max", "rhalf"]
  operatorSpecs := [
    { symbol := "+", constName := ``HAdd.hAdd, arity := 2, notationKind := .binaryInfix },
    { symbol := "-", constName := ``Neg.neg, arity := 1, notationKind := .unaryPrefix },
    { symbol := "-", constName := ``HSub.hSub, arity := 2, notationKind := .binaryInfix },
    { symbol := "max", constName := ``Nat.max, arity := 2, notationKind := .fnApp },
    { symbol := "rhalf", constName := ``RealAnal.rhalf, arity := 1, notationKind := .fnApp }
  ]
  hintObjectLabel := "real number or index"
  rules := raRules
  worlds := [ineqWorld, sequencesWorld, limitLawsWorld]
}

end ProofScratch.Packs.RealAnalysisPack
