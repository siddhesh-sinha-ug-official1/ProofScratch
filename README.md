# ProofScratch

**Visual block-based theorem proving verified live by the [Lean 4](https://lean-lang.org/) (`4.33.1`) kernel.**

[![ProofScratch CI](https://github.com/siddhesh-sinha-ug-official1/ProofScratch/actions/workflows/ci.yml/badge.svg)](https://github.com/siddhesh-sinha-ug-official1/ProofScratch/actions/workflows/ci.yml)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-blue.svg)](LICENSE)
[![Lean 4.33.1](https://img.shields.io/badge/Lean-4.33.1-4350D1.svg)](lean/lean-toolchain)
[![Flutter 3.50.1](https://img.shields.io/badge/Flutter-3.50.1-1D5FD6.svg)](.github/workflows/ci.yml)

ProofScratch is a Flutter application (desktop, web, and mobile) that translates interlocking Scratch-style proof block trees into **[Lean 4.33.1](https://lean-lang.org/)** tactic proofs and verifies them live in the Lean kernel. It ships **5 math games (25 worlds, 158 levels)** with no `sorry` placeholders, no [Mathlib](https://leanprover-community.github.io/mathlib4_docs/) dependency, and no third-party npm runtime dependencies.

> **Hosted Demo Note:** No public hosted demo is currently available. Run locally via the standalone desktop release archives (no `elan` required), `start.ps1` / `start.sh`, or the included `Dockerfile` and Fly.io `fly.toml` manifest.

### Quick Glossary (New to Lean 4?)

- **Lean 4, Tactics, Elaborator & Kernel:** Lean 4 is an interactive theorem prover. Each level poses a mathematical **goal**; **tactics** (proof blocks) transform the goal inside the **elaborator** until a complete proof term is constructed, which Lean's small trusted **kernel** independently type-checks. A **`sorry`** is Lean's cheat stub that closes any goal without proving it; **metavariables** are unresolved term placeholders.
- **Mathlib, `Init`, `.olean`, `elan` & `lake`:** **Mathlib** is Lean's multi-gigabyte community math library (omitted here). **`Init`** is Lean's minimal core library (excluding `Std` and the `Lean` compiler API). **`.olean`** files are precompiled binary Lean modules. **`elan`** is Lean's version manager (like `rustup`) and **`lake`** is Lean's bundled build tool (like `cargo`).
- **`maxHeartbeats`:** Lean's deterministic computation-step budget inside the elaborator (analogous to gas/instruction limits, not a network heartbeat).
- **C-Block, LCS Goal Diff & Peek Lean:** A **C-Block** is a C-shaped wrapper block that nests child proof branches (e.g., induction `zero` and `succ` cases). **LCS (Longest Common Subsequence) Goal Diff** highlights exactly which tokens changed or simplified (`⌫`) after each step. **Peek Lean** is the in-app modal showing the generated Lean 4 source code (`import ProofScratch`).

---

## Screenshots

### Interactive C-Block Induction Studio (Live Lean 4 Kernel + LCS Goal Diff)

![ProofScratch C-Block Induction Studio](docs/screenshots/cblock-studio.png)

*C-block branching induction (`zero` / `succ` cases), live Lean 4 goal state, and inline LCS goal diff with padded `⌫` simplification badges.*

### Game Hub & Peek Lean Export

| Game Hub (5 Games · 25 Worlds · 158 Levels) | Peek Lean (Exported Lean 4 Source) |
| :---: | :---: |
| ![ProofScratch Game Hub](docs/screenshots/game-hub.png) | ![ProofScratch Peek Lean Modal](docs/screenshots/peek-lean.png) |

---

## Core Engineering Design

| Dimension | Implementation |
| :--- | :--- |
| **Kernel Verification** | Completed proofs are checked in Lean 4.33.1 via `Lean.addDecl` on a per-request environment copy, verified free of `sorry`, metavariables, and references to locked theorems, and audited via `Lean.collectAxioms` (restricted to Lean's three standard axioms `{propext, Classical.choice, Quot.sound}`). |
| **Closed-AST Input** | Clients submit bounded JSON ASTs (`StepNode` tactic trees and `SafeTerm` expressions)—never raw Lean source. Structural bounds are pre-validated in Node (`validation.mjs`) and parsed with budgets in Lean (`Engine/Ast.lean`); the 18 allowlisted tactics and per-level theorem/operator allowlists are enforced in `Engine/Evaluator.lean`, bounded by `maxRecDepth = 512`, `maxHeartbeats = 5,000,000`, `64 KiB` request framing, and a `1 MiB` response-size cap. |
| **`Init`-Only Runtime Environment** | `ProofScratch.lean` and `GameSchema.lean` omit `Lean.*` and `Std.*`, so `proofscratch-engine` loads only `Init` and local math `.olean` modules. On Windows x64, this reduces the standalone runtime sysroot from `2.76 GB` (full toolchain) to `553.6 MB` uncompressed (`167.2 MB` zipped). |
| **Offline-First Web & Desktop** | Desktop builds communicate directly with `proofscratch-engine` over Newline-Delimited JSON (NDJSON) stdin/stdout pipes (zero Node.js, auto-discovering bundled `lean/sysroot/`). Web builds compile with `--no-web-resources-cdn`, bundled local CanvasKit (Flutter's Skia WebAssembly renderer), locally bundled DejaVu Unicode math fonts (`⊢`, `ℕ`, `ℝ`, `→`, `←`, `∀`, `∃`, `∪`, `∩`, `⌫`), and a `Content-Security-Policy` (`connect-src 'self'`). |
| **Zero-Dependency Node 22 Bridge** | Modular Node 22 HTTP server with IPv6 `/64` rate-limit bucketing, abort-safe concurrency leases (holding slots until Lean finishes while cancelling queued requests via `AbortSignal`), cold-cache gzip deduplication, pre-compressed `/api/packs` with `ETag`, and loopback/Bearer-authenticated `/api/metrics`. |

---

## Architecture

```mermaid
flowchart LR
    UI["Flutter 3.50.1 Client<br/>(Desktop · Web · Mobile)"]
    Local["LocalLeanBackend<br/>(Direct NDJSON IPC;<br/>zero Node.js on Desktop)"]
    HTTP["RemoteHttpBackend<br/>(Latest-Wins / Cancel-Prior<br/>HTTPS or LAN HTTP)"]
    Server["Node 22 Zero-Dependency Server<br/>(WorkerPool · IPv6 /64 Limits ·<br/>Auth Metrics · Offline Static + CSP)"]
    Lean["proofscratch-engine<br/>(Lean 4.33.1 Init-Only Env:<br/>Ast → Evaluator → addDecl + collectAxioms)"]

    UI -->|"Desktop Mode"| Local
    UI -->|"Web / Mobile / LAN / Cloud Mode"| HTTP
    Local -->|"Bounded NDJSON (64 KiB)"| Lean
    HTTP -->|"POST /api/eval"| Server
    Server -->|"Pooled NDJSON"| Lean
```

Mobile builds (Android/iOS) use `RemoteHttpBackend` against a LAN or HTTPS server, since the native Lean engine is not bundled into mobile APKs/IPAs. See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the end-to-end `POST /api/eval` sequence diagram, HTTP API contract, trust boundaries, and Architecture Decision Records (ADRs).

---

## Included Games (5 Games · 25 Worlds · 158 Levels)

| Game | Worlds | Levels | Formal Foundation & Scope |
| :--- | :---: | :---: | :--- |
| **Natural Number Game 4** | 9 | 78 | Custom Peano arithmetic (`MyNat` with `irreducible` definitions blocking `rfl` auto-unfolding shortcuts): Tutorial, Addition, Multiplication, Implication, Algorithm, Adv. Addition, Power, `≤` World, Adv. Multiplication |
| **Set Theory Game** | 5 | 24 | Custom predicate sets (`α → Prop`, modeling sets as membership predicates): Subset, Complement, Intersection, Union, De Morgan's Laws & Distributivity |
| **A Lean Intro to Logic** | 4 | 20 | Lean core `Prop` connectives: Implication (`→`), Conjunction (`∧`), Disjunction (`∨`), Negation (`¬`) & Classical Logic |
| **Linear Algebra Game** | 4 | 22 | Zero-Mathlib pedagogical algebraic typeclass interfaces with a non-trivial `Int` consistency witness (`1 ≠ 0`, zero `sorry`, proving the axioms are satisfiable beyond `{0}`): Vector Spaces, Subspaces, Linear Maps & Kernels, Inner Products & Pythagoras |
| **Real Analysis Game** | 3 | 14 | Zero-Mathlib pedagogical ordered metric-group interface (`RealField`) with a non-trivial dyadic rational (`m / 2^k`) consistency witness (`0 < 1`, zero `sorry`): `\|x\|` Identities, `ε-N` Convergence, Limit Sum Law, Squeeze Theorem & Uniqueness of Limits |

*Tip: Toggle **Sandbox (Unlock All)** on the Game Hub to jump straight to any world or capstone Boss level without completing prerequisites.*

---

## Measured Runtime & Verification Profile

Measurements from a local Windows x64 verification run (`Lean 4.33.1`, `Flutter 3.50.1`, `Node 22+`); timings and Resident Set Size (RSS) vary by host OS and hardware:

| Metric / Gate | Observed Result |
| :--- | :--- |
| **Cold Lean Engine Build (`lake build`)** | `34/34` targets · `0` warnings · `~22 s` (zero Mathlib) |
| **2-Worker Cold Boot (`Init`-only env)** | `~700–780 ms` (`WorkerPool` `size = 2`) |
| **Steady-State Worker Memory (RSS)** | `~251 MB` per worker (Windows x64, idle/post-eval) |
| **Sequential `/api/eval` Latency (60 mixed proofs)** | `p50 = 1.2 ms` · `p95 = 2.6 ms` · `p99 = 2.7 ms` (local IPC, excluding network RTT) |
| **24-Request Concurrent Burst (2 workers)** | `27 ms` total wall time · `p50 = 8.8 ms` · `p95 = 18.8 ms` |
| **Full 158-Level Live Kernel E2E (`server/test-e2e.mjs`)** | `158/158` passed (`6.5 ms` avg / `39 ms` max / `1,025 ms` total) |
| **Project-Compilable Peek Lean Check (158 theorems)** | `158/158` compiled with `0` errors against `import ProofScratch` in `1,051 ms` |
| **Minimal Standalone Lean Sysroot (`lean/sysroot/`)** | `553.6 MB` uncompressed · `167.2 MB` zipped (Windows x64) |
| **Offline Web First-Load Payload (`--no-web-resources-cdn`)** | `~9.2 MB` uncached (`~922 KB` gzipped JS/HTML + `7.1 MB` uncompressed local CanvasKit WASM + `~1.1 MB` DejaVu fonts); fonts/icons cached `24 h`, `.wasm`/app shell validated via weak `ETag` |
| **Automated Test Gates** | `node --test server/test-server.mjs` (`8/8`) · `dart analyze --fatal-infos` (`0` issues) · `flutter test` (`47/47`) |

---

## Engineering Tradeoffs & Known Limitations

- **Pedagogical Typeclasses vs. Full Mathlib:** `LinAlg` and `RealAnalysis` define compact zero-Mathlib interfaces rather than importing Mathlib's Cauchy/Dedekind reals or automated algebraic solvers (`linarith`, `ring`, `omega`). Both carry non-trivial zero-`sorry` consistency witnesses (`Int` and dyadic rationals), keeping local cold builds to `~22 s` and typical evaluations in single-digit milliseconds (`p50 = 1.2 ms` sequential; `6.5 ms` avg across all 158 levels) at the cost of narrower expressiveness.
- **Project-Compilable (Not Zero-Import) Peek Lean Export:** Exported theorems in **Peek Lean** compile with `0` errors against `import ProofScratch` (verified across all 158 levels in CI) rather than as standalone zero-import Lean files, because custom curriculum types (`MyNat`, `VecSpace`, `RealField`) live in the `ProofScratch` library.
- **Single-Worker Budget Topology (`POOL_SIZE=1`):** The default `1 GB` RAM Fly.io `fly.toml` profile runs `POOL_SIZE=1` to keep steady-state memory bounded to one Lean worker, which makes it suitable for demos and classroom study groups—not hostile multi-tenant hosting (a `4 s` worker wall-clock timeout recycles that sole worker for `~700 ms`, and sustained slow traffic can saturate one worker). Use `POOL_SIZE >= 2` on larger hosts for concurrent public traffic.
- **Offline Web First-Load Transfer:** Bundling CanvasKit (`7.1 MB` uncompressed WASM) and DejaVu Unicode fonts avoids third-party CDN requests and supports air-gapped LAN deployments, at the cost of serving a `~9.2 MB` uncached first load from the application origin.
- **Application-Layer Isolation (No Per-Request OS Sandbox):** Proof evaluation safety relies on closed AST inputs, the `Init`-only runtime environment, Lean recursion/heartbeat bounds, and Node framing/rate limits rather than per-request OS containers. Deployments should run under a non-root OS user with cgroup memory/CPU limits (see [`Dockerfile`](Dockerfile) and [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md#6-known-limitations--future-work)).

---

## Quick Start

### Option 1: Standalone Desktop Release (Zero `elan` / Zero Node.js)

Download `proofscratch-windows-x64.zip` or `proofscratch-linux-x64.tar.gz` plus `SHA256SUMS.txt` from **GitHub Releases**, verify the checksum (`sha256sum --ignore-missing -c SHA256SUMS.txt` on Linux, or `Get-FileHash .\proofscratch-windows-x64.zip -Algorithm SHA256` in Windows PowerShell), extract, and run `proofscratch-windows-x64\proofscratch_app.exe` (Windows) or `./proofscratch-linux-x64/proofscratch_app` (Linux). Each archive bundles the compiled `proofscratch-engine` and minimal `Init`-only `lean/sysroot/`.

### Option 2: Build & Run from Source

**Prerequisites:**

- **Lean `4.33.1`** via [`elan`](https://github.com/leanprover/elan/releases) (`v4.5.0+`, which also installs `lake`):
  ```bash
  elan toolchain install leanprover/lean4:v4.33.1
  ```
- **Flutter `3.50.1`** (Dart `3.14.0`) — [Flutter install guide](https://docs.flutter.dev/get-started/install)
- **Node.js `22 LTS`** *(required only for Web / LAN server mode and E2E tests; Desktop mode communicates directly with `proofscratch-engine`)*

`start.ps1` and `start.sh` automatically check prerequisites, compile `proofscratch-engine` via `lake build` if missing, build the Flutter Desktop or offline Web bundle as needed, and launch the app (or Node server):

| Mode | Windows (PowerShell) | macOS / Linux |
| :--- | :--- | :--- |
| **Native Desktop App (offline, zero Node.js)** | `powershell -ExecutionPolicy Bypass -File .\start.ps1 -Desktop` | `./start.sh --desktop` |
| **Local Web App (`http://127.0.0.1:4317`)** | `powershell -ExecutionPolicy Bypass -File .\start.ps1` | `./start.sh` |
| **Offline Classroom / LAN Host (`0.0.0.0:4317`)** | `powershell -ExecutionPolicy Bypass -File .\start.ps1 -Lan` | `./start.sh --lan` |
| **Force Rebuild after `git pull`** | Add `-Rebuild` | Add `--rebuild` |

> Public non-LAN servers must serve over `https://` (`RemoteHttpBackend` permits cleartext `http://` only for loopback, private LAN RFC-1918 IPv4 hosts, and `.local` mDNS hostnames). Mobile clients (`flutter run` on Android/iOS) connect to any LAN or HTTPS host via the in-app Server Settings panel.

### Option 3: Docker & Fly.io

```bash
# Multi-stage production container (non-root Node 22 + Init-only Lean 4.33.1 sysroot + offline Web UI)
docker build -t proofscratch .
docker run -p 8080:8080 proofscratch

# Fly.io (uncomment and set a unique `app = "..."` in fly.toml first)
fly launch --copy-config
fly deploy
```

*(Note: When running Docker behind a reverse proxy or on a public host, see [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md#32-zero-dependency-node-22-bridge-server) regarding `TRUST_PROXY` and Docker NAT client-IP handling.)*

---

## Full Local Verification Suite

```bash
# 1. Build the Lean 4.33.1 proof engine (0 warnings, 0 errors)
cd lean && lake build

# 2. Run Node server unit tests + 158-level Lean E2E + 158/158 Peek Lean compile
cd ..
node --test server/test-server.mjs
node server/test-e2e.mjs

# 3. Verify Flutter formatting, analysis (--fatal-infos), unit/widget tests & offline Web build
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

*(On Windows PowerShell 5.1, separate commands with `;` instead of `&&`.)*

---

## Contributing, Security & License

- Use the in-app **Bug** button to copy a path-redacted Markdown diagnostic report matching [`.github/ISSUE_TEMPLATE/bug_report.md`](.github/ISSUE_TEMPLATE/bug_report.md).
- Read [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md), [`CONTRIBUTING.md`](CONTRIBUTING.md), [`SECURITY.md`](SECURITY.md), and [`CHANGELOG.md`](CHANGELOG.md).
- Licensed under **Apache-2.0** (`Copyright 2026 ProofScratch Contributors`). See [`LICENSE`](LICENSE), [`NOTICE`](NOTICE), and [`CREDITS.md`](CREDITS.md).
