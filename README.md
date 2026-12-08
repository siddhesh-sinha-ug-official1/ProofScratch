# ProofScratch

**Snap Scratch blocks. Prove real theorems in Lean 4.**

[![ProofScratch CI](https://github.com/siddhesh-sinha-ug-official1/ProofScratch/actions/workflows/ci.yml/badge.svg)](https://github.com/siddhesh-sinha-ug-official1/ProofScratch/actions/workflows/ci.yml)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-blue.svg)](LICENSE)
[![Lean 4.33.1](https://img.shields.io/badge/Lean-4.33.1-4350D1.svg)](lean/lean-toolchain)
[![Flutter 3.50.1](https://img.shields.io/badge/Flutter-3.50.1-1D5FD6.svg)](app/pubspec.yaml)

ProofScratch turns formal theorem proving into an interlocking **Scratch 3.0 drag-and-drop block game** — verified live by a real, zero-`sorry` **Lean 4.33.1 kernel** across **5 complete math games, 25 worlds, and 158 levels**, built as a **6-platform Flutter 3.50.1 app** (Windows, macOS, Linux, Web, Android, iOS) with **zero Mathlib download**, **zero npm dependencies**, and **100% offline capability**.

---

## Visual Tour

### Interactive C-Block Induction Studio (Live Lean 4 Kernel + Goal Diff)
![ProofScratch C-Block Induction Studio](docs/screenshots/cblock-studio.png)

### Five Complete Math Games & Standalone Compilable Lean 4 Export
| Game Hub (5 Games · 25 Worlds · 158 Levels) | Peek Lean (158/158 Standalone-Compilable Proofs) |
| :---: | :---: |
| ![ProofScratch Game Hub](docs/screenshots/game-hub.png) | ![ProofScratch Peek Lean Modal](docs/screenshots/peek-lean.png) |

---

## Why ProofScratch?

| Design Dimension | ProofScratch Approach |
| :--- | :--- |
| **Genuine Soundness** | Every solved proof is type-checked by Lean 4.33.1 via `Lean.addDecl` on an isolated environment copy and audited with `Lean.collectAxioms` (`sorryCount == 0`, only `{propext, Classical.choice, Quot.sound}`). |
| **Safe Untrusted Proof Eval** | Clients never submit arbitrary Lean text — only bounded JSON ASTs (`SafeTerm` / `StepNode`) over 18 allowlisted tactics and per-level unlocked theorems/operators, guarded by `maxRecDepth = 512`, `maxHeartbeats = 5,000,000`, and `64 KiB` NDJSON framing caps. |
| **Zero-Mathlib Fast Builds** | Self-contained core Lean theories (`MyNat`, `NNGTheorems`, `SetTheory`, `LinAlg`, `RealAnalysis`, `Tactics`) compile cold in **~22 seconds** with **~8 ms** average level evaluation — no multi-gigabyte Mathlib download. |
| **100% Air-Gapped Classroom Ready** | Flutter Web builds with `--no-web-resources-cdn`, locally bundled DejaVu Unicode math fonts (`⊢`, `ℕ`, `ℝ`, `→`, `←`, `∀`, `∃`, `∪`, `∩`, `⌫`), and strict CSP (`connect-src 'self'`) — zero third-party CDN requests on offline campus Wi-Fi. |
| **True Scratch Ergonomics** | Drag-and-drop blocks from the Block Tray or reorder directly on the canvas — plus 1-tap snapping, auto-folding solved C-block branches, **0 ms Step-Cursor Time-Travel**, LCS Goal Diff, and 50-step Undo/Redo (`Ctrl/Cmd+Z`, `Ctrl/Cmd+Y`). |

---

## Architecture

```mermaid
flowchart LR
    UI["Flutter 3.50.1 Client\n(Desktop · Web · Mobile · Drag-and-Drop)"]
    Local["LocalLeanBackend\n(Direct NDJSON IPC,\nzero Node.js on Desktop)"]
    HTTP["RemoteHttpBackend\n(Single-Flight HTTPS / LAN HTTP)"]
    Server["Node 22 Zero-Dep Server\n(WorkerPool · Rate Limits ·\nMetrics · Offline Web Bundle + CSP)"]
    Lean["proofscratch-engine\n(Lean 4.33.1 Kernel:\nAst → Evaluator →\naddDecl + collectAxioms)"]

    UI -->|"Desktop Mode"| Local
    UI -->|"Web / LAN / Cloud Mode"| HTTP
    Local -->|"Bounded NDJSON (64 KiB)"| Lean
    HTTP -->|"POST /api/eval"| Server
    Server -->|"Pooled NDJSON"| Lean
```

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for full protocol contracts, HTTP API & `/api/metrics` observability, security threat model, and Architecture Decision Records (ADRs).

---

## Included Games (5 Games · 25 Worlds · 158 Kernel-Verified Levels)

| Game | Worlds | Levels | Mathematical Scope |
| :--- | :---: | :---: | :--- |
| **Natural Number Game 4** | 9 | 78 | First-principles Peano arithmetic (`MyNat`): Tutorial, Addition, Multiplication, Power, Implication, Algorithm, Adv. Addition, `≤` World, Adv. Multiplication |
| **Set Theory Game** | 5 | 24 | First-principles predicate sets: Subset, Complement, Intersection, Union, De Morgan's Laws & Distributivity |
| **A Lean Intro to Logic** | 4 | 20 | Lean core `Prop` connectives: Implication (`→`), Conjunction (`∧`), Disjunction (`∨`), Negation (`¬`) & Classical Logic |
| **Linear Algebra Game** | 4 | 22 | Zero-Mathlib pedagogical algebraic interfaces (with concrete `Int` consistency witness): Vector Spaces (`0 • v = 0`), Subspaces, Linear Maps & Kernels, Inner Products & Pythagoras |
| **Real Analysis Game** | 3 | 14 | Zero-Mathlib pedagogical metric/order interface (with kernel consistency witness): `|x|` Identities, `ε-N` Convergence, Limit Sum Law, Squeeze Theorem & Uniqueness of Limits |

---

## Verified Benchmarks

Measured locally on **12th Gen Intel Core i5-12450HX · Windows 11 · Lean 4.33.1 · Flutter 3.50.1 · Node 26**:

| Verification Gate | Result |
| :--- | :--- |
| **Lean Engine Cold Build (`lake build`)** | `34/34` jobs · `0` warnings · `0` errors · `~22 s` (zero Mathlib) |
| **All 158 Levels Live Kernel E2E (`node server/test-e2e.mjs`)** | **158/158 passed** · `7.8 ms` avg / level · `77 ms` max · `1,237 ms` total |
| **Standalone Peek Lean Compilation (All 158 Theorems)** | **158/158 compiled cleanly** in `2,606 ms` (`lean` exit `0`) |
| **Node Server, Pool & Metrics Suite (`node --test server/test-server.mjs`)** | **6/6 passed** in `1.43 s` |
| **Flutter Strict Analysis & Test Suite (`dart analyze --fatal-infos` + `flutter test`)** | **0 issues** · **45/45 passed** across 7 test suites in `~6 s` |
| **Offline Web Bundle (`--no-web-resources-cdn`)** | Built cleanly · **0** CSP/console errors · **0** external CDN calls · **0** missing math glyphs |
| **Repository Hygiene & Leak Scanner (`node scripts/check_hygiene.mjs`)** | **0 violations** across all tracked source files |

---

## Quick Start

### Prerequisites
- **Lean 4.33.1:** Install [`elan`](https://github.com/leanprover/elan/releases) (`v4.5.0+`), then run:
  ```bash
  elan toolchain install leanprover/lean4:v4.33.1
  ```
- **Flutter `3.50.1`** (Dart `3.14.0`) — [Flutter install guide](https://docs.flutter.dev/get-started/install)
- **Node.js `>= 20`** *(only needed for Web / LAN Server mode; Desktop mode runs Lean directly with zero Node.js)*

### Launch Modes

| Scenario | Windows (PowerShell) | macOS / Linux |
| :--- | :--- | :--- |
| **Native Desktop App (offline, zero Node.js)** | `powershell -ExecutionPolicy Bypass -File .\start.ps1 -Desktop` | `./start.sh --desktop` |
| **Local Web App (`http://127.0.0.1:4317`)** | `powershell -ExecutionPolicy Bypass -File .\start.ps1` | `./start.sh` |
| **Offline Classroom / Study-Group LAN Host** | `powershell -ExecutionPolicy Bypass -File .\start.ps1 -Lan` | `./start.sh --lan` |
| **Force Rebuild after `git pull`** | Add `-Rebuild` | Add `--rebuild` |

> **Offline LAN Hosting:** Running with `-Lan` / `--lan` binds `0.0.0.0:4317` (override with `-Port` / `--port=<N>`) and prints your LAN URL. Students on phones, tablets, or laptops open `http://<host-lan-ip>:4317` with **zero installs** and **zero internet access**. Public non-LAN servers must use `https://`.

### Docker & Fly.io Deployment

```bash
# Build & run multi-stage production container (non-root Node 22 + Lean 4.33.1 + offline Web UI)
docker build -t proofscratch .
docker run -p 8080:8080 proofscratch

# Fly.io (uncomment and customize `app = "..."` in fly.toml first)
fly launch --copy-config
fly deploy
```

---

## Full Local Verification Suite

```bash
# 1. Build the Lean 4.33.1 proof engine (0 warnings, 0 errors)
cd lean && lake build

# 2. Run Node server unit tests + 158-level Lean E2E + 158/158 Peek Lean compile
cd ..
node --test server/test-server.mjs
node server/test-e2e.mjs

# 3. Verify Flutter formatting, strict analysis (--fatal-infos), tests & offline Web build
cd app
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
dart analyze --fatal-infos
flutter test
flutter build web --release --no-web-resources-cdn --suppress-analytics

# 4. Run repository hygiene & leak scanner
cd ..
node scripts/check_hygiene.mjs
```

*(On Windows PowerShell 5.1, use `;` instead of `&&` and invoke `node --test server/test-server.mjs` directly rather than `npm.ps1` if script execution policy is restricted.)*

---

## Contributing, Security & License

- Enable **Sandbox (Unlock All)** on the Game Hub to jump directly to any world or Boss level.
- Click the in-app **Bug** button to copy a path-redacted Markdown diagnostic report matching [`.github/ISSUE_TEMPLATE/bug_report.md`](.github/ISSUE_TEMPLATE/bug_report.md).
- Read [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md), [`CONTRIBUTING.md`](CONTRIBUTING.md), [`SECURITY.md`](SECURITY.md), and [`CHANGELOG.md`](CHANGELOG.md).
- Licensed under **Apache-2.0** (`Copyright 2026 ProofScratch Contributors`). See [`LICENSE`](LICENSE), [`NOTICE`](NOTICE), and [`CREDITS.md`](CREDITS.md) for complete upstream & font attribution.
