# Credits & Open-Source Attribution

ProofScratch's Lean 4 proof engine, Node 22 bridge server, and Flutter client are original code licensed under the **Apache License, Version 2.0** (see [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE)).

Aside from the Apache-2.0 theorem progression adapted for the Natural Number Game 4 pack (`lean/ProofScratch/Packs/NNG4.lean`), all mathematical modules, tactic evaluators, level hints, and UI components are independent clean-room implementations. **No source code, tactic scripts, or level prose is copied from GPL-3.0 repositories** (`leanprover-community/lean4game` or `djvelleman/STG4`).

## Game Packs & World Provenance (5 Games · 25 Worlds · 158 Levels)

### 1. Natural Number Game 4 (`lean/ProofScratch/Packs/NNG4.lean` — 9 Worlds, 78 Levels)
- **Worlds:** Tutorial (8), Addition (5), Multiplication (9), Power (9), Implication (11), Algorithm (9), Advanced Addition (6), `≤` World (11), Advanced Multiplication (10).
- **Upstream Projects & Licenses:**
  - **Natural Number Game 4 (`NNG4`):** Created by **Kevin Buzzard** (Imperial College London) and **Jon Eugster** (Heinrich Heine University Düsseldorf), with additional Lean 4 levels by **Sian Carey**, **Ivan Farabella**, and **Archie Browne**, and community contributors ([`leanprover-community/NNG4`](https://github.com/leanprover-community/NNG4), **Apache-2.0**).
  - **Original Lean 3 Natural Number Game:** Created by **Kevin Buzzard** and **Mohammad Pedramfar** ([`ImperialCollegeLondon/natural_number_game`](https://github.com/ImperialCollegeLondon/natural_number_game), **Apache-2.0**).
- **How ProofScratch Adapts It:** Adapts NNG4's 9-world Peano arithmetic theorem sequence and progressive rule-unlock progression under Apache-2.0 into an independent, zero-Mathlib Lean 4 module (`MyNat.lean`, `NNGTheorems.lean`, `Packs/NNG4.lean`) with newly written Scratch-block hints and closed-AST evaluation.

### 2. Set Theory Game (`lean/ProofScratch/Packs/SetTheory.lean` — 5 Worlds, 24 Levels)
- **Worlds:** Subset (5), Complement (5), Intersection (5), Union (5), De Morgan & Distributivity (4).
- **Inspirations & Upstream Licenses:** Topic progression inspired by **Daniel J. Velleman**'s *How to Prove It: A Structured Approach* and his Lean 4 *Set Theory Game* ([`djvelleman/STG4`](https://github.com/djvelleman/STG4), **GPL-3.0**).
- **Provenance:** Independent clean-room zero-Mathlib formalization on predicate sets (`MySet U := U → Prop` in `lean/ProofScratch/SetTheory.lean`) with newly written level hints; zero code or instructional text from `STG4` is copied or distributed.

### 3. A Lean Intro to Logic (`lean/ProofScratch/Packs/Logic.lean` — 4 Worlds, 20 Levels)
- **Worlds:** Implication `→` (5), Conjunction `∧` (5), Disjunction `∨` (5), Negation & Classical `¬` (5).
- **Inspirations & Upstream Licenses:** Inspired by **Mark Fischer**'s *A Lean Intro to Logic* ([`Trequetrum/lean4game-logic`](https://github.com/Trequetrum/lean4game-logic), **MIT**).
- **Provenance:** Independent tactic-block propositional and classical (`Classical.em`) logic curriculum over Lean `Prop`.

### 4. Linear Algebra Game (`lean/ProofScratch/Packs/LinAlg.lean` — 4 Worlds, 22 Levels)
- **Worlds:** Vector Spaces (8), Subspaces (5), Linear Maps & Kernel (5), Inner Products & Orthogonality (4).
- **Inspirations & Upstream Licenses:** Inspired by **Sheldon Axler**'s *Linear Algebra Done Right* and the Duke University Mathematics Department (Duke MATH+) **Linear Algebra Game** ([`ZRTMRH/LinearAlgebraGame`](https://github.com/ZRTMRH/LinearAlgebraGame), **MIT**), led by **Prof. Colleen Robles** (Lean 4 team: **Huiyu Chen**, **Adam Kern**, **Justin Morrill**, **Letian Yang**, project manager **Daniel Zhou**; 2023 Lean 3 team: **Yannan Bai**, **Annapurna Bhattacharya**, **Chun-Hsien Hsu**, **Stavan Jain**, **Kurt Ma**, **Ricardo Prado Cunha**, **Anoushka Sinha**).
- **Provenance:** Independent zero-Mathlib axiomatic formalization (`VecGroup`, `Scalar`, `VecSpace`, `Subspace`, `LinMap`, `InnerProd` in `lean/ProofScratch/LinAlg.lean`), backed by a compile-time `Int` consistency witness in `lean/ProofScratchConsistency.lean`.

### 5. Real Analysis Game (`lean/ProofScratch/Packs/RealAnalysis.lean` — 3 Worlds, 14 Levels)
- **Worlds:** Inequalities & `|x|` (5), Constant & Shifted Sequences (5), Limit Laws & Squeeze Theorem (4).
- **Inspirations & Upstream Licenses:** Inspired by **Alex Kontorovich**'s *Real Analysis, The Game* ([`AlexKontorovich/RealAnalysisGame`](https://github.com/AlexKontorovich/RealAnalysisGame), **Apache-2.0**, Rutgers University Math 311H), **Stephen Abbott**'s *Understanding Analysis*, and **Terence Tao**'s *Analysis I*.
- **Provenance:** Independent zero-Mathlib ordered-field and `ε-N` sequence convergence formalization (`RealField`, `Tendsto` in `lean/ProofScratch/RealAnalysis.lean`), backed by a compile-time dyadic-rational consistency witness in `lean/ProofScratchConsistency.lean`.

## Core Runtimes, Bundled Assets & Conceptual Inspirations

- **Lean 4:** Leonardo de Moura, Sebastian Ullrich, the Lean FRO, and contributors ([`leanprover/lean4`](https://github.com/leanprover/lean4), **Apache-2.0**). Standalone desktop and container distributions bundle the Lean `4.33.1` runtime libraries and minimal `Init` sysroot.
- **Lean 4 Game Server (`lean4game`):** **Alexander Bentkamp**, **Jon Eugster**, **Patrick Massot**, and the Heinrich Heine University Düsseldorf ADAM team ([`leanprover-community/lean4game`](https://github.com/leanprover-community/lean4game), **GPL-3.0**). Conceptual inspiration for interactive browser-playable Lean proof worlds (`adam.math.hhu.de`); ProofScratch implements its own Lean NDJSON evaluator, Node 22 server, and Flutter client and contains no `lean4game` code.
- **Flutter & Dart:** Google and open-source contributors ([`flutter/flutter`](https://github.com/flutter/flutter), **BSD-3-Clause**; compiled package notices ship in `assets/NOTICES`).
- **DejaVu Fonts (v2.37):** Open-source Unicode sans and monospace fonts bundled in `app/assets/fonts/` (`DejaVuSans` and `DejaVuSansMono`) for offline mathematical notation ([`dejavu-fonts/dejavu-fonts`](https://github.com/dejavu-fonts/dejavu-fonts), **Bitstream Vera / Arev / Public Domain**; full license text in [`app/assets/fonts/DEJAVU_LICENSE.txt`](app/assets/fonts/DEJAVU_LICENSE.txt) and registered in the app's **View Licenses** dialog).
- **Scratch Visual Block Grammar & Trademark Notice:** Interlocking puzzle-block visual metaphor inspired by **Scratch** / `scratch-blocks` ([`scratchfoundation/scratch-blocks`](https://github.com/scratchfoundation/scratch-blocks), **Apache-2.0**, MIT Media Lab Lifelong Kindergarten Group & Scratch Foundation). *Scratch is a trademark of the Scratch Foundation, which does not sponsor, endorse, or affiliate with ProofScratch.*
