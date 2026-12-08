/-
  ProofScratch.Main
  Thin entrypoint: pack registry, startup pack validation, bounded NDJSON protocol loop,
  and cached pack catalog generation.
-/
import Lean
import ProofScratch.Tactics
import ProofScratch.MyNat
import ProofScratch.NNGTheorems
import ProofScratch.SetTheory
import ProofScratch.LinAlg
import ProofScratch.RealAnalysis
import ProofScratch.GameSchema
import ProofScratch.Packs.NNG4
import ProofScratch.Packs.SetTheory
import ProofScratch.Packs.Logic
import ProofScratch.Packs.LinAlg
import ProofScratch.Packs.RealAnalysis
import ProofScratch.Engine.Ast
import ProofScratch.Engine.Evaluator

open Lean

namespace ProofScratch.Engine

def allPacks : List GamePack := [
  ProofScratch.Packs.NNG4.nng4Pack,
  ProofScratch.Packs.SetTheoryPack.setTheoryPack,
  ProofScratch.Packs.LogicPack.logicPack,
  ProofScratch.Packs.LinAlgPack.linalgPack,
  ProofScratch.Packs.RealAnalysisPack.realAnalysisPack
]

def findPack? (packId : String) : Option GamePack :=
  allPacks.find? (·.id == packId)

private def buildPacksPayload (env : Environment) : IO Json := do
  let mut packJsons : Array Json := #[]
  for pack in allPacks do
    let mut worldJsons : Array Json := #[]
    for world in pack.worlds do
      let mut lvlJsons : Array Json := #[]
      for lvl in world.levels do
        let ev ← evalLevel env pack lvl []
        lvlJsons := lvlJsons.push (levelMetaToJson lvl ev.initial ev.leanTheoremHeader)
      worldJsons := worldJsons.push (Json.mkObj [
        ("id", Json.str world.id),
        ("title", Json.str world.title),
        ("shortTitle", Json.str world.shortTitle),
        ("description", Json.str world.description),
        ("icon", Json.str world.icon),
        ("tier", Json.num world.tier),
        ("requires", Json.arr (world.requires.map Json.str).toArray),
        ("levels", Json.arr lvlJsons)
      ])
    packJsons := packJsons.push (Json.mkObj [
      ("id", Json.str pack.id),
      ("title", Json.str pack.title),
      ("subtitle", Json.str pack.subtitle),
      ("openNamespaces", Json.arr (pack.openNamespaces.map fun ns => Json.str ns.toString).toArray),
      ("operators", Json.arr (pack.operators.map Json.str).toArray),
      ("rules", Json.arr (pack.rules.map ruleMetaToJson).toArray),
      ("worlds", Json.arr worldJsons)
    ])
  pure <| Json.mkObj [
    ("ok", Json.bool true),
    ("leanVersion", Json.str Lean.versionString),
    ("packs", Json.arr packJsons)
  ]

private def extractReqIdBestEffort (line : String) : String :=
  match Json.parse line with
  | .ok j => (j.getObjValAs? String "id").toOption.getD ""
  | .error _ => ""

private def handleLine (env : Environment) (packsCache : IO.Ref (Option Json)) (line : String) : IO Json := do
  match Json.parse line with
  | .error err =>
    pure <| Json.mkObj [("id", Json.str ""), ("ok", Json.bool false), ("error", Json.str s!"Invalid JSON: {err}")]
  | .ok j =>
    let reqId := (j.getObjValAs? String "id").toOption.getD ""
    let cmd := (j.getObjValAs? String "cmd").toOption.getD ""
    match cmd with
    | "ping" =>
      pure <| Json.mkObj [
        ("id", Json.str reqId),
        ("ok", Json.bool true),
        ("pong", Json.bool true),
        ("leanVersion", Json.str Lean.versionString)
      ]
    | "packs" =>
      let cached? ← packsCache.get
      let payload ← match cached? with
        | some p => pure p
        | none =>
          let built ← buildPacksPayload env
          packsCache.set (some built)
          pure built
      match payload with
      | .obj m => pure (.obj (m.insert "id" (Json.str reqId)))
      | other => pure other
    | "eval" =>
      let packId ← match j.getObjValAs? String "packId" with
        | .ok s => pure s
        | .error _ => return Json.mkObj [("id", Json.str reqId), ("ok", Json.bool false), ("error", Json.str "Missing or invalid string 'packId'")]
      let worldId ← match j.getObjValAs? String "worldId" with
        | .ok s => pure s
        | .error _ => return Json.mkObj [("id", Json.str reqId), ("ok", Json.bool false), ("error", Json.str "Missing or invalid string 'worldId'")]
      let levelId ← match j.getObjVal? "levelId" with
        | .ok (.num n) =>
          if n.exponent == 0 && n.mantissa >= 0 then pure n.mantissa.toNat
          else return Json.mkObj [("id", Json.str reqId), ("ok", Json.bool false), ("error", Json.str "Field 'levelId' must be a non-negative integer")]
        | _ => return Json.mkObj [("id", Json.str reqId), ("ok", Json.bool false), ("error", Json.str "Missing or invalid integer 'levelId'")]
      let some pack := findPack? packId
        | return Json.mkObj [("id", Json.str reqId), ("ok", Json.bool false), ("error", Json.str s!"Unknown packId '{packId}'")]
      let some lvl := pack.findLevel? worldId levelId
        | return Json.mkObj [("id", Json.str reqId), ("ok", Json.bool false), ("error", Json.str s!"Unknown level {packId}/{worldId}/{levelId}")]
      let stepsArr ← match j.getObjVal? "steps" with
        | .ok (.arr arr) => pure arr
        | _ => return Json.mkObj [("id", Json.str reqId), ("ok", Json.bool false), ("error", Json.str "Missing or invalid array 'steps'")]
      match parseStepNodeList stepsArr with
      | .error err =>
        pure <| Json.mkObj [("id", Json.str reqId), ("ok", Json.bool false), ("error", Json.str s!"Invalid steps: {err}")]
      | .ok steps =>
        let res ← evalLevel env pack lvl steps
        pure (evalResultToJson reqId res)
    | other =>
      pure <| Json.mkObj [("id", Json.str reqId), ("ok", Json.bool false), ("error", Json.str s!"Unknown command '{other}'")]

/-! ### Bounded Stdin Framing (64 KiB cap, 128 KiB drain-or-exit)
    Note: `stdin.read 1` pulls from libc's buffered `FILE*` without blocking past `\n`
    on a persistent NDJSON pipe (unlike `stdin.read 4096`, whose `fread` waits for EOF
    or 4096 bytes), while enforcing a strict 64 KiB memory bound before JSON parsing. -/

private inductive BoundedLineResult where
  | eof
  | line (s : String)
  | overflowSynced
  | overflowFatal
  | invalidUtf8

private def stripTrailingCR (bytes : ByteArray) : ByteArray :=
  if bytes.size > 0 && bytes.get! (bytes.size - 1) == 0x0D then
    bytes.extract 0 (bytes.size - 1)
  else
    bytes

private def readBoundedLine (stdin : IO.FS.Stream) : IO BoundedLineResult := do
  let mut buf : ByteArray := ByteArray.empty
  let mut totalBytes : Nat := 0
  let mut overflowed : Bool := false
  repeat do
    let chunk ← stdin.read 1
    if chunk.isEmpty then
      if totalBytes == 0 then
        return .eof
      else if overflowed then
        return .overflowSynced
      else
        let rawLine := stripTrailingCR buf
        match String.fromUTF8? rawLine with
        | some s => return .line s
        | none => return .invalidUtf8
    let b := chunk.get! 0
    if b == 0x0A then
      if overflowed then
        return .overflowSynced
      let rawLine := stripTrailingCR buf
      match String.fromUTF8? rawLine with
      | some s => return .line s
      | none => return .invalidUtf8
    totalBytes := totalBytes + 1
    if totalBytes > maxDrainBytes then
      return .overflowFatal
    if totalBytes > maxLineBytes then
      overflowed := true
    else
      buf := buf.push b
  return .eof

end ProofScratch.Engine

unsafe def main : IO UInt32 := do
  match ProofScratch.validateAllPacks ProofScratch.Engine.allPacks with
  | .error msg =>
    IO.eprintln s!"[ProofScratch] Pack validation failed: {msg}"
    return 1
  | .ok () => pure ()

  Lean.enableInitializersExecution
  Lean.initSearchPath (← Lean.findSysroot)
  let env ← Lean.importModules #[{ module := `ProofScratch }] {} (loadExts := true)
  let packsCache ← IO.mkRef (none : Option Json)
  let stdin ← IO.getStdin
  let stdout ← IO.getStdout
  let readyMsg := Json.mkObj [
    ("type", Json.str "ready"),
    ("leanVersion", Json.str Lean.versionString)
  ]
  stdout.putStrLn readyMsg.compress
  stdout.flush

  repeat do
    match (← ProofScratch.Engine.readBoundedLine stdin) with
    | .eof =>
      return 0
    | .overflowSynced =>
      let errMsg := Json.mkObj [
        ("id", Json.str ""),
        ("ok", Json.bool false),
        ("error", Json.str "Request exceeds 64 KiB limit")
      ]
      stdout.putStrLn errMsg.compress
      stdout.flush
    | .overflowFatal =>
      let errMsg := Json.mkObj [
        ("id", Json.str ""),
        ("ok", Json.bool false),
        ("error", Json.str "Request exceeds 128 KiB framing limit; terminating worker")
      ]
      stdout.putStrLn errMsg.compress
      stdout.flush
      return 2
    | .invalidUtf8 =>
      let errMsg := Json.mkObj [
        ("id", Json.str ""),
        ("ok", Json.bool false),
        ("error", Json.str "Invalid UTF-8 bytes in NDJSON request")
      ]
      stdout.putStrLn errMsg.compress
      stdout.flush
    | .line line =>
      let trimmed := ProofScratch.Engine.trimStr line
      if trimmed.isEmpty then
        continue
      let resp ← try
        ProofScratch.Engine.handleLine env packsCache trimmed
      catch e =>
        let reqId := ProofScratch.Engine.extractReqIdBestEffort trimmed
        pure <| Json.mkObj [
          ("id", Json.str reqId),
          ("ok", Json.bool false),
          ("error", Json.str s!"Internal Lean evaluation error: {e}")
        ]
      stdout.putStrLn resp.compress
      stdout.flush
  return 0
