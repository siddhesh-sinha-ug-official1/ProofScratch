/-
  ProofScratch.GameSchema
  Unified schema for multi-world Lean 4 Game Packs (NNG4, Set Theory, Logic, Linear Algebra, Real Analysis).
  Intentionally depends only on `Init` (`Lean.Name` lives in `Init.Prelude`) so the runtime proof
  environment never pulls the Lean compiler or `Std` into user-facing proof evaluation.
-/

namespace ProofScratch

inductive OperatorNotation where
  | unaryPrefix
  | binaryInfix
  | fnApp
  deriving Repr, BEq

structure OperatorSpec where
  symbol : String
  constName : Lean.Name
  arity : Nat
  notationKind : OperatorNotation
  leanRenderName : Option String := none
  deriving Repr

structure RuleMeta where
  id : String
  constName : Lean.Name
  label : String
  statement : String
  arity : Nat
  category : String := "theorem" -- "axiom" | "theorem" | "numeral" | "operator"
  deriving Repr

structure LevelSpec where
  packId : String
  worldId : String
  id : Nat
  slug : String
  title : String
  subtitle : String
  isBoss : Bool := false
  propName : Lean.Name
  ownTheoremName : Option Lean.Name := none
  binderNames : List Lean.Name := []
  allowedTactics : List String
  allowedRules : List String
  allowReverse : Bool := true
  allowArgs : Bool := true
  allowAtHyp : Bool := false
  allowOcc : Bool := false
  requireReverse : Bool := false
  requireArg : Bool := false
  unlockBanner : String
  hint : String
  masteryNudge : Option String := none
  deriving Repr

structure WorldSpec where
  id : String
  title : String
  shortTitle : String
  description : String
  icon : String
  tier : Nat
  requires : List String := []
  levels : List LevelSpec
  deriving Repr

structure GamePack where
  id : String
  title : String
  subtitle : String
  openNamespaces : List Lean.Name
  operators : List String
  operatorSpecs : List OperatorSpec := []
  hintObjectLabel : String := "value"
  rules : List RuleMeta
  worlds : List WorldSpec
  deriving Repr

def GamePack.findWorld? (p : GamePack) (worldId : String) : Option WorldSpec :=
  p.worlds.find? (·.id == worldId)

def GamePack.findLevel? (p : GamePack) (worldId : String) (levelId : Nat) : Option LevelSpec := do
  let w ← p.findWorld? worldId
  w.levels.find? (·.id == levelId)

def GamePack.findRule? (p : GamePack) (ruleId : String) : Option RuleMeta :=
  p.rules.find? (·.id == ruleId)

def GamePack.findOperator? (p : GamePack) (symbol : String) (arity : Nat) : Option OperatorSpec :=
  p.operatorSpecs.find? fun spec => spec.symbol == symbol && spec.arity == arity

def GamePack.allForbiddenTheorems (p : GamePack) : List Lean.Name :=
  p.worlds.foldl (fun acc w =>
    acc ++ w.levels.filterMap (·.ownTheoremName)
  ) []

/-- Deterministic startup validation ensuring zero ghost rules, broken prerequisites, or duplicate IDs. -/
def validateAllPacks (packs : List GamePack) : Except String Unit := do
  let mut seenPacks : List String := []
  for pack in packs do
    if seenPacks.contains pack.id then
      throw s!"Duplicate pack id '{pack.id}'"
    seenPacks := pack.id :: seenPacks
    let worldIds := pack.worlds.map (·.id)
    let mut seenWorlds : List String := []
    for world in pack.worlds do
      if seenWorlds.contains world.id then
        throw s!"Duplicate world id '{pack.id}/{world.id}'"
      seenWorlds := world.id :: seenWorlds
      for req in world.requires do
        if !(worldIds.contains req) then
          throw s!"World '{pack.id}/{world.id}' requires unknown world '{req}'"
      let mut seenLevels : List Nat := []
      for lvl in world.levels do
        if seenLevels.contains lvl.id then
          throw s!"Duplicate level id '{pack.id}/{world.id}/{lvl.id}'"
        seenLevels := lvl.id :: seenLevels
        for rid in lvl.allowedRules do
          if (pack.findRule? rid).isNone then
            throw s!"Level '{pack.id}/{world.id}/{lvl.id}' references unregistered rule '{rid}'"
  pure ()

end ProofScratch
