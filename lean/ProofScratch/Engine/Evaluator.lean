/-
  ProofScratch.Engine.Evaluator
  Declarative pack-operator elaboration, single-pass tactic tree evaluator with rollback,
  core-compilable Peek Lean emitter, and kernel verification.
-/
import Lean
import ProofScratch.Tactics
import ProofScratch.GameSchema
import ProofScratch.Engine.Ast

open Lean Meta Elab Tactic

namespace ProofScratch.Engine

/-! ### LocalContext Inspection & Fresh Name Generation -/

private def isTypeSort (ty : Expr) : Bool :=
  match ty with
  | .sort u => !u.isZero
  | _ => false

private def isVisibleLocalDecl (decl : LocalDecl) : MetaM Bool := do
  if decl.isImplementationDetail || decl.isAuxDecl then
    return false
  if decl.binderInfo.isInstImplicit then
    return false
  let uname := decl.userName.toString
  if uname.startsWith "_" || decl.userName.hasMacroScopes then
    return false
  let ty ← instantiateMVars decl.type
  if isTypeSort ty then
    return false
  return true

private def findLocalByName? (name : String) : MetaM (Option LocalDecl) := do
  let lctx ← getLCtx
  let mut found : Option LocalDecl := none
  for decl in lctx do
    if !(← isVisibleLocalDecl decl) then
      continue
    if decl.userName.toString == name then
      found := some decl
  pure found

private def pickFreshName (base : String) (taken : List String) : String :=
  if !(taken.contains base) then base
  else
    let stem :=
      if base == "h1" || base == "h2" then "h"
      else base
    let rec loop (i : Nat) (fuel : Nat) : String :=
      match fuel with
      | 0 => s!"{stem}_fresh_{i}"
      | fuel' + 1 =>
        let cand := s!"{stem}{i}"
        if !(taken.contains cand) then cand else loop (i + 1) fuel'
    loop 1 1024

private def getTakenLocalNames : MetaM (List String) := do
  let lctx ← getLCtx
  let mut names : List String := []
  for decl in lctx do
    if !decl.isImplementationDetail && !decl.isAuxDecl then
      names := names ++ [decl.userName.toString]
  pure names

private def getCurrentFVarIds (g : MVarId) : MetaM (Array FVarId) :=
  g.withContext do
    let lctx ← getLCtx
    let mut ids : Array FVarId := #[]
    for decl in lctx do
      ids := ids.push decl.fvarId
    pure ids

private def extractState (goals : List MVarId) : MetaM StateSnapshot := do
  match goals with
  | [] => pure { objects := [], assumptions := [], goals := [] }
  | head :: _ =>
    let (objects, assumptions) ← head.withContext do
      let lctx ← getLCtx
      let mut objs : List ObjectItem := []
      let mut assumps : List AssumptionItem := []
      for decl in lctx do
        if !(← isVisibleLocalDecl decl) then
          continue
        let ty ← instantiateMVars decl.type
        let tyStr := truncateFormatted (normalizeInline (← ppExpr ty).pretty)
        if (← isProp ty) then
          assumps := assumps ++ [{ name := decl.userName.toString, prop := tyStr }]
        else
          objs := objs ++ [{ name := decl.userName.toString, type := tyStr }]
      pure (objs, assumps)
    let mut goalStrs : List String := []
    for g in goals do
      let s ← g.withContext do
        let tgt ← instantiateMVars (← g.getType)
        pure (truncateFormatted (normalizeInline (← ppExpr tgt).pretty))
      goalStrs := goalStrs ++ [s]
    pure { objects, assumptions, goals := goalStrs }

private def checkGoalSizeGuard (goals : List MVarId) : MetaM (Except String Unit) := do
  for g in goals do
    let (goalSz, ctxSz) ← g.withContext do
      let tgt ← instantiateMVars (← g.getType)
      let lctx ← getLCtx
      let mut hSum := 0
      for decl in lctx do
        if (← isVisibleLocalDecl decl) then
          let ty ← instantiateMVars decl.type
          hSum := hSum + ty.sizeWithoutSharing
          if hSum > maxLocalCtxExprSize then
            break
      pure (tgt.sizeWithoutSharing, hSum)
    if goalSz > maxGoalExprSize || ctxSz > maxLocalCtxExprSize then
      return .error "The goal or assumptions grew too large. Try Undo and a simpler rewrite."
  return .ok ()

/-! ### Pack-Operator SafeTerm Elaboration -/

private partial def buildSafeTermStx (pack : GamePack) (lvl : LevelSpec) (t : SafeTerm) :
    TermElabM (Except String Term) := do
  if t.depth > maxTermDepth || t.size > maxTermNodes then
    return .error "Expression is too deeply nested."
  match t with
  | .atom rawTok =>
    let tok := trimStr rawTok
    if tok.length <= 3 && !tok.isEmpty && tok.all Char.isDigit then
      if let some n := tok.toNat? then
        if n > maxNumericLit then
          return .error s!"Number {n} is too large (max {maxNumericLit})."
        return .ok (Syntax.mkNumLit (toString n))
    if !tok.isEmpty && tok.all Char.isDigit then
      return .error s!"Number is too large (max {maxNumericLit})."
    if !isSafeIdent tok then
      return .error s!"Invalid identifier '{tok}'."
    -- 1. Check headGoal's LocalContext FIRST (dynamic variables & hypotheses)
    if let some decl ← findLocalByName? tok then
      return .ok (mkIdent decl.userName)
    -- 2. Allow `rfl` proof term ONLY if `rfl` is unlocked in this level
    if tok == "rfl" then
      if lvl.allowedTactics.contains "rfl" then
        return .ok (← `(Eq.refl _))
      else
        return .error s!"'rfl' is not unlocked in {lvl.slug}."
    -- 3. Check pack's per-level allowlisted global rules (strictly qualified Lean.Name)
    if lvl.allowedRules.contains tok then
      if let some rMeta := pack.findRule? tok then
        return .ok (mkIdent (`_root_ ++ rMeta.constName))
    return .error s!"'{tok}' is not an in-scope variable/assumption or unlocked rule in {lvl.slug}."
  | .app head args =>
    let h := trimStr head
    -- 1. Declarative pack-scoped operators (disambiguated by (symbol, arity))
    if let some spec := pack.findOperator? h args.length then
      match spec.notationKind with
      | .binaryInfix =>
        let .ok l ← buildSafeTermStx pack lvl args[0]! | return .error s!"Invalid left operand of {h}"
        let .ok r ← buildSafeTermStx pack lvl args[1]! | return .error s!"Invalid right operand of {h}"
        return .ok (← `(binop% $(mkIdent (`_root_ ++ spec.constName)) $l $r))
      | .unaryPrefix =>
        let .ok x ← buildSafeTermStx pack lvl args[0]! | return .error s!"Invalid operand of {h}"
        if spec.constName == ``Neg.neg then
          return .ok (← `(-$x))
        else
          return .ok (← `($(mkIdent (`_root_ ++ spec.constName)) $x))
      | .fnApp =>
        let mut acc : Term := mkIdent (`_root_ ++ spec.constName)
        for a in args do
          match (← buildSafeTermStx pack lvl a) with
          | .error e => return .error e
          | .ok argStx => acc ← `($acc $argStx)
        return .ok acc
    -- 2. Function / theorem / hypothesis application
    let .ok base ← buildSafeTermStx pack lvl (.atom h)
      | return .error s!"'{h}' is not available in this level."
    let mut acc := base
    for a in args do
      match (← buildSafeTermStx pack lvl a) with
      | .error e => return .error e
      | .ok argStx => acc ← `($acc $argStx)
    return .ok acc

/-! ### Pack-Agnostic Friendly Error Translation -/

private def friendlyTacticError (pack : GamePack) (op : String) (rule : String) (rev : Bool) (rawMsg : String) : String :=
  if hasSubstr rawMsg "deterministic timeout" || hasSubstr rawMsg "heartbeats" || hasSubstr rawMsg "maximum recursion depth" then
    "That step took too much work for Lean. Try a simpler move."
  else if op == "rfl" then
    "Not identical yet. Both sides of '=' must match completely before snapping rfl."
  else if op == "rw" && (hasSubstr rawMsg "did not find instance" || hasSubstr rawMsg "Did not find") then
    if rev then
      s!"Couldn't find the right-hand side of '{rule}' here. Try turning ← off or choosing another rule."
    else
      s!"Couldn't find a match for '{rule}' here. Try flipping ← or choosing another rule."
  else if op == "exact" then
    "That term doesn't match the current goal exactly yet."
  else if op == "apply" then
    "That rule's conclusion doesn't match the current goal."
  else if op == "intro" then
    "The goal isn't an implication (→), universal (∀), or negation right now, so there is nothing to intro."
  else if op == "use" then
    if hasSubstr rawMsg "type mismatch" || hasSubstr rawMsg "has type" then
      "That witness doesn't have the right type for this existence (∃ / ≤) goal."
    else
      "The current goal isn't an existence (∃ / ≤) goal right now."
  else if op == "left" || op == "right" then
    "The current goal isn't an 'or' (∨) goal right now."
  else if op == "induction" then
    s!"Pick a {pack.hintObjectLabel} variable from Objects to induct on."
  else if op == "cases" then
    s!"Pick a {pack.hintObjectLabel} variable or compound assumption (∧, ∨, ∃, ≤, False) to split into cases."
  else
    "That move doesn't fit the current goal yet."

/-! ### Scoped Inaccessible Binder Renaming for `cases` Subgoals -/

private def countNewInaccessibles (preFVars : Array FVarId) (g : MVarId) : MetaM (Nat × Bool) :=
  g.withContext do
    let lctx ← getLCtx
    let mut c := 0
    let mut firstIsProp := false
    let mut sawFirst := false
    for decl in lctx do
      if !decl.isImplementationDetail && !decl.isAuxDecl && decl.userName.hasMacroScopes && !(preFVars.contains decl.fvarId) then
        if !sawFirst then
          firstIsProp ← isProp (← instantiateMVars decl.type)
          sawFirst := true
        c := c + 1
    pure (c, firstIsProp)

private def renameCasesSubgoal (preFVars : Array FVarId) (g : MVarId) :
    TermElabM (MVarId × String × String × String × List String) := do
  let tag := (← g.getTag).toString
  let lastSeg := (tag.splitOn ".").getLast?.getD tag
  let ctorName := if lastSeg.isEmpty then "_" else lastSeg
  let (nInacc, firstIsProp) ← countNewInaccessibles preFVars g
  let taken ← g.withContext getTakenLocalNames
  let baseHints : List String :=
    if lastSeg == "succ" then ["d"]
    else if lastSeg == "intro" then
      if firstIsProp then ["h1", "h2"] else ["c", "hc"]
    else if lastSeg == "inl" then ["h1"]
    else if lastSeg == "inr" then ["h2"]
    else ["x", "hx"]
  if nInacc == 0 then
    let label :=
      if lastSeg == "zero" then "case 0"
      else if lastSeg.isEmpty then "case"
      else s!"case {lastSeg}"
    return (g, tag, label, ctorName, [])
  let mut chosen : List String := []
  let mut curTaken := taken
  for i in [:nInacc] do
    let base := baseHints.getD i s!"h{i + 1}"
    let fresh := pickFreshName base curTaken
    chosen := chosen ++ [fresh]
    curTaken := curTaken ++ [fresh]
  let mut idents : Array (TSyntax `Lean.binderIdent) := #[]
  for nm in chosen do
    let b ← `(Lean.binderIdent| $(mkIdent (Name.mkSimple nm)):ident)
    idents := idents.push b
  let gRenamed ← Lean.Elab.Tactic.renameInaccessibles g idents
  let label :=
    if lastSeg == "succ" then s!"case succ {chosen.getD 0 "d"}"
    else if lastSeg == "inl" then s!"case left ({chosen.getD 0 "h1"})"
    else if lastSeg == "inr" then s!"case right ({chosen.getD 0 "h2"})"
    else if lastSeg == "intro" then s!"unpack ({", ".intercalate chosen})"
    else s!"case {lastSeg} ({", ".intercalate chosen})"
  let leanPat := s!"{ctorName} {" ".intercalate chosen}"
  return (gRenamed, tag, label, leanPat, chosen)

/-! ### Single-Step Linear Tactic Builder (Core-Compilable Peek Lean) -/

private def buildLinearTactic (pack : GamePack) (lvl : LevelSpec) (headGoal : MVarId) (step : StepNode)
    (extraPeekNames : List String := []) :
    TermElabM (Except String (TSyntax `tactic × String × Bool × Bool)) := do
  let (kind, op) := canonicalOp step
  headGoal.withContext do
    match kind with
    | "simple" =>
      if !(lvl.allowedTactics.contains op) then
        return .error s!"The '{op}' block is not unlocked on this level."
      let tgt := trimStr step.target
      if tgt != "" && !lvl.allowAtHyp then
        return .error "Assumption targeting ('at h') is not unlocked on this level."
      match op with
      | "rfl" =>
        return .ok (← `(tactic| rfl), "rfl", false, false)
      | "left" =>
        return .ok (← `(tactic| apply Or.inl), "apply Or.inl", false, false)
      | "right" =>
        return .ok (← `(tactic| apply Or.inr), "apply Or.inr", false, false)
      | "trivial" =>
        return .ok (← `(tactic| exact True.intro), "exact True.intro", false, false)
      | "contradiction" =>
        return .ok (← `(tactic| contradiction), "contradiction", false, false)
      | "decide" =>
        return .ok (← `(tactic| with_unfolding_all decide), "with_unfolding_all decide", false, false)
      | "symm" =>
        if tgt == "" then
          let stx ← `(tactic| first | apply ProofScratch.eq_symm_apply | apply ProofScratch.ne_symm_apply)
          return .ok (stx, "first | apply ProofScratch.eq_symm_apply | apply ProofScratch.ne_symm_apply", false, false)
        else
          let some decl ← findLocalByName? tgt
            | return .error s!"Assumption '{tgt}' is not in scope."
          let hId := mkIdent decl.userName
          let stx ← `(tactic| symm at $hId:ident)
          return .ok (stx, s!"symm at {tgt}", false, false)
      | "simp_add" =>
        let reqAddRules := ["add_assoc", "add_left_comm", "add_comm"]
        if !(reqAddRules.all lvl.allowedRules.contains) then
          return .error "The 'simp_add' block requires add_assoc, add_left_comm, and add_comm to be unlocked."
        let some rAssoc := pack.findRule? "add_assoc"
          | return .error "Pack does not define 'add_assoc'."
        let some rLComm := pack.findRule? "add_left_comm"
          | return .error "Pack does not define 'add_left_comm'."
        let some rComm := pack.findRule? "add_comm"
          | return .error "Pack does not define 'add_comm'."
        let taken := (← getTakenLocalNames) ++ extraPeekNames
        let fmtRule (short : String) (full : Name) : String :=
          if taken.contains short then qualifyConstName full taken else short
        let sA := fmtRule "add_assoc" rAssoc.constName
        let sL := fmtRule "add_left_comm" rLComm.constName
        let sC := fmtRule "add_comm" rComm.constName
        let iA := mkIdent (`_root_ ++ rAssoc.constName)
        let iL := mkIdent (`_root_ ++ rLComm.constName)
        let iC := mkIdent (`_root_ ++ rComm.constName)
        if tgt == "" then
          let stx ← `(tactic| simp only [$iA:ident, $iL:ident, $iC:ident])
          return .ok (stx, s!"simp only [{sA}, {sL}, {sC}]", false, false)
        else
          let some decl ← findLocalByName? tgt
            | return .error s!"Assumption '{tgt}' is not in scope."
          let hId := mkIdent decl.userName
          let stx ← `(tactic| simp only [$iA:ident, $iL:ident, $iC:ident] at $hId:ident)
          return .ok (stx, s!"simp only [{sA}, {sL}, {sC}] at {tgt}", false, false)
      | "contrapose" =>
        if tgt == "" then
          let goalTy ← instantiateMVars (← headGoal.getType)
          let isImp ← match goalTy with
            | .forallE _ dom body _ => pure (!body.hasLooseBVars && (← isProp dom) && (← isProp body))
            | _ => pure false
          if !isImp then
            return .error "contrapose without 'at h' requires an implication goal (P → Q). Use 'contrapose at h' to contrapose against an assumption."
          let stx ← `(tactic| (apply ProofScratch.contrapose_imp; (try simp only [Classical.not_not])))
          return .ok (stx, "apply ProofScratch.contrapose_imp; try simp only [Classical.not_not]", false, false)
        else
          let some decl ← findLocalByName? tgt
            | return .error s!"Assumption '{tgt}' is not in scope."
          if !(← isProp (← instantiateMVars decl.type)) then
            return .error s!"Cannot apply contrapose at '{tgt}' because it is not a proposition."
          let lctx ← getLCtx
          let hasDep := lctx.any fun d =>
            !d.isImplementationDetail && !d.isAuxDecl && d.fvarId != decl.fvarId && d.type.containsFVar decl.fvarId
          if hasDep then
            return .error s!"Cannot apply contrapose at '{tgt}' because another assumption depends on it."
          let hId := mkIdent decl.userName
          let stx ← `(tactic| (revert $hId:ident; apply ProofScratch.contrapose_imp; (try simp only [Classical.not_not]); intro $hId:ident))
          return .ok (stx, s!"revert {tgt}; apply ProofScratch.contrapose_imp; try simp only [Classical.not_not]; intro {tgt}", false, false)
      | other =>
        return .error s!"Unknown simple block '{other}'."

    | "rw" =>
      if !(lvl.allowedTactics.contains "rw") then
        return .error "The rw block is not unlocked on this level."
      let rule := trimStr step.rule
      if rule == "" then
        return .error "Snap a rule chip into the rw [ _ ] slot first."
      if step.rev && !lvl.allowReverse then
        return .error "Reverse rewrite ← is not unlocked on this level."
      if !step.args.isEmpty && !lvl.allowArgs then
        return .error "Rule arguments are not unlocked on this level."
      let tgt := trimStr step.target
      if tgt != "" && !lvl.allowAtHyp then
        return .error "Assumption targeting ('at h') is not unlocked on this level."
      let termNode : SafeTerm :=
        if step.args.isEmpty then .atom rule else .app rule step.args
      let termStx ← match (← buildSafeTermStx pack lvl termNode) with
        | .ok s => pure s
        | .error errMsg => return .error errMsg
      let taken := (← getTakenLocalNames) ++ extraPeekNames
      let arrow := if step.rev then "← " else ""
      let atStr := if tgt == "" then "" else s!" at {tgt}"
      let termStr := formatSafeTerm termNode false pack.operatorSpecs taken
      let leanLine := s!"rewrite [{arrow}{termStr}]{atStr}"
      let tacStx ←
        if tgt == "" then
          if step.rev then `(tactic| rewrite [← $termStx:term])
          else `(tactic| rewrite [$termStx:term])
        else
          let some decl ← findLocalByName? tgt
            | return .error s!"Assumption '{tgt}' is not in scope."
          let hId := mkIdent decl.userName
          if step.rev then `(tactic| rewrite [← $termStx:term] at $hId:ident)
          else `(tactic| rewrite [$termStx:term] at $hId:ident)
      return .ok (tacStx, leanLine, step.rev, !step.args.isEmpty)

    | "term_tac" =>
      if !(lvl.allowedTactics.contains op) then
        return .error s!"The '{op}' block is not unlocked on this level."
      let some eNode := step.expr
        | return .error s!"Pick a term or rule inside '{op}' first."
      let eStx ← match (← buildSafeTermStx pack lvl eNode) with
        | .ok s => pure s
        | .error errMsg => return .error errMsg
      let taken := (← getTakenLocalNames) ++ extraPeekNames
      let eStr := formatSafeTerm eNode false pack.operatorSpecs taken
      match op with
      | "exact" =>
        return .ok (← `(tactic| exact $eStx), s!"exact {eStr}", false, false)
      | "apply" =>
        return .ok (← `(tactic| apply $eStx), s!"apply {eStr}", false, false)
      | "use" =>
        return .ok (← `(tactic| refine ⟨$eStx, ?_⟩), s!"refine ⟨{eStr}, ?_⟩", false, false)
      | other =>
        return .error s!"Unknown term tactic '{other}'."

    | "have" =>
      if !(lvl.allowedTactics.contains "have") then
        return .error "The 'have' block is not unlocked on this level."
      let some eNode := step.expr
        | return .error "Pick a rule or expression for 'have' first."
      let eStx ← match (← buildSafeTermStx pack lvl eNode) with
        | .ok s => pure s
        | .error errMsg => return .error errMsg
      let taken ← getTakenLocalNames
      let peekNames := taken ++ extraPeekNames
      let rawName := trimStr step.name
      let chosen ←
        if rawName == "" then
          pure (pickFreshName "h" taken)
        else if isSafeUserBinder rawName then
          pure rawName
        else
          return .error s!"Invalid binder name '{rawName}' for 'have'."
      let hId := mkIdent (Name.mkSimple chosen)
      return .ok (← `(tactic| have $hId:ident := $eStx), s!"have {chosen} := {formatSafeTerm eNode false pack.operatorSpecs peekNames}", false, false)

    | "intro" =>
      if !(lvl.allowedTactics.contains "intro") then
        return .error "The 'intro' block is not unlocked on this level."
      let tgt ← whnf (← instantiateMVars (← headGoal.getType))
      let taken ← getTakenLocalNames
      let rawName := trimStr step.name
      let chosen ← do
        if rawName == "" then
          match tgt with
          | .forallE bName bTy _ _ =>
            if (← isProp bTy) then
              pure (pickFreshName "h" taken)
            else
              let bStr := bName.toString
              let base := if isSafeUserBinder bStr then bStr else "x"
              pure (pickFreshName base taken)
          | _ =>
            pure (pickFreshName "h" taken)
        else if isSafeUserBinder rawName then
          pure rawName
        else
          return .error s!"Invalid binder name '{rawName}' for 'intro'."
      let idStx := mkIdent (Name.mkSimple chosen)
      return .ok (← `(tactic| intro $idStx:ident), s!"intro {chosen}", false, false)

    | other =>
      return .error s!"Unknown block type '{other}'."

/-! ### Recursive Single-Pass Tree Evaluator -/

structure BranchEvalOut where
  branches : List BranchState
  snapshots : List StepSnap
  errors : List TreeError
  unsolvedGoals : List MVarId
  leanLines : List String
  usedReverse : Bool
  usedArg : Bool

private def joinStepKey (branchKey : String) (idx : Nat) : String :=
  if branchKey == "" then toString idx else s!"{branchKey}.{idx}"

private def joinBranchKey (stepKey : String) (bIdx : Nat) : String :=
  s!"{stepKey}.b{bIdx}"

/-- Runs a tactic on `headGoal` inside non-recovering elaboration with automatic
    state rollback, error translation, and goal/context size-guard enforcement. -/
private def runTacticChecked
    (pack : GamePack)
    (stepKey branchKey : String)
    (stepIndex : Nat)
    (op rule : String)
    (rev : Bool)
    (headGoal : MVarId)
    (restGoals : List MVarId)
    (tacStx : TSyntax `tactic)
    (overrideFriendly? : Option String := none) :
    TermElabM (Except TreeError (List MVarId)) := do
  let saved ← Term.saveState
  modifyThe Core.State fun s => { s with messages := MessageLog.empty }
  try
    let subgoals ← Elab.Tactic.run headGoal (Elab.Tactic.withoutRecover (Elab.Tactic.evalTactic tacStx))
    let msgLog ← Core.getMessageLog
    if msgLog.hasErrors then
      saved.restore
      let errMsgs ← msgLog.toList.filterMapM fun m => do
        if m.severity == .error then pure (some (← m.toString)) else pure none
      let combined := "\n".intercalate errMsgs
      return .error {
        stepKey, branchKey, stepIndex
        friendly := overrideFriendly?.getD (friendlyTacticError pack op rule rev combined)
        leanMessage := combined
      }
    let liveSubs ← subgoals.filterM fun g => do pure !(← g.isAssignedOrDelayedAssigned)
    match (← checkGoalSizeGuard (liveSubs ++ restGoals)) with
    | .error sizeErr =>
      saved.restore
      return .error { stepKey, branchKey, stepIndex, friendly := sizeErr, leanMessage := sizeErr }
    | .ok () =>
      return .ok liveSubs
  catch e =>
    saved.restore
    let rawMsg ← e.toMessageData.toString
    return .error {
      stepKey, branchKey, stepIndex
      friendly := overrideFriendly?.getD (friendlyTacticError pack op rule rev rawMsg)
      leanMessage := rawMsg
    }

private partial def evalBranch
    (pack : GamePack)
    (lvl : LevelSpec)
    (branchKey : String)
    (caseTag : String)
    (label : String)
    (startGoals : List MVarId)
    (steps : List StepNode)
    (indent : String)
    (initExtraPeekNames : List String := []) : TermElabM BranchEvalOut := do
  let initState ← extractState startGoals
  let mut curGoals := startGoals
  let mut extraPeekNames := initExtraPeekNames
  let mut allBranches : List BranchState := []
  let mut allSnaps : List StepSnap := []
  let mut allErrors : List TreeError := []
  let mut ownErr : Option TreeError := none
  let mut leanLines : List String := []
  let mut prevGoal : Option String := none
  let mut lastGoal : Option String := initState.goals.head?
  let mut usedRev := false
  let mut usedArg := false
  let mut branchSplitUnsolved : List MVarId := []
  let mut hadSplit := false

  let mut idx := 0
  for step in steps do
    if ownErr.isSome then
      break
    let stepKey := joinStepKey branchKey idx
    let (kind, op) := canonicalOp step

    -- Strict C-block ordering guard: block trailing steps if ANY prior C-block has unsolved branches
    if hadSplit && !branchSplitUnsolved.isEmpty then
      let err : TreeError := {
        stepKey, branchKey, stepIndex := idx
        friendly := "Finish all branches inside the C-block above before adding blocks below."
        leanMessage := "unsolved goals remain inside branch"
      }
      ownErr := some err
      allErrors := allErrors ++ [err]
      break

    if curGoals.isEmpty then
      let err : TreeError := {
        stepKey, branchKey, stepIndex := idx
        friendly := "This goal is already solved. Remove extra blocks below."
        leanMessage := "no goals to be solved"
      }
      ownErr := some err
      allErrors := allErrors ++ [err]
      break

    let headGoal := curGoals.head!
    let restGoals := curGoals.tail!

    if kind == "branch" then
      if !(lvl.allowedTactics.contains op) then
        let err : TreeError := {
          stepKey, branchKey, stepIndex := idx
          friendly := s!"The '{op}' block is not unlocked on this level."
          leanMessage := s!"locked tactic {op}"
        }
        ownErr := some err
        allErrors := allErrors ++ [err]
        break

      if op == "induction" then
        if step.branches.length > 2 then
          let err : TreeError := {
            stepKey, branchKey, stepIndex := idx
            friendly := s!"induction accepts at most 2 branches, got {step.branches.length}."
            leanMessage := s!"too many branches for induction: expected <= 2, got {step.branches.length}"
          }
          ownErr := some err
          allErrors := allErrors ++ [err]
          break
        let tgtName := trimStr step.target
        if tgtName == "" then
          let err : TreeError := {
            stepKey, branchKey, stepIndex := idx
            friendly := s!"Pick a {pack.hintObjectLabel} variable inside the induction block first."
            leanMessage := "missing induction target"
          }
          ownErr := some err
          allErrors := allErrors ++ [err]
          break
        let prepRes : Except String (TSyntax `tactic × String × String × String) ← headGoal.withContext do
          let some decl ← findLocalByName? tgtName
            | return .error s!"Variable '{tgtName}' is not in scope."
          let taken ← getTakenLocalNames
          let dName := pickFreshName "d" taken
          let ihName := pickFreshName "hd" (taken ++ [dName])
          let tId := mkIdent decl.userName
          let dId := mkIdent (Name.mkSimple dName)
          let ihId := mkIdent (Name.mkSimple ihName)
          let stx ← `(tactic| induction $tId:ident with | zero => ?_ | succ $dId:ident $ihId:ident => ?_)
          return .ok (stx, tgtName, dName, ihName)
        match prepRes with
        | .error msg =>
          let err : TreeError := { stepKey, branchKey, stepIndex := idx, friendly := msg, leanMessage := msg }
          ownErr := some err
          allErrors := allErrors ++ [err]
          break
        | .ok (tacStx, tName, dName, ihName) =>
          let savedInd ← Term.saveState
          match (← runTacticChecked pack stepKey branchKey idx "induction" "" false headGoal restGoals tacStx) with
          | .error err =>
            ownErr := some err
            allErrors := allErrors ++ [err]
            break
          | .ok liveSubs =>
            if liveSubs.length != 2 then
              savedInd.restore
              let err : TreeError := {
                stepKey, branchKey, stepIndex := idx
                friendly := s!"Can only do induction on a {pack.hintObjectLabel}, not '{tName}'."
                leanMessage := s!"expected 2 induction subgoals, got {liveSubs.length}"
              }
              ownErr := some err
              allErrors := allErrors ++ [err]
              break
            let b0Key := joinBranchKey stepKey 0
            let b1Key := joinBranchKey stepKey 1
            let b0Steps := step.branches.getD 0 []
            let b1Steps := step.branches.getD 1 []
            let out0 ← evalBranch pack lvl b0Key "zero" "case 0" [liveSubs[0]!] b0Steps (indent ++ "  ") extraPeekNames
            let out1 ← evalBranch pack lvl b1Key "succ" s!"case succ {dName} with {ihName}" [liveSubs[1]!] b1Steps (indent ++ "  ") extraPeekNames
            allBranches := allBranches ++ out0.branches ++ out1.branches
            allSnaps := allSnaps ++ [{
              stepKey, stepIndex := idx
              leanLine := s!"induction {tName} with"
              childBranchKeys := [b0Key, b1Key]
              state := ← extractState (out0.unsolvedGoals ++ out1.unsolvedGoals ++ restGoals)
            }] ++ out0.snapshots ++ out1.snapshots
            allErrors := allErrors ++ out0.errors ++ out1.errors
            usedRev := usedRev || out0.usedReverse || out1.usedReverse
            usedArg := usedArg || out0.usedArg || out1.usedArg
            leanLines := leanLines ++ [s!"{indent}induction {tName} with"]
            leanLines := leanLines ++ [s!"{indent}| zero =>"] ++
              (if out0.leanLines.isEmpty then [s!"{indent}  -- base case"] else out0.leanLines)
            leanLines := leanLines ++ [s!"{indent}| succ {dName} {ihName} =>"] ++
              (if out1.leanLines.isEmpty then [s!"{indent}  -- inductive step"] else out1.leanLines)
            branchSplitUnsolved := branchSplitUnsolved ++ out0.unsolvedGoals ++ out1.unsolvedGoals
            hadSplit := true
            curGoals := restGoals
            prevGoal := lastGoal
            lastGoal := (← extractState curGoals).goals.head?

      else if op == "cases" then
        let tgtName := trimStr step.target
        if tgtName == "" then
          let err : TreeError := {
            stepKey, branchKey, stepIndex := idx
            friendly := "Pick a variable or assumption inside the cases block first."
            leanMessage := "missing cases target"
          }
          ownErr := some err
          allErrors := allErrors ++ [err]
          break
        let prepRes : Except String (TSyntax `tactic × String) ← headGoal.withContext do
          let some decl ← findLocalByName? tgtName
            | return .error s!"'{tgtName}' is not in scope."
          let tId := mkIdent decl.userName
          let stx ← `(tactic| cases $tId:ident)
          return .ok (stx, tgtName)
        match prepRes with
        | .error msg =>
          let err : TreeError := { stepKey, branchKey, stepIndex := idx, friendly := msg, leanMessage := msg }
          ownErr := some err
          allErrors := allErrors ++ [err]
          break
        | .ok (tacStx, tName) =>
          let preFVars ← getCurrentFVarIds headGoal
          let savedCases ← Term.saveState
          match (← runTacticChecked pack stepKey branchKey idx "cases" "" false headGoal restGoals tacStx) with
          | .error err =>
            ownErr := some err
            allErrors := allErrors ++ [err]
            break
          | .ok liveSubs =>
            let mut renamedSubs : List (MVarId × String × String × String × List String) := []
            for sg in liveSubs do
              renamedSubs := renamedSubs ++ [← renameCasesSubgoal preFVars sg]

            if renamedSubs.isEmpty then
              if !step.branches.isEmpty then
                savedCases.restore
                let err : TreeError := {
                  stepKey, branchKey, stepIndex := idx
                  friendly := s!"cases {tName} closes the goal directly and does not take sub-branches."
                  leanMessage := s!"unexpected {step.branches.length} branches on 0-subgoal cases"
                }
                ownErr := some err
                allErrors := allErrors ++ [err]
                break
              -- 0 subgoals (e.g., `False` or `x ∈ ∅`): goal closed cleanly
              curGoals := restGoals
              let snapState ← extractState curGoals
              allSnaps := allSnaps ++ [{ stepKey, stepIndex := idx, leanLine := s!"cases {tName}", state := snapState }]
              leanLines := leanLines ++ [s!"{indent}cases {tName}"]
              prevGoal := lastGoal
              lastGoal := snapState.goals.head?
            else if renamedSubs.length == 1 then
              if !step.branches.isEmpty then
                savedCases.restore
                let err : TreeError := {
                  stepKey, branchKey, stepIndex := idx
                  friendly := s!"cases {tName} unpacks inline and does not take sub-branches."
                  leanMessage := s!"unexpected {step.branches.length} branches on 1-subgoal cases"
                }
                ownErr := some err
                allErrors := allErrors ++ [err]
                break
              -- 1 subgoal: flows flat; emit core-compilable `have ⟨...⟩ := tName` (or `cases tName` if 0 binders)
              let (sg0, _, lbl0, _, chosen0) := renamedSubs[0]!
              curGoals := sg0 :: restGoals
              let snapState ← extractState curGoals
              allSnaps := allSnaps ++ [{
                stepKey, stepIndex := idx
                leanLine := s!"cases {tName}"
                comment := some lbl0
                state := snapState
              }]
              if chosen0.isEmpty then
                leanLines := leanLines ++ [s!"{indent}cases {tName}"]
              else
                extraPeekNames := extraPeekNames ++ [tName]
                leanLines := leanLines ++ [s!"{indent}have ⟨{", ".intercalate chosen0}⟩ := {tName}"]
              prevGoal := lastGoal
              lastGoal := snapState.goals.head?
            else
              if step.branches.length > renamedSubs.length then
                savedCases.restore
                let err : TreeError := {
                  stepKey, branchKey, stepIndex := idx
                  friendly := s!"cases {tName} produces {renamedSubs.length} branches, got {step.branches.length}."
                  leanMessage := s!"too many branches for cases: expected <= {renamedSubs.length}, got {step.branches.length}"
                }
                ownErr := some err
                allErrors := allErrors ++ [err]
                break
              -- 2+ subgoals: dynamic C-block mouths
              let mut childKeys : List String := []
              let mut childUnsolved : List MVarId := []
              let mut childSnaps : List StepSnap := []
              let mut bIdx := 0
              leanLines := leanLines ++ [s!"{indent}cases {tName} with"]
              for (sg, cTag, cLabel, leanPat, _) in renamedSubs do
                let bKey := joinBranchKey stepKey bIdx
                childKeys := childKeys ++ [bKey]
                let bSteps := step.branches.getD bIdx []
                let outB ← evalBranch pack lvl bKey cTag cLabel [sg] bSteps (indent ++ "  ") extraPeekNames
                allBranches := allBranches ++ outB.branches
                childSnaps := childSnaps ++ outB.snapshots
                allErrors := allErrors ++ outB.errors
                usedRev := usedRev || outB.usedReverse
                usedArg := usedArg || outB.usedArg
                childUnsolved := childUnsolved ++ outB.unsolvedGoals
                leanLines := leanLines ++ [s!"{indent}| {leanPat} =>"] ++
                  (if outB.leanLines.isEmpty then [s!"{indent}  -- solve {cLabel}"] else outB.leanLines)
                bIdx := bIdx + 1
              allSnaps := allSnaps ++ [{
                stepKey, stepIndex := idx
                leanLine := s!"cases {tName} with"
                childBranchKeys := childKeys
                state := ← extractState (childUnsolved ++ restGoals)
              }] ++ childSnaps
              branchSplitUnsolved := branchSplitUnsolved ++ childUnsolved
              hadSplit := true
              curGoals := restGoals
              prevGoal := lastGoal
              lastGoal := (← extractState curGoals).goals.head?

      else if op == "constructor" then
        if step.branches.length > 2 then
          let err : TreeError := {
            stepKey, branchKey, stepIndex := idx
            friendly := s!"constructor accepts at most 2 branches, got {step.branches.length}."
            leanMessage := s!"too many branches for constructor: expected <= 2, got {step.branches.length}"
          }
          ownErr := some err
          allErrors := allErrors ++ [err]
          break
        let isAndOrIff ← headGoal.withContext do
          let tgt ← whnf (← instantiateMVars (← headGoal.getType))
          pure (tgt.isAppOf ``And || tgt.isAppOf ``Iff)
        if !isAndOrIff then
          let err : TreeError := {
            stepKey, branchKey, stepIndex := idx
            friendly := "constructor only splits 'and' (∧) or 'iff' (↔) goals. Use 'use' for ∃ / ≤."
            leanMessage := "target is not And or Iff"
          }
          ownErr := some err
          allErrors := allErrors ++ [err]
          break
        let tacStx ← `(tactic| constructor)
        let savedCtor ← Term.saveState
        match (← runTacticChecked pack stepKey branchKey idx "constructor" "" false headGoal restGoals tacStx (some "constructor doesn't fit this goal.")) with
        | .error err =>
          ownErr := some err
          allErrors := allErrors ++ [err]
          break
        | .ok liveSubs =>
          if liveSubs.length != 2 then
            savedCtor.restore
            let err : TreeError := {
              stepKey, branchKey, stepIndex := idx
              friendly := "constructor didn't produce two subgoals."
              leanMessage := s!"expected 2 constructor subgoals, got {liveSubs.length}"
            }
            ownErr := some err
            allErrors := allErrors ++ [err]
            break
          let b0Key := joinBranchKey stepKey 0
          let b1Key := joinBranchKey stepKey 1
          let out0 ← evalBranch pack lvl b0Key "left" "left goal" [liveSubs[0]!] (step.branches.getD 0 []) (indent ++ "  ") extraPeekNames
          let out1 ← evalBranch pack lvl b1Key "right" "right goal" [liveSubs[1]!] (step.branches.getD 1 []) (indent ++ "  ") extraPeekNames
          allBranches := allBranches ++ out0.branches ++ out1.branches
          allSnaps := allSnaps ++ [{
            stepKey, stepIndex := idx
            leanLine := "constructor"
            childBranchKeys := [b0Key, b1Key]
            state := ← extractState (out0.unsolvedGoals ++ out1.unsolvedGoals ++ restGoals)
          }] ++ out0.snapshots ++ out1.snapshots
          allErrors := allErrors ++ out0.errors ++ out1.errors
          usedRev := usedRev || out0.usedReverse || out1.usedReverse
          usedArg := usedArg || out0.usedArg || out1.usedArg
          leanLines := leanLines ++ [s!"{indent}constructor"] ++
            [s!"{indent}·"] ++ (if out0.leanLines.isEmpty then [s!"{indent}  -- left goal"] else out0.leanLines) ++
            [s!"{indent}·"] ++ (if out1.leanLines.isEmpty then [s!"{indent}  -- right goal"] else out1.leanLines)
          branchSplitUnsolved := branchSplitUnsolved ++ out0.unsolvedGoals ++ out1.unsolvedGoals
          hadSplit := true
          curGoals := restGoals
          prevGoal := lastGoal
          lastGoal := (← extractState curGoals).goals.head?
      else
        let err : TreeError := { stepKey, branchKey, stepIndex := idx, friendly := s!"Unknown branch block '{op}'.", leanMessage := s!"unknown branch {op}" }
        ownErr := some err
        allErrors := allErrors ++ [err]
        break

    else
      -- Linear tactic step
      if !step.branches.isEmpty then
        let err : TreeError := {
          stepKey, branchKey, stepIndex := idx
          friendly := s!"The '{op}' block does not accept sub-branches."
          leanMessage := s!"unexpected {step.branches.length} branches on linear step '{op}'"
        }
        ownErr := some err
        allErrors := allErrors ++ [err]
        break
      match (← buildLinearTactic pack lvl headGoal step extraPeekNames) with
      | .error msg =>
        let err : TreeError := { stepKey, branchKey, stepIndex := idx, friendly := msg, leanMessage := msg }
        ownErr := some err
        allErrors := allErrors ++ [err]
        break
      | .ok (tacStx, line, stepRev, stepArg) =>
        match (← runTacticChecked pack stepKey branchKey idx op step.rule step.rev headGoal restGoals tacStx) with
        | .error err =>
          ownErr := some err
          allErrors := allErrors ++ [err]
          break
        | .ok newSubgoals =>
          let liveAll ← (newSubgoals ++ restGoals).filterM fun g => do pure !(← g.isAssignedOrDelayedAssigned)
          curGoals := liveAll
          usedRev := usedRev || stepRev
          usedArg := usedArg || stepArg
          leanLines := leanLines ++ [s!"{indent}{line}"]
          let snapState ← extractState curGoals
          allSnaps := allSnaps ++ [{ stepKey, stepIndex := idx, leanLine := line, state := snapState }]
          prevGoal := lastGoal
          lastGoal := snapState.goals.head?
    idx := idx + 1

  let finalUnsolved := branchSplitUnsolved ++ curGoals
  let currentState ← extractState finalUnsolved
  let ownBranch : BranchState := {
    branchKey, caseTag, label
    initial := initState
    current := currentState
    prevGoal := prevGoal
    solved := ownErr.isNone && finalUnsolved.isEmpty && allErrors.isEmpty
    error := ownErr
  }
  pure {
    branches := ownBranch :: allBranches
    snapshots := allSnaps
    errors := allErrors
    unsolvedGoals := finalUnsolved
    leanLines := leanLines
    usedReverse := usedRev
    usedArg := usedArg
  }

/-! ### Top-Level Level Evaluation & Kernel Verification -/

private def makeCoreContext (pack : GamePack) (initHB : Nat) : Core.Context := {
  fileName := "<proofscratch>"
  fileMap := FileMap.ofString ""
  openDecls := pack.openNamespaces.map fun ns => OpenDecl.simple ns []
  initHeartbeats := initHB
  maxHeartbeats := 5000000
  maxRecDepth := 512
  options := Options.empty
    |>.setBool `pp.explicit false
    |>.setBool `pp.unicode.fun true
    |>.set `maxHeartbeats (5000 : Nat)
    |>.set `maxRecDepth (512 : Nat)
}

private def getLevelGoalType (env : Environment) (lvl : LevelSpec) : Except String Expr :=
  match env.find? lvl.propName with
  | some (.defnInfo val) => .ok val.value
  | _ => .error s!"Internal error: level proposition {lvl.propName} not found."

/-- Format a project-compilable Lean 4.33.1 theorem header directly from `introN` fvars & goal. -/
private def buildTheoremHeader (lvl : LevelSpec) (introFVars : Array FVarId) (startGoal : MVarId) : MetaM String :=
  startGoal.withContext do
    withOptions (fun o =>
      o.setBool `pp.explicit false
        |>.setBool `pp.unicode.fun true
        |>.setBool `pp.numericTypes true
    ) do
      let mut binderParts : List String := []
      for fv in introFVars do
        let decl ← fv.getDecl
        let ty ← instantiateMVars decl.type
        let tyStr := truncateFormatted (normalizeInline (← ppExpr ty).pretty)
        if decl.binderInfo.isInstImplicit then
          binderParts := binderParts ++ [s!"[{tyStr}]"]
        else
          binderParts := binderParts ++ [s!"({decl.userName.toString} : {tyStr})"]
      let tgt ← instantiateMVars (← startGoal.getType)
      let goalStr := truncateFormatted (normalizeInline (← ppExpr tgt).pretty)
      let binders := " ".intercalate binderParts
      if binders.isEmpty then
        pure s!"theorem {lvl.worldId}_{lvl.slug} : {goalStr} := by"
      else
        pure s!"theorem {lvl.worldId}_{lvl.slug} {binders} : {goalStr} := by"

private def allowedAxioms : List Name :=
  [``propext, ``Classical.choice, ``Quot.sound]

def evalLevel (env : Environment) (pack : GamePack) (lvl : LevelSpec) (steps : List StepNode) :
    IO EvalResult := do
  let goalType ← match getLevelGoalType env lvl with
    | .ok e => pure e
    | .error msg => throw (IO.userError msg)

  let initHB ← IO.getNumHeartbeats

  let action : TermElabM EvalResult := do
    for ns in pack.openNamespaces do
      Lean.activateScoped ns
    let rootMVar ← mkFreshExprSyntheticOpaqueMVar goalType
    let rootId := rootMVar.mvarId!
    let (introFVars, startGoal) ← rootId.introN lvl.binderNames.length lvl.binderNames
    let initState ← extractState [startGoal]
    let header ← buildTheoremHeader lvl introFVars startGoal

    -- Structural DoS check
    if countStepNodes steps > maxTotalNodes || stepTreeDepth steps > maxTreeDepth then
      let err : TreeError := {
        stepKey := "0", branchKey := "", stepIndex := 0
        friendly := s!"Proof stack is too large (max {maxTotalNodes} blocks, depth {maxTreeDepth})."
        leanMessage := "AST size limit exceeded"
      }
      return {
        packId := pack.id, worldId := lvl.worldId, levelId := lvl.id
        initial := initState
        branches := [{ branchKey := "", caseTag := "root", label := "Proof", initial := initState, current := initState, prevGoal := none, solved := false, error := some err }]
        snapshots := [], objects := initState.objects, assumptions := initState.assumptions, goals := initState.goals
        errors := [err], sorryCount := 0, kernelVerified := false, leanSolved := false, solved := false
        masteryNudge := none, leanTheoremHeader := header, leanProofLines := []
      }

    let out ← evalBranch pack lvl "" "root" "Main Goal" [startGoal] steps "  "
    let mut errors := out.errors
    let mut sorryCount : Nat := 0
    let mut kernelVerified : Bool := false

    if errors.isEmpty && out.unsolvedGoals.isEmpty then
      let proof ← instantiateMVars rootMVar
      if proof.hasSorry then
        sorryCount := 1
      else if proof.hasMVar then
        errors := errors ++ [{
          stepKey := "kernel", branchKey := "", stepIndex := steps.length
          friendly := "Part of the proof still has an unresolved placeholder. Try supplying explicit arguments."
          leanMessage := "proof contains unassigned metavariables"
        }]
      else if proof.sizeWithoutSharing > maxProofExprSize then
        errors := errors ++ [{
          stepKey := "kernel", branchKey := "", stepIndex := steps.length
          friendly := "The generated proof term grew too large for verification. Try a shorter proof."
          leanMessage := s!"proof size {proof.sizeWithoutSharing} exceeds max {maxProofExprSize}"
        }]
      else
        let allowedConsts : List Name := lvl.allowedRules.filterMap fun rid =>
          (pack.findRule? rid).map (·.constName)
        let forbiddenSet := pack.allForbiddenTheorems.filter fun nm => !(allowedConsts.contains nm)
        let usedConsts := proof.getUsedConstants
        let leaked? := usedConsts.find? fun c => forbiddenSet.contains c
        match leaked? with
        | some badConst =>
          errors := errors ++ [{
            stepKey := "kernel", branchKey := "", stepIndex := steps.length
            friendly := s!"Proof referenced a locked theorem ({badConst})."
            leanMessage := s!"forbidden theorem {badConst}"
          }]
        | none =>
          let thmName := Name.mkSimple s!"_ps_verified_{pack.id}_{lvl.worldId}_{lvl.id}"
          let decl := Declaration.thmDecl {
            name := thmName
            levelParams := []
            type := goalType
            value := proof
          }
          try
            Lean.addDecl decl
            let usedAxioms ← Lean.collectAxioms thmName
            if usedAxioms.contains ``sorryAx then
              sorryCount := 1
              kernelVerified := false
            else if usedAxioms.any fun ax => !(allowedAxioms.contains ax) then
              let rogue := usedAxioms.toList.filter fun ax => !(allowedAxioms.contains ax)
              errors := errors ++ [{
                stepKey := "kernel", branchKey := "", stepIndex := steps.length
                friendly := "Proof used an unapproved axiom."
                leanMessage := s!"disallowed axioms: {rogue}"
              }]
            else
              kernelVerified := true
          catch e =>
            let kMsg ← e.toMessageData.toString
            errors := errors ++ [{
              stepKey := "kernel", branchKey := "", stepIndex := steps.length
              friendly := "Lean's kernel rejected this proof."
              leanMessage := kMsg
            }]

    let postErr? : Option TreeError :=
      if out.errors.isEmpty && !errors.isEmpty then errors.head?
      else if sorryCount > 0 then
        some {
          stepKey := "kernel", branchKey := "", stepIndex := steps.length
          friendly := "Proof contains sorry and cannot be verified."
          leanMessage := "proof uses sorry"
        }
      else none
    let finalBranches :=
      match postErr? with
      | none => out.branches
      | some pErr =>
        out.branches.map fun b =>
          if b.branchKey == "" then { b with solved := false, error := b.error.orElse fun _ => some pErr }
          else b

    let finalState ← extractState out.unsolvedGoals
    let leanSolved := errors.isEmpty && out.unsolvedGoals.isEmpty && sorryCount == 0 && kernelVerified
    let mut solved := leanSolved
    let mut masteryNudge : Option String := none
    if leanSolved then
      if lvl.requireReverse && !out.usedReverse then
        solved := false
        masteryNudge := lvl.masteryNudge
      else if lvl.requireArg && !out.usedArg then
        solved := false
        masteryNudge := lvl.masteryNudge

    pure {
      packId := pack.id, worldId := lvl.worldId, levelId := lvl.id
      initial := initState
      branches := finalBranches
      snapshots := out.snapshots
      objects := finalState.objects
      assumptions := finalState.assumptions
      goals := finalState.goals
      errors := errors
      sorryCount := sorryCount
      kernelVerified := kernelVerified
      leanSolved := leanSolved
      solved := solved
      masteryNudge := masteryNudge
      leanTheoremHeader := header
      leanProofLines := out.leanLines
    }

  let (res, _) ← (action.run' {}).run' {} |>.toIO (makeCoreContext pack initHB) { env := env }
  pure res

end ProofScratch.Engine
