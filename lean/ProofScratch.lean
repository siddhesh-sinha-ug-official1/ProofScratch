/-
  ProofScratch
  Root library for the runtime proof environment and Peek Lean exports.
  Intentionally excludes `ProofScratch.Engine.*` so `import ProofScratch` (and `importModules`
  inside `proofscratch-engine`) depends strictly on Lean's `Init` prelude rather than the
  full Lean compiler (`Lean.*` / `Std.*`).
-/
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
