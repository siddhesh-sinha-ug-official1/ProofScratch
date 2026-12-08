# Credits & Open-Source Attribution

**ProofScratch** is an open-source Scratch-style visual block interface for formal theorem proving in Lean 4, licensed under **Apache-2.0** (see [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE)).

## Mathematical Curricula & Upstream Projects

- **Natural Number Game 4 (NNG4)** — created by **Kevin Buzzard** (Imperial College London), **Jon Eugster** (Heinrich Heine University Düsseldorf), and contributors at [`leanprover-community/NNG4`](https://github.com/leanprover-community/NNG4) (**Apache-2.0**).
  - The 9-world Peano progression (`Tutorial`, `Addition`, `Multiplication`, `Power`, `Implication`, `Algorithm`, `Advanced Addition`, `≤ World`, `Advanced Multiplication`) and its progressive tactic/theorem unlocking curve are adapted from NNG4 into a self-contained, zero-Mathlib Lean 4.33.1 module.
- **Set Theory Game** — curriculum inspired by **Daniel J. Velleman**'s *How to Prove It* and the Lean 4 Set Theory Game ([`djvelleman/STG4`](https://github.com/djvelleman/STG4), **MIT**): `Subset`, `Complement`, `Intersection`, `Union`, and `De Morgan & Distributivity`.
- **A Lean Intro to Logic** — curriculum inspired by the Lean 4 Logic Game ([`trequetrum/lean4game-logic`](https://github.com/trequetrum/lean4game-logic), **MIT**): Implication (`→`), Conjunction (`∧`), Disjunction (`∨`), Negation (`¬`), and Classical Logic.
- **Linear Algebra Game** — foundational vector space, subspace, linear map, and inner product theorems inspired by **Sheldon Axler**'s *Linear Algebra Done Right* and the HHU Lean Linear Algebra Game ([`hhu-adam/Robo`](https://github.com/hhu-adam/Robo) / [`leanprover-community/lean4game`](https://github.com/leanprover-community/lean4game), **Apache-2.0**).
- **Real Analysis Game** — `ε-N` sequence convergence, Limit Laws, Squeeze Theorem, and Uniqueness of Limits inspired by **Alex Kontorovich**'s Real Analysis Game ([`AlexKontorovich/RealAnalysisGame`](https://github.com/AlexKontorovich/RealAnalysisGame), **Apache-2.0**) and **Stephen Abbott**'s *Understanding Analysis*.

## Core Platform & Design Language

- **Lean 4** — created by Leonardo de Moura, Sebastian Ullrich, the **Lean FRO**, and contributors ([`leanprover/lean4`](https://github.com/leanprover/lean4), **Apache-2.0**).
- **Lean 4 Game Server (`lean4game`)** — created by the Heinrich Heine University Düsseldorf ADAM team ([`leanprover-community/lean4game`](https://github.com/leanprover-community/lean4game), **Apache-2.0**).
- **Flutter & Dart** — Google and open-source contributors ([`flutter/flutter`](https://github.com/flutter/flutter), **BSD-3-Clause**).
- **Scratch 3.0** — interlocking puzzle-block visual language pioneered by the MIT Media Lab Lifelong Kindergarten Group ([`scratchfoundation/scratch-blocks`](https://github.com/scratchfoundation/scratch-blocks), **Apache-2.0**).
- **DejaVu Fonts (v2.37)** — open-source Unicode sans & monospace fonts bundled locally in `app/assets/fonts/` for 100% offline mathematical notation rendering ([`dejavu-fonts/dejavu-fonts`](https://github.com/dejavu-fonts/dejavu-fonts), see [`app/assets/fonts/DEJAVU_LICENSE.txt`](app/assets/fonts/DEJAVU_LICENSE.txt)).

Every single level in ProofScratch (all **5 games, 25 worlds, 158 levels**) is genuinely verified at runtime by the **Lean 4.33.1 kernel** with zero `sorry` placeholders and zero custom axioms.
