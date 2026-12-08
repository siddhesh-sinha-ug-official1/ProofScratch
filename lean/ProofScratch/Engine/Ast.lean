/-
  ProofScratch.Engine.Ast
  DoS limits, safe identifier/binder checks, cumulative-budget SafeTerm & StepNode parsers,
  canonical formatting, DTO structures, and strict JSON encoders.
-/
import Lean
import ProofScratch.GameSchema

open Lean

namespace ProofScratch.Engine

/-! ### Deterministic DoS Bounds & Sanitization -/

def maxLineBytes : Nat := 65536
def maxDrainBytes : Nat := 131072
def maxUidLen : Nat := 64
def maxIdentLen : Nat := 64
def maxTotalNodes : Nat := 64
def maxTreeDepth : Nat := 6
def maxTermDepth : Nat := 5
def maxTermNodes : Nat := 24
def maxGoalExprSize : Nat := 4000
def maxLocalCtxExprSize : Nat := 8000
def maxProofExprSize : Nat := 100000
def maxNumericLit : Nat := 50
def maxBranchesPerStep : Nat := 8
def maxFormattedStrLen : Nat := 16384
def maxResponseBytes : Nat := 1048576

def reservedKeywords : List String := [
  "sorry", "admit", "rfl", "nomatch", "nofun", "opaque",
  "by", "let", "fun", "match", "with", "where", "in", "do", "if",
  "then", "else", "have", "show", "from", "theorem", "def", "lemma", "axiom",
  "forall", "exists", "class", "instance", "structure", "inductive",
  "section", "end", "namespace", "open", "import", "calc", "syntax", "macro",
  "set_option", "at", "using", "mut", "return", "for", "while", "repeat",
  "try", "catch", "finally", "variable", "universe", "abbrev", "example",
  "Type", "Prop", "Sort", "true", "false"
]

def trimStr (s : String) : String :=
  s.trimAscii.toString

def hasSubstr (haystack needle : String) : Bool :=
  (haystack.splitOn needle).length > 1

def normalizeInline (s : String) : String :=
  let parts := s.splitOn "\n" |>.map trimStr |>.filter (· != "")
  " ".intercalate parts

def truncateFormatted (s : String) : String :=
  if s.length <= maxFormattedStrLen then s
  else (s.take maxFormattedStrLen).toString ++ " …"

def isGreekLetter (c : Char) : Bool :=
  (c.val >= 0x0391 && c.val <= 0x03A1) ||
  (c.val >= 0x03A3 && c.val <= 0x03A9) ||
  (c.val >= 0x03B1 && c.val <= 0x03C9)

def isIdentChar (c : Char) : Bool :=
  c.isAlpha || c == '_' || isGreekLetter c

def isSafeIdent (s : String) : Bool :=
  let chars := s.toList
  match chars with
  | [] => false
  | c0 :: rest =>
    chars.length <= maxIdentLen &&
    isIdentChar c0 &&
    rest.all fun c => isIdentChar c || c.isDigit || c == '\''

def isSafeUserBinder (s : String) : Bool :=
  isSafeIdent s && !s.startsWith "_" && !(reservedKeywords.contains s)

/-! ### Strict JSON Field Helpers -/

def getOptStr (j : Json) (k : String) (maxLen : Nat) : Except String String :=
  match j.getObjVal? k with
  | .error _ => .ok ""
  | .ok .null => .ok ""
  | .ok (.str s) =>
    if s.length > maxLen then .error s!"Field '{k}' exceeds max length ({maxLen})"
    else .ok s
  | .ok _ => .error s!"Field '{k}' must be a string"

def getOptBool (j : Json) (k : String) : Except String Bool :=
  match j.getObjVal? k with
  | .error _ => .ok false
  | .ok .null => .ok false
  | .ok (.bool b) => .ok b
  | .ok _ => .error s!"Field '{k}' must be a boolean"

/-! ### Unified Depth- and Budget-Bounded SafeTerm AST -/

inductive SafeTerm where
  | atom (tok : String)
  | app (head : String) (args : List SafeTerm)
  deriving Repr, Inhabited

partial def SafeTerm.depth : SafeTerm → Nat
  | .atom _ => 0
  | .app _ args => 1 + args.foldl (fun acc a => max acc a.depth) 0

partial def SafeTerm.size : SafeTerm → Nat
  | .atom _ => 1
  | .app _ args => 1 + args.foldl (fun acc a => acc + a.size) 0

private def bumpBudget (limit : Nat) (errMsg : String) : StateT Nat (Except String) Unit := do
  let n ← get
  if n >= limit then
    throw errMsg
  set (n + 1)

private def parseSafeTermM (fuel : Nat) (j : Json) : StateT Nat (Except String) SafeTerm := do
  bumpBudget maxTermNodes s!"Expression exceeds maximum nodes ({maxTermNodes})."
  match j with
  | .str s =>
    let t := trimStr s
    if t.isEmpty then throw "Empty term token"
    else if t.length > maxIdentLen then throw s!"Term token exceeds max length ({maxIdentLen})"
    else pure (.atom t)
  | .num n =>
    if n.exponent != 0 || n.mantissa < 0 then
      throw "Numeric literal must be a non-negative integer"
    else
      let v := n.mantissa.toNat
      if v > maxNumericLit then
        throw s!"Numeric literal {v} exceeds max ({maxNumericLit})"
      else
        pure (.atom (toString v))
  | .obj _ =>
    match j.getObjVal? "atom" with
    | .ok (.str tok) =>
      let t := trimStr tok
      if t.isEmpty then throw "Empty atom"
      else if t.length > maxIdentLen then throw s!"Term token exceeds max length ({maxIdentLen})"
      else pure (.atom t)
    | .ok (.num n) =>
      if n.exponent != 0 || n.mantissa < 0 then
        throw "Numeric atom must be a non-negative integer"
      else
        let v := n.mantissa.toNat
        if v > maxNumericLit then throw s!"Numeric literal {v} exceeds max ({maxNumericLit})"
        else pure (.atom (toString v))
    | .ok _ => throw "Term 'atom' must be a string or non-negative integer"
    | .error _ =>
      match fuel with
      | 0 => throw s!"Expression nesting exceeds maximum depth ({maxTermDepth})."
      | fuel' + 1 =>
        let headStr ←
          match j.getObjVal? "head" with
          | .ok (.str s) => pure s
          | .ok .null =>
            match j.getObjVal? "op" with
            | .ok (.str s) => pure s
            | _ => throw "Term object missing string 'atom', 'head', or 'op'"
          | .ok _ => throw "Term 'head' must be a string"
          | .error _ =>
            match j.getObjVal? "op" with
            | .ok (.str s) => pure s
            | .ok _ => throw "Term 'op' must be a string"
            | .error _ => throw "Term object missing 'atom', 'head', or 'op'"
        let hTrim := trimStr headStr
        if hTrim.isEmpty then throw "Term head cannot be empty"
        else if hTrim.length > maxIdentLen then throw s!"Term head exceeds max length ({maxIdentLen})"
        let args ← match j.getObjVal? "args" with
          | .error _ | .ok .null => pure []
          | .ok (.arr arr) =>
            if arr.size > maxTermNodes then throw "Too many arguments in expression"
            else arr.toList.mapM (parseSafeTermM fuel')
          | .ok _ => throw "Term 'args' must be an array"
        pure (.app hTrim args)
  | _ => throw "Invalid term JSON"

def parseSafeTerm (j : Json) : Except String SafeTerm :=
  (parseSafeTermM maxTermDepth j).run' 0

def qualifyConstName (constName : Name) (localNames : List String) : String :=
  let full := constName.toString
  let rootSeg := (full.splitOn ".").headD ""
  if localNames.contains rootSeg then s!"_root_.{full}" else full

partial def formatSafeTerm (t : SafeTerm) (parenthesize : Bool := false)
    (operatorSpecs : List OperatorSpec := []) (localNames : List String := []) : String :=
  match t with
  | .atom tok => tok
  | .app head args =>
    let wrap (s : String) := if parenthesize then s!"({s})" else s
    match operatorSpecs.find? fun sp => sp.symbol == head && sp.arity == args.length with
    | some sp =>
      match sp.leanRenderName with
      | some fnName =>
        let rootSeg := (fnName.splitOn ".").headD ""
        let renderHead :=
          if localNames.contains rootSeg then qualifyConstName sp.constName localNames
          else fnName
        let rendered := args.map (formatSafeTerm · true operatorSpecs localNames)
        wrap s!"{renderHead} {" ".intercalate rendered}"
      | none =>
        match sp.notationKind with
        | .binaryInfix =>
          let l := formatSafeTerm args[0]! true operatorSpecs localNames
          let r := formatSafeTerm args[1]! true operatorSpecs localNames
          wrap s!"{l} {head} {r}"
        | .unaryPrefix =>
          let x := formatSafeTerm args[0]! true operatorSpecs localNames
          if sp.constName == ``Neg.neg then
            wrap s!"-{x}"
          else
            let renderHead :=
              if localNames.contains head then qualifyConstName sp.constName localNames else head
            wrap s!"{renderHead} {x}"
        | .fnApp =>
          let renderHead :=
            if localNames.contains head then qualifyConstName sp.constName localNames else head
          let rendered := args.map (formatSafeTerm · true operatorSpecs localNames)
          wrap s!"{renderHead} {" ".intercalate rendered}"
    | none =>
      if args.isEmpty then
        head
      else
        let rendered := args.map (formatSafeTerm · true operatorSpecs localNames)
        wrap s!"{head} {" ".intercalate rendered}"

/-! ### Tree StepNode AST (Cumulative-Budget Parser) -/

structure StepNode where
  uid : String := ""
  kind : String
  op : String := ""
  rule : String := ""
  rev : Bool := false
  args : List SafeTerm := []
  target : String := ""
  expr : Option SafeTerm := none
  name : String := ""
  branches : List (List StepNode) := []
  deriving Repr

private def liftEx {α : Type} (e : Except String α) : StateT Nat (Except String) α :=
  match e with
  | .ok v => pure v
  | .error msg => throw msg

private def parseStepNodeM (fuel : Nat) (j : Json) : StateT Nat (Except String) StepNode := do
  match fuel with
  | 0 => throw s!"Proof tree exceeds maximum depth ({maxTreeDepth})."
  | fuel' + 1 =>
    bumpBudget maxTotalNodes s!"Proof stack exceeds maximum blocks ({maxTotalNodes})."
    let kind ← liftEx <| match j.getObjVal? "kind" with
      | .ok (.str s) =>
        if s.isEmpty || s.length > 40 then .error "Step 'kind' must be a non-empty string (<= 40 chars)"
        else .ok s
      | _ => .error "Step missing string 'kind'"
    let uid ← liftEx (getOptStr j "uid" maxUidLen)
    let op ← liftEx (getOptStr j "op" 40)
    let rule ← liftEx (getOptStr j "rule" maxIdentLen)
    let rev ← liftEx (getOptBool j "rev")
    match j.getObjVal? "occ" with
    | .error _ | .ok .null => pure ()
    | .ok (.num n) =>
      if n.exponent == 0 && n.mantissa == 0 then pure ()
      else throw "Occurrence targeting ('occ') is not supported."
    | .ok _ => throw "Field 'occ' must be 0 or omitted"
    let target ← liftEx (getOptStr j "target" maxIdentLen)
    let name ← liftEx (getOptStr j "name" maxIdentLen)
    let args ← match j.getObjVal? "args" with
      | .error _ | .ok .null => pure []
      | .ok (.arr arr) =>
        if arr.size > 16 then throw "Too many arguments on step (max 16)"
        else liftEx (arr.toList.mapM parseSafeTerm)
      | .ok _ => throw "Step 'args' must be an array"
    let expr ← match j.getObjVal? "expr" with
      | .ok .null =>
        match j.getObjVal? "witness" with
        | .ok .null | .error _ => pure none
        | .ok wj => pure (some (← liftEx (parseSafeTerm wj)))
      | .ok ej => pure (some (← liftEx (parseSafeTerm ej)))
      | .error _ =>
        match j.getObjVal? "witness" with
        | .ok .null | .error _ => pure none
        | .ok wj => pure (some (← liftEx (parseSafeTerm wj)))
    let branches ← match j.getObjVal? "branches" with
      | .error _ | .ok .null => pure []
      | .ok (.arr arr) =>
        if arr.size > maxBranchesPerStep then
          throw s!"Too many branches on step (max {maxBranchesPerStep})"
        else
          arr.toList.mapM fun b =>
            match b with
            | .arr bs =>
              if bs.size > maxTotalNodes then throw s!"Too many steps in branch (max {maxTotalNodes})"
              else bs.toList.mapM (parseStepNodeM fuel')
            | _ => throw "Each branch must be an array of steps"
      | .ok _ => throw "Step 'branches' must be an array"
    pure { uid, kind, op, rule, rev, args, target, expr, name, branches }

def parseStepNodeList (arr : Array Json) : Except String (List StepNode) :=
  if arr.size > maxTotalNodes then
    .error s!"Proof stack exceeds maximum blocks ({maxTotalNodes})."
  else
    (arr.toList.mapM (parseStepNodeM maxTreeDepth)).run' 0

partial def countStepNodes (steps : List StepNode) : Nat :=
  steps.foldl (fun acc s =>
    acc + 1 + s.branches.foldl (fun bAcc br => bAcc + countStepNodes br) 0
  ) 0

partial def stepTreeDepth (steps : List StepNode) : Nat :=
  steps.foldl (fun acc s =>
    let childD := s.branches.foldl (fun bAcc br => max bAcc (stepTreeDepth br)) 0
    max acc (if s.branches.isEmpty then 1 else 1 + childD)
  ) 0

/-- Normalize shorthand kinds (`rfl`, `induction`, `exact`, ...) into canonical `(kind, op)`. -/
def canonicalOp (s : StepNode) : (String × String) :=
  match s.kind with
  | "simple" => ("simple", s.op)
  | "rfl" | "symm" | "left" | "right" | "simp_add" | "decide" | "trivial" | "contradiction" | "contrapose" =>
    ("simple", s.kind)
  | "rw" => ("rw", "rw")
  | "term_tac" => ("term_tac", s.op)
  | "exact" | "apply" | "use" => ("term_tac", s.kind)
  | "have" => ("have", "have")
  | "intro" => ("intro", "intro")
  | "branch" => ("branch", s.op)
  | "induction" | "cases" | "constructor" => ("branch", s.kind)
  | other => (other, s.op)

/-! ### Output DTOs & Strict JSON Serialization -/

structure ObjectItem where
  name : String
  type : String

structure AssumptionItem where
  name : String
  prop : String

structure StateSnapshot where
  objects : List ObjectItem
  assumptions : List AssumptionItem
  goals : List String

structure TreeError where
  stepKey : String
  branchKey : String
  stepIndex : Nat
  friendly : String
  leanMessage : String

structure BranchState where
  branchKey : String
  caseTag : String
  label : String
  initial : StateSnapshot
  current : StateSnapshot
  prevGoal : Option String
  solved : Bool
  error : Option TreeError

structure StepSnap where
  stepKey : String
  stepIndex : Nat
  leanLine : String
  comment : Option String := none
  childBranchKeys : List String := []
  state : StateSnapshot

structure EvalResult where
  packId : String
  worldId : String
  levelId : Nat
  initial : StateSnapshot
  branches : List BranchState
  snapshots : List StepSnap
  objects : List ObjectItem
  assumptions : List AssumptionItem
  goals : List String
  errors : List TreeError
  sorryCount : Nat
  kernelVerified : Bool
  leanSolved : Bool
  solved : Bool
  masteryNudge : Option String
  leanTheoremHeader : String
  leanProofLines : List String

def objToJson (o : ObjectItem) : Json :=
  Json.mkObj [("name", Json.str o.name), ("type", Json.str o.type)]

def assumptionToJson (a : AssumptionItem) : Json :=
  Json.mkObj [("name", Json.str a.name), ("prop", Json.str a.prop)]

def stateToJson (st : StateSnapshot) : Json :=
  Json.mkObj [
    ("objects", Json.arr (st.objects.map objToJson).toArray),
    ("assumptions", Json.arr (st.assumptions.map assumptionToJson).toArray),
    ("goals", Json.arr (st.goals.map Json.str).toArray)
  ]

def treeErrorToJson (e : TreeError) : Json :=
  Json.mkObj [
    ("stepKey", Json.str e.stepKey),
    ("branchKey", Json.str e.branchKey),
    ("stepIndex", Json.num e.stepIndex),
    ("friendly", Json.str (truncateFormatted e.friendly)),
    ("leanMessage", Json.str (truncateFormatted e.leanMessage))
  ]

def branchStateToJson (b : BranchState) : Json :=
  Json.mkObj [
    ("branchKey", Json.str b.branchKey),
    ("caseTag", Json.str b.caseTag),
    ("label", Json.str b.label),
    ("initial", stateToJson b.initial),
    ("current", stateToJson b.current),
    ("prevGoal", match b.prevGoal with | none => Json.null | some g => Json.str g),
    ("solved", Json.bool b.solved),
    ("error", match b.error with | none => Json.null | some e => treeErrorToJson e)
  ]

def stepSnapToJson (s : StepSnap) : Json :=
  let base : List (String × Json) := [
    ("stepKey", Json.str s.stepKey),
    ("stepIndex", Json.num s.stepIndex),
    ("leanLine", Json.str s.leanLine),
    ("childBranchKeys", Json.arr (s.childBranchKeys.map Json.str).toArray),
    ("objects", Json.arr (s.state.objects.map objToJson).toArray),
    ("assumptions", Json.arr (s.state.assumptions.map assumptionToJson).toArray),
    ("goals", Json.arr (s.state.goals.map Json.str).toArray)
  ]
  let fields := match s.comment with
    | some c => base ++ [("comment", Json.str c)]
    | none => base
  Json.mkObj fields

def ruleMetaToJson (r : RuleMeta) : Json :=
  Json.mkObj [
    ("id", Json.str r.id),
    ("label", Json.str r.label),
    ("statement", Json.str r.statement),
    ("arity", Json.num r.arity),
    ("category", Json.str r.category)
  ]

def levelMetaToJson (lvl : LevelSpec) (initial : StateSnapshot) (header : String) : Json :=
  Json.mkObj [
    ("packId", Json.str lvl.packId),
    ("worldId", Json.str lvl.worldId),
    ("id", Json.num lvl.id),
    ("slug", Json.str lvl.slug),
    ("title", Json.str lvl.title),
    ("subtitle", Json.str lvl.subtitle),
    ("isBoss", Json.bool lvl.isBoss),
    ("allowedTactics", Json.arr (lvl.allowedTactics.map Json.str).toArray),
    ("allowedRules", Json.arr (lvl.allowedRules.map Json.str).toArray),
    ("allowReverse", Json.bool lvl.allowReverse),
    ("allowArgs", Json.bool lvl.allowArgs),
    ("allowAtHyp", Json.bool lvl.allowAtHyp),
    ("requireReverse", Json.bool lvl.requireReverse),
    ("requireArg", Json.bool lvl.requireArg),
    ("unlockBanner", Json.str lvl.unlockBanner),
    ("hint", Json.str lvl.hint),
    ("leanTheoremHeader", Json.str header),
    ("initial", stateToJson initial)
  ]

def evalResultToJson (reqId : String) (res : EvalResult) : Json :=
  let mkPayload (includeSnapshots : Bool) : Json :=
    let branchesObj := Json.mkObj (res.branches.map fun b => (b.branchKey, branchStateToJson b))
    let stepSnapsObj :=
      if includeSnapshots then
        Json.mkObj (res.snapshots.map fun s => (s.stepKey, stepSnapToJson s))
      else
        Json.mkObj []
    Json.mkObj [
      ("id", Json.str reqId),
      ("ok", Json.bool true),
      ("packId", Json.str res.packId),
      ("worldId", Json.str res.worldId),
      ("levelId", Json.num res.levelId),
      ("initial", stateToJson res.initial),
      ("branches", branchesObj),
      ("stepSnapshots", stepSnapsObj),
      ("objects", Json.arr (res.objects.map objToJson).toArray),
      ("assumptions", Json.arr (res.assumptions.map assumptionToJson).toArray),
      ("goals", Json.arr (res.goals.map Json.str).toArray),
      ("errors", Json.arr (res.errors.map treeErrorToJson).toArray),
      ("sorryCount", Json.num res.sorryCount),
      ("kernelVerified", Json.bool res.kernelVerified),
      ("leanSolved", Json.bool res.leanSolved),
      ("solved", Json.bool res.solved),
      ("masteryNudge", match res.masteryNudge with | none => Json.null | some m => Json.str m),
      ("leanTheoremHeader", Json.str res.leanTheoremHeader),
      ("leanProofLines", Json.arr (res.leanProofLines.map Json.str).toArray)
    ]
  let full := mkPayload true
  if full.compress.utf8ByteSize <= maxResponseBytes then full
  else
    let compact := mkPayload false
    if compact.compress.utf8ByteSize <= maxResponseBytes then compact
    else
      Json.mkObj [
        ("id", Json.str reqId),
        ("ok", Json.bool false),
        ("error", Json.str "Evaluation response exceeded the 1 MiB size limit. Try simplifying your proof.")
      ]

end ProofScratch.Engine
