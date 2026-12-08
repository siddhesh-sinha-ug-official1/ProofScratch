/-
  ProofScratch.Packs.Logic
  Game Pack 3: A Lean Intro to Logic (4 Worlds, 20 Levels).
  Independent propositional and classical logic (`→`, `∧`, `∨`, `¬`, `False`, `Classical.em`)
  tactic curriculum inspired by Mark Fischer's "A Lean Intro to Logic"
  (Trequetrum/lean4game-logic, MIT).
-/
import ProofScratch.GameSchema

namespace ProofScratch.Packs.LogicPack

set_option linter.unusedVariables false

theorem prop_em (P : Prop) : P ∨ ¬ P := Classical.em P
theorem prop_by_contra {P : Prop} (h : ¬ P → False) : P := Classical.byContradiction h

-- 1. Implication World (5)
def p_log_1_1 : Prop := ∀ (P : Prop), P → P
def p_log_1_2 : Prop := ∀ (P Q : Prop), P → Q → P
def p_log_1_3 : Prop := ∀ (P Q : Prop), P → (P → Q) → Q
def p_log_1_4 : Prop := ∀ (P Q R : Prop), (P → Q) → (Q → R) → (P → R)
def p_log_1_5 : Prop := ∀ (P Q R : Prop), (P → Q → R) → (P → Q) → P → R

-- 2. And World (5)
def p_log_2_1 : Prop := ∀ (P Q : Prop), P → Q → P ∧ Q
def p_log_2_2 : Prop := ∀ (P Q : Prop), P ∧ Q → P
def p_log_2_3 : Prop := ∀ (P Q : Prop), P ∧ Q → Q
def p_log_2_4 : Prop := ∀ (P Q : Prop), P ∧ Q → Q ∧ P
def p_log_2_5 : Prop := ∀ (P Q R : Prop), (P ∧ Q) ∧ R → P ∧ (Q ∧ R)

-- 3. Or World (5)
def p_log_3_1 : Prop := ∀ (P Q : Prop), P → P ∨ Q
def p_log_3_2 : Prop := ∀ (P Q : Prop), Q → P ∨ Q
def p_log_3_3 : Prop := ∀ (P Q : Prop), P ∨ Q → Q ∨ P
def p_log_3_4 : Prop := ∀ (P Q R : Prop), P ∨ Q → (P → R) → (Q → R) → R
def p_log_3_5 : Prop := ∀ (P Q R : Prop), P ∧ (Q ∨ R) → (P ∧ Q) ∨ (P ∧ R)

-- 4. Negation & Classical World (5)
def p_log_4_1 : Prop := ∀ (P : Prop), False → P
def p_log_4_2 : Prop := ∀ (P : Prop), P → ¬¬P
def p_log_4_3 : Prop := ∀ (P Q : Prop), (P → Q) → (¬Q → ¬P)
def p_log_4_4 : Prop := ∀ (P Q : Prop), ¬(P ∨ Q) → ¬P ∧ ¬Q
def p_log_4_5 : Prop := ∀ (P : Prop), ¬¬P → P

def logicRules : List RuleMeta := [
  { id := "prop_em", constName := ``prop_em, label := "prop_em", statement := "P ∨ ¬P", arity := 1, category := "axiom" },
  { id := "prop_by_contra", constName := ``prop_by_contra, label := "prop_by_contra", statement := "(¬P → False) → P", arity := 1, category := "axiom" }
]

def impLogicWorld : WorldSpec := {
  id := "logic_imp", title := "Implication World", shortTitle := "Implications →"
  description := "Learn intro, apply, and exact through classic combinators (I, K, S)."
  icon := "🔗", tier := 0, requires := []
  levels := [
    {
      packId := "logic", worldId := "logic_imp", id := 1, slug := "L1"
      title := "Identity (I)", subtitle := "Prove P → P."
      propName := ``p_log_1_1, binderNames := [`P]
      allowedTactics := ["intro", "exact"], allowedRules := []
      unlockBanner := "Unlocked: intro & exact"
      hint := "Snap intro h, then exact h."
    },
    {
      packId := "logic", worldId := "logic_imp", id := 2, slug := "L2"
      title := "Constant (K)", subtitle := "Prove P → Q → P."
      propName := ``p_log_1_2, binderNames := [`P, `Q]
      allowedTactics := ["intro", "exact"], allowedRules := []
      unlockBanner := "Multiple intros"
      hint := "Snap intro hp, intro hq, then exact hp."
    },
    {
      packId := "logic", worldId := "logic_imp", id := 3, slug := "L3"
      title := "Modus Ponens", subtitle := "From P and P → Q, deduce Q."
      propName := ``p_log_1_3, binderNames := [`P, `Q]
      allowedTactics := ["intro", "apply", "exact"], allowedRules := []
      unlockBanner := "Unlocked: apply"
      hint := "Snap intro hp, intro hpq, apply hpq, and exact hp."
    },
    {
      packId := "logic", worldId := "logic_imp", id := 4, slug := "L4"
      title := "Transitivity", subtitle := "Chain P → Q and Q → R into P → R."
      propName := ``p_log_1_4, binderNames := [`P, `Q, `R]
      allowedTactics := ["intro", "apply", "exact"], allowedRules := []
      unlockBanner := "Chaining apply moves"
      hint := "Snap intro hpq, intro hqr, intro hp, apply hqr, apply hpq, and exact hp."
    },
    {
      packId := "logic", worldId := "logic_imp", id := 5, slug := "L5", isBoss := true
      title := "Boss: S-Combinator", subtitle := "Prove (P → Q → R) → (P → Q) → P → R."
      propName := ``p_log_1_5, binderNames := [`P, `Q, `R]
      allowedTactics := ["intro", "apply", "exact", "have"], allowedRules := []
      unlockBanner := "Unlocked: have (forward chaining)"
      hint := "Snap intro h1, intro h2, intro hp, then exact h1 hp (h2 hp) (or apply h1 to split into P and Q)."
    }
  ]
}

def andLogicWorld : WorldSpec := {
  id := "logic_and", title := "Conjunction (∧) World", shortTitle := "And ∧"
  description := "Build ∧ goals with C-block constructor and unpack ∧ facts with flat cases."
  icon := "🤝", tier := 1, requires := ["logic_imp"]
  levels := [
    {
      packId := "logic", worldId := "logic_and", id := 1, slug := "L1"
      title := "Building P ∧ Q", subtitle := "Split a ∧ goal into two branches with constructor."
      propName := ``p_log_2_1, binderNames := [`P, `Q]
      allowedTactics := ["intro", "constructor", "exact"], allowedRules := []
      unlockBanner := "Unlocked: C-shaped constructor block"
      hint := "Snap intro hp, intro hq, constructor; solve branch 1 with exact hp and branch 2 with exact hq."
    },
    {
      packId := "logic", worldId := "logic_and", id := 2, slug := "L2"
      title := "Left Projection", subtitle := "Unpack P ∧ Q with cases."
      propName := ``p_log_2_2, binderNames := [`P, `Q]
      allowedTactics := ["intro", "cases", "exact"], allowedRules := []
      unlockBanner := "Unlocked: flat cases unpack on ∧"
      hint := "Snap intro h, cases h, then exact h1."
    },
    {
      packId := "logic", worldId := "logic_and", id := 3, slug := "L3"
      title := "Right Projection", subtitle := "Extract Q from P ∧ Q."
      propName := ``p_log_2_3, binderNames := [`P, `Q]
      allowedTactics := ["intro", "cases", "exact"], allowedRules := []
      unlockBanner := "Practice: flat cases"
      hint := "Snap intro h, cases h, then exact h2."
    },
    {
      packId := "logic", worldId := "logic_and", id := 4, slug := "L4"
      title := "Commutativity of ∧", subtitle := "Prove P ∧ Q → Q ∧ P."
      propName := ``p_log_2_4, binderNames := [`P, `Q]
      allowedTactics := ["intro", "cases", "constructor", "exact"], allowedRules := []
      unlockBanner := "Combining cases + constructor"
      hint := "Snap intro h, cases h, constructor; put exact h2 in the left branch and exact h1 in the right."
    },
    {
      packId := "logic", worldId := "logic_and", id := 5, slug := "L5", isBoss := true
      title := "Boss: Associativity of ∧", subtitle := "Prove (P ∧ Q) ∧ R → P ∧ (Q ∧ R)."
      propName := ``p_log_2_5, binderNames := [`P, `Q, `R]
      allowedTactics := ["intro", "cases", "constructor", "exact"], allowedRules := []
      unlockBanner := "Nested constructor C-blocks"
      hint := "Snap intro h, cases h, cases h1, then rebuild P ∧ (Q ∧ R) with nested constructor blocks."
    }
  ]
}

def orLogicWorld : WorldSpec := {
  id := "logic_or", title := "Disjunction (∨) World", shortTitle := "Or ∨"
  description := "Prove disjunction and distributivity laws with left, right, and 2-branch cases."
  icon := "🔀", tier := 1, requires := ["logic_imp"]
  levels := [
    {
      packId := "logic", worldId := "logic_or", id := 1, slug := "L1"
      title := "Left Disjunction", subtitle := "Choose the left side of P ∨ Q."
      propName := ``p_log_3_1, binderNames := [`P, `Q]
      allowedTactics := ["intro", "left", "exact"], allowedRules := []
      unlockBanner := "Unlocked: left block"
      hint := "Snap intro h, left, and exact h."
    },
    {
      packId := "logic", worldId := "logic_or", id := 2, slug := "L2"
      title := "Right Disjunction", subtitle := "Choose the right side of P ∨ Q."
      propName := ``p_log_3_2, binderNames := [`P, `Q]
      allowedTactics := ["intro", "right", "exact"], allowedRules := []
      unlockBanner := "Unlocked: right block"
      hint := "Snap intro h, right, and exact h."
    },
    {
      packId := "logic", worldId := "logic_or", id := 3, slug := "L3"
      title := "Commutativity of ∨", subtitle := "Prove P ∨ Q → Q ∨ P with a 2-branch cases C-block."
      propName := ``p_log_3_3, binderNames := [`P, `Q]
      allowedTactics := ["intro", "cases", "left", "right", "exact"], allowedRules := []
      unlockBanner := "Unlocked: 2-branch cases on ∨"
      hint := "Snap intro h, cases h. In the left branch snap right and exact h1; in the right branch snap left and exact h2."
    },
    {
      packId := "logic", worldId := "logic_or", id := 4, slug := "L4"
      title := "Proof by Cases", subtitle := "From P ∨ Q, P → R, and Q → R, prove R."
      propName := ``p_log_3_4, binderNames := [`P, `Q, `R]
      allowedTactics := ["intro", "cases", "apply", "exact"], allowedRules := []
      unlockBanner := "Combining cases + apply"
      hint := "Snap intro hpq, intro hpr, intro hqr, cases hpq; apply hpr in the first branch and hqr in the second."
    },
    {
      packId := "logic", worldId := "logic_or", id := 5, slug := "L5", isBoss := true
      title := "Boss: ∧ Distributes Over ∨", subtitle := "Prove P ∧ (Q ∨ R) → (P ∧ Q) ∨ (P ∧ R)."
      propName := ``p_log_3_5, binderNames := [`P, `Q, `R]
      allowedTactics := ["intro", "cases", "constructor", "left", "right", "exact"], allowedRules := []
      unlockBanner := "Nested cases + constructor"
      hint := "Snap intro h, cases h, cases h2. In each branch choose left or right, then rebuild the conjunction with constructor."
    }
  ]
}

def negationWorld : WorldSpec := {
  id := "logic_neg", title := "Negation & Classical World", shortTitle := "Negation ¬"
  description := "Work with False, ¬P, De Morgan's Law, and double negation elimination."
  icon := "⚡", tier := 2, requires := ["logic_and", "logic_or"]
  levels := [
    {
      packId := "logic", worldId := "logic_neg", id := 1, slug := "L1"
      title := "Ex Falso Quodlibet", subtitle := "From False, anything follows."
      propName := ``p_log_4_1, binderNames := [`P]
      allowedTactics := ["intro", "cases", "contradiction"], allowedRules := []
      unlockBanner := "Unlocked: cases on False (0 subgoals)"
      hint := "Snap intro h, then cases h."
    },
    {
      packId := "logic", worldId := "logic_neg", id := 2, slug := "L2"
      title := "Double Negation Intro", subtitle := "Prove P → ¬¬P (remember ¬X means X → False)."
      propName := ``p_log_4_2, binderNames := [`P]
      allowedTactics := ["intro", "apply", "exact"], allowedRules := []
      unlockBanner := "Constructive double negation"
      hint := "Snap intro hp, intro hnp, apply hnp, and exact hp."
    },
    {
      packId := "logic", worldId := "logic_neg", id := 3, slug := "L3"
      title := "Contrapositive", subtitle := "Prove (P → Q) → (¬Q → ¬P)."
      propName := ``p_log_4_3, binderNames := [`P, `Q]
      allowedTactics := ["intro", "apply", "exact"], allowedRules := []
      unlockBanner := "Constructive contraposition"
      hint := "Snap intro hpq, intro hnq, intro hp, apply hnq, apply hpq, and exact hp."
    },
    {
      packId := "logic", worldId := "logic_neg", id := 4, slug := "L4"
      title := "De Morgan for Logic", subtitle := "Prove ¬(P ∨ Q) → ¬P ∧ ¬Q."
      propName := ``p_log_4_4, binderNames := [`P, `Q]
      allowedTactics := ["intro", "constructor", "left", "right", "apply", "exact"], allowedRules := []
      unlockBanner := "De Morgan's Law"
      hint := "Snap intro h, constructor. In each branch intro hp/hq, apply h, choose left/right, and close with exact."
    },
    {
      packId := "logic", worldId := "logic_neg", id := 5, slug := "L5", isBoss := true
      title := "Boss: Double Negation Elim", subtitle := "Prove ¬¬P → P with classical reasoning."
      propName := ``p_log_4_5, binderNames := [`P]
      allowedTactics := ["intro", "apply", "exact", "cases", "have"], allowedRules := ["prop_em", "prop_by_contra"]
      unlockBanner := "Unlocked: prop_by_contra & prop_em (Classical Logic)"
      hint := "Snap intro h, apply prop_by_contra, and exact h (or split have hem := prop_em P with cases hem)."
    }
  ]
}

def logicPack : GamePack := {
  id := "logic"
  title := "A Lean Intro to Logic"
  subtitle := "Propositional connectives, negation, and classical reasoning."
  openNamespaces := [`ProofScratch.Packs.LogicPack]
  operators := []
  operatorSpecs := []
  hintObjectLabel := "proposition"
  rules := logicRules
  worlds := [impLogicWorld, andLogicWorld, orLogicWorld, negationWorld]
}

end ProofScratch.Packs.LogicPack
