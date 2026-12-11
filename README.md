# ProofScratch

[![ProofScratch CI](https://github.com/siddhesh-sinha-ug-official1/ProofScratch/actions/workflows/ci.yml/badge.svg)](https://github.com/siddhesh-sinha-ug-official1/ProofScratch/actions/workflows/ci.yml)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-blue.svg)](LICENSE)

ProofScratch is a Flutter application (desktop, web, and mobile) for building formal math proofs with Scratch-style interlocking blocks. Every proof is translated into Lean 4 (`4.33.1`) tactics and verified live by the Lean kernel, shipping 5 math games (25 worlds, 158 levels) with no Mathlib dependency and no third-party npm packages.

## Screenshots

### C-Block Induction Studio

![ProofScratch C-Block Induction Studio](docs/screenshots/cblock-studio.png)

*Branching C-block induction (`zero` and `succ` cases), live Lean 4 goal state, and inline goal diffs.*

### Game Hub & Peek Lean

| Game Hub (5 Games, 25 Worlds, 158 Levels) | Peek Lean (`import ProofScratch`) |
| :---: | :---: |
| ![ProofScratch Game Hub](docs/screenshots/game-hub.png) | ![ProofScratch Peek Lean Modal](docs/screenshots/peek-lean.png) |

## Quick Start

### Option 1: One-Click Windows Installer (No `elan`, Admin Prompt, or Node.js)

1. Go to [**GitHub Releases**](https://github.com/siddhesh-sinha-ug-official1/ProofScratch/releases/latest) and download **`proofscratch-windows-x64-setup.exe`**.
2. Double-click to install ProofScratch (installs per-user with Start Menu and optional Desktop shortcuts; bundles the compiled `proofscratch-engine` and minimal `Init`-only Lean 4 runtime).
3. **Updating when new levels ship:** Open **More (⋮) -> Check for Updates** inside the app (or visit GitHub Releases) and run the newer `proofscratch-windows-x64-setup.exe`. It upgrades in place while keeping your saved proofs and progress.

Prefer a portable archive or Linux? Download `proofscratch-windows-x64.zip` or `proofscratch-linux-x64.tar.gz` plus `SHA256SUMS.txt` from **GitHub Releases**, verify the checksum, extract, and run `proofscratch_app.exe` (Windows) or `./proofscratch_app` (Linux).

*(Developers can also build the Windows installer locally with Inno Setup 6 via `powershell -ExecutionPolicy Bypass -File .\scripts\build_windows_installer.ps1`.)*

### Option 2: Run from Source

**Prerequisites:**

- **Lean `4.33.1`** via [`elan`](https://github.com/leanprover/elan/releases): `elan toolchain install leanprover/lean4:v4.33.1`
- **Flutter `3.50.1`** (Dart `3.14.0`): [Flutter install guide](https://docs.flutter.dev/get-started/install)
- **Node.js `>= 22`** (`22 LTS`, needed only for Web/LAN server mode and test suites)

`start.ps1` and `start.sh` check prerequisites, build `proofscratch-engine` and the Flutter bundle if missing, and launch the selected mode:

| Mode | Windows (PowerShell) | macOS / Linux |
| :--- | :--- | :--- |
| **Desktop App (offline, no Node.js)** | `powershell -ExecutionPolicy Bypass -File .\start.ps1 -Desktop` | `./start.sh --desktop` |
| **Local Web App (`http://127.0.0.1:4317`)** | `powershell -ExecutionPolicy Bypass -File .\start.ps1` | `./start.sh` |
| **Classroom / LAN Host (`0.0.0.0:4317`)** | `powershell -ExecutionPolicy Bypass -File .\start.ps1 -Lan` | `./start.sh --lan` |
| **Rebuild after `git pull`** | Add `-Rebuild` | Add `--rebuild` |

### Option 3: Docker & Fly.io

```bash
# Multi-stage container (non-root Node 22 + Init-only Lean 4.33.1 sysroot + offline Web UI)
docker build -t proofscratch .
docker run -p 8080:8080 proofscratch

# Fly.io (uncomment and set a unique `app = "..."` in fly.toml first)
fly launch --copy-config
fly deploy
```

## Included Games

5 games, 25 worlds, and 158 levels. Toggle **Unlock All** on the Game Hub or World Map to open any world or boss level immediately.

| Game | Worlds | Levels | Topics Covered |
| :--- | :---: | :---: | :--- |
| **Natural Number Game 4** | 9 | 78 | Peano arithmetic on custom `MyNat`: Tutorial, Addition, Multiplication, Power, Implication, Algorithm, Adv. Addition, `≤` World, Adv. Multiplication |
| **Set Theory Game** | 5 | 24 | Predicate sets (`α → Prop`): Subset, Complement, Intersection, Union, De Morgan's Laws, Distributivity |
| **A Lean Intro to Logic** | 4 | 20 | Propositional logic in `Prop`: Implication (`→`), Conjunction (`∧`), Disjunction (`∨`), Negation (`¬`), Classical Logic |
| **Linear Algebra Game** | 4 | 22 | Abstract vector spaces, subspaces, linear maps, kernels, inner products, and Pythagoras |
| **Real Analysis Game** | 3 | 14 | Ordered field inequalities, absolute-value identities, `ε-N` convergence, Limit Sum Law, Squeeze Theorem, and uniqueness of limits |

## How It Works

```mermaid
flowchart LR
    UI["Flutter 3.50.1 Client<br/>(Desktop, Web, Mobile)"]
    Local["LocalLeanBackend<br/>(Direct NDJSON IPC)"]
    HTTP["RemoteHttpBackend<br/>(HTTPS or LAN HTTP)"]
    Server["Node 22 Server<br/>(WorkerPool, Rate Limits, Static Assets)"]
    Lean["proofscratch-engine<br/>(Lean 4.33.1 Init-Only Env)"]

    UI -->|"Desktop"| Local
    UI -->|"Web / Mobile / LAN"| HTTP
    Local -->|"NDJSON"| Lean
    HTTP -->|"POST /api/eval"| Server
    Server -->|"NDJSON"| Lean
```

- **Closed JSON AST:** Clients submit bounded block-tree ASTs (`StepNode` and `SafeTerm`) rather than raw Lean source. Both Node (`server/validation.mjs`) and Lean (`Engine/Ast.lean`) enforce node, depth, and framing limits, and `Engine/Evaluator.lean` restricts each level to its unlocked tactics, theorems, and operators.
- **Lean 4 kernel verification:** Completed proofs are checked via `Lean.addDecl` on a per-request environment copy and audited via `Lean.collectAxioms` (allowing only `propext`, `Classical.choice`, and `Quot.sound`) with zero `sorry` placeholders. The runtime environment imports only Lean's `Init` library and `ProofScratch`, while a separate compile-time `ProofScratchConsistency` library verifies non-trivial consistency models for `LinAlg` (`Int`) and `RealAnalysis` (`Dyadic`).
- **Direct Desktop IPC vs. Node 22 bridge:** Desktop builds spawn `proofscratch-engine` directly over stdin/stdout NDJSON with no Node.js runtime. Web and mobile builds connect over HTTP/HTTPS to a zero-dependency Node 22 server exposing `/api/health`, `/api/packs`, and `/api/eval`.
- **Offline-first builds & project-compilable export:** Web builds bundle CanvasKit and DejaVu Unicode math fonts locally (`--no-web-resources-cdn`). **Peek Lean** exports project-compilable Lean 4 code (`import ProofScratch`) verified across all 158 levels in CI.

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the request lifecycle, HTTP API contract, module layout, and design tradeoffs.

## Development & Verification

Run from the repository root:

```bash
# Build Lean 4.33.1 engine, ProofScratch, and ProofScratchConsistency
(cd lean && lake build)

# Run Node server unit tests and 158-level Lean E2E + Peek Lean compile suite
node --test server/test-server.mjs
node server/test-e2e.mjs

# Format, analyze, test, and build the offline Flutter Web client
(cd app && flutter pub get --enforce-lockfile && dart format --output=none --set-exit-if-changed lib test && dart analyze --fatal-infos && flutter test && flutter build web --release --no-web-resources-cdn --suppress-analytics)

# Check repository hygiene (secrets, local paths, live sorry tokens)
node scripts/check_hygiene.mjs
```

## Contact & Feedback

- **Maintainer:** Siddhesh Sinha ([@siddhesh-sinha-ug-official1](https://github.com/siddhesh-sinha-ug-official1))
- **Direct Contact & Collaboration:** Email [**`siddhesh.sinha.ug.official1@gmail.com`**](mailto:siddhesh.sinha.ug.official1@gmail.com) or open a [Collaboration / General Inquiry](https://github.com/siddhesh-sinha-ug-official1/ProofScratch/issues/new/choose).
- **Bug Reports & Feature Ideas:** Open an issue via [GitHub Issues](https://github.com/siddhesh-sinha-ug-official1/ProofScratch/issues/new/choose), or copy a path-redacted diagnostic report from inside the app via **More (⋮) -> Report a Bug**.
- **Security Vulnerabilities:** Report privately via [GitHub Security Advisories](https://github.com/siddhesh-sinha-ug-official1/ProofScratch/security/advisories/new) — see [`SECURITY.md`](SECURITY.md).

## License & Credits

- Licensed under the **Apache License, Version 2.0**. See [`LICENSE`](LICENSE), [`NOTICE`](NOTICE), and [`CREDITS.md`](CREDITS.md).
- See [`CONTRIBUTING.md`](CONTRIBUTING.md), [`SECURITY.md`](SECURITY.md), and [`CHANGELOG.md`](CHANGELOG.md).
