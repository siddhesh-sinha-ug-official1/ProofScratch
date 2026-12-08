# ProofScratch Architecture

ProofScratch is a local-first, cross-platform visual theorem-proving game that compiles interlocking Scratch 3.0 block trees directly against the **Lean 4.33.1** elaborator and kernel (`Lean.Meta`, `Lean.Elab`, `Lean.addDecl`, `Lean.collectAxioms`) with zero `sorry`, zero Mathlib downloads, and zero npm runtime dependencies.

---

## 1. System Overview

```mermaid
flowchart LR
  subgraph Client["Flutter 3.50.1 Client (Desktop · Web · Mobile)"]
    Views["UI Views\n(Hub · World Map · Level Studio · Drag-and-Drop)"]
    VM["ProofAppViewModel\n(ChangeNotifier Facade)"]
    Domain["Pure-Dart Domain\n(SafeTerm · TreeOps · History · Campaign)"]
    Repo["ProofRepository\n(FIFO Serialized Persistence)"]
    Store["StorageService\n(Web localStorage · Atomic IO · Android Channel)"]
    Local["LocalLeanBackend\n(Direct NDJSON IPC on Desktop)"]
    Remote["RemoteHttpBackend\n(Single-Flight HTTPS/LAN HTTP)"]
  end

  subgraph Bridge["Node 22 Zero-Dependency Server"]
    HTTP["HTTP Router & Metrics\n(index.mjs · metrics.mjs)"]
    Guard["Validation & Rate Limiter\n(validation.mjs · rateLimit.mjs)"]
    Static["Offline Static Bundle Server\n(staticAssets.mjs · CSP · Gzip Cache)"]
    Pool["Pull-Queue WorkerPool\n(workerPool.mjs · leanWorker.mjs)"]
  end

  subgraph TCB["Lean 4.33.1 Trusted Computing Base"]
    Main["Main.lean\n(Pack Validation · Bounded NDJSON Loop)"]
    Ast["Engine/Ast.lean\n(Bounds · Budgeted SafeTerm/StepNode Parsers)"]
    Eval["Engine/Evaluator.lean\n(Declarative Operators · Rollback Eval · Peek Lean · Kernel Gate)"]
    Packs["GameSchema + 5 Game Packs\n(25 Worlds · 158 Levels)"]
  end

  Views --> VM --> Domain
  VM --> Repo
  Repo --> Store
  Repo --> Local --> Main
  Repo --> Remote --> HTTP --> Guard --> Pool --> Main
  HTTP --> Static
  Main --> Ast --> Packs
  Main --> Eval --> Packs
```

---

## 2. Core Components

### 2.1 Lean 4.33.1 Kernel Engine (`lean/ProofScratch/`)

- **`Main.lean`:** Registers all 5 packs, runs startup integrity validation (`validateAllPacks` catching duplicate IDs, unregistered rules, and broken world prerequisites), loads precompiled `.olean` modules via `LEAN_PATH`, and serves a bounded NDJSON protocol (`ping`, `packs`, `eval`) with a `64 KiB` line cap and `128 KiB` drain-or-exit framing guard (exit code `2` on framing overflow).
- **`Engine/Ast.lean`:** Defines strict deterministic DoS limits (`maxTotalNodes = 64`, `maxTreeDepth = 6`, `maxTermDepth = 5`, `maxTermNodes = 24`, `maxNumericLit = 50`, `maxIdentLen = 64`), reserved-keyword/binder sanitization (`isSafeUserBinder`), cumulative-budget JSON parsers, and declarative `formatSafeTerm` rendering driven by `GamePack.operatorSpecs`.
- **`Engine/Evaluator.lean`:** Evaluates block trees on a fresh opaque goal metavariable inside non-recovering elaboration (`Elab.Tactic.withoutRecover`) via `runTacticChecked` with full `Term.saveState` rollback on error and expression-size guards. A proof is accepted only after passing:
  1. Zero unresolved goals and zero `sorry` / metavariables (`!proof.hasSorry && !proof.hasExprMVar`).
  2. Zero forbidden/locked theorem constants (`proof.getUsedConstants`).
  3. Kernel type-checking via `Lean.addDecl` on an isolated per-request environment copy.
  4. Axiom audit via `Lean.collectAxioms` restricted strictly to `{propext, Classical.choice, Quot.sound}`.
- **Zero-Mathlib Theories & Curricula (`Packs/*.lean`):**
  - **First-principles foundations:** `MyNat.lean` + `NNGTheorems.lean` (Peano arithmetic, irreducible definitions preventing `rfl` cheats), `SetTheory.lean`, and Lean core `Prop` (`Packs/Logic.lean`).
  - **Pedagogical typeclass interfaces:** `LinAlg.lean` and `RealAnalysis.lean` intentionally package algebraic/metric identities as lightweight zero-Mathlib typeclass interfaces so students practice formal vector-space and `ε-N` limit proofs with a ~22 s cold build instead of a multi-gigabyte Mathlib install. Both modules include kernel-verified satisfiability/consistency witnesses (`linAlg_nontrivial_consistent` on `Int`, `realField_consistent` on `Unit`) with zero `sorry`.

### 2.2 Zero-Dependency Node 22 Bridge (`server/`)

- **`index.mjs`:** Thin HTTP router exposing `GET/HEAD /api/health`, `GET/HEAD /api/metrics`, `GET/HEAD /api/packs`, `POST /api/eval`, and static web assets. Binds immediately on startup while warming workers asynchronously (`503` while warming, automatic background pack recovery if initial warm-up fails).
- **`validation.mjs`:** Enforces request size (`64 KiB`) and full AST depth/node/identifier parity with Lean before touching worker processes.
- **`rateLimit.mjs`:** Peer-scoped IP resolution (`TRUST_PROXY=fly` trusted strictly from loopback, Fly 6PN `fdaa::/16`, or Fly Machine internal `172.16.0.0/12` peers with `net.isIP()` validation), LRU per-IP token bucket (`60` burst / `3/s` public; `120` burst / `6/s` LAN; loopback exempt), and per-IP in-flight concurrency guards cleaned up on aborted requests.
- **`staticAssets.mjs`:** Serves the offline Flutter Web bundle (`app/build/web`) with an `8 MiB` LRU text-only gzip cache (streaming `.wasm` directly), weak `ETag` + `304`, zero-body `HEAD`, strict `Content-Security-Policy` (`connect-src 'self'`), and 404 blocking for `.map`/`.symbols`/dotfile paths.
- **`metrics.mjs`:** Lightweight rolling telemetry (requests, evals, solved count, timeouts, errors, rate limits, `p50`/`p95`/`p99` eval latency, worker restarts) plus optional structured JSON request logging (`LOG_JSON=1`).
- **`workerPool.mjs` & `leanWorker.mjs`:** Pull-queue pool with synchronous `reserved` load accounting eliminating async microtask races, allowlisted child environment, `2 MiB` raw-byte stdout line cap, `4 s` request timeout with `LEAN_TIMEOUT` (`504`), and exponential backoff crash recovery.

### 2.3 Cross-Platform Flutter 3.50.1 Client (`app/`)

- **Layered Clean Structure:** Pure-Dart domain models (`SafeTerm`, `TreeOps`, `StepNode`, `GameModels`, `ProofHistory`, `CampaignProgress`, `BugReportFormatter`), data repositories/backends (`ProofRepository`, `LocalLeanBackend`, `RemoteHttpBackend`, `StorageService`), and modular UI views (`GameHubView`, `WorldMapView`, `LevelStudioView`, `BlockPaletteWidget`, `ProofStackWidget`, `LinearBlockWidget`, `CBlockWidget`, `StatePanelWidget`).
- **Interaction & Accessibility:** Supports both **Scratch drag-and-drop** (`Draggable`/`DragTarget` from Block Tray and in-stack drag-to-reorder) and **1-tap snapping** + `↑`/`↓` keyboard controls, 0 ms Step-Cursor Time-Travel, LCS Goal Diff with pure-simplification `⌫` markers, 50-step Undo/Redo (`Ctrl/Cmd+Z`, `Ctrl/Cmd+Y`), WCAG AA `>= 4.5:1` palette contrast, and bundled offline DejaVu Unicode fonts + Material vector icons for crisp rendering under strict CSP.
- **Crash-Safe Local Storage:** Serialized FIFO write queue (`ProofRepository`) with atomic `temp + flush + rename` disk writes, `.bak` corruption recovery banner, and a zero-plugin 20-line Android `MethodChannel` (`dev.proofscratch/storage`) targeting app-private `filesDir`.

---

## 3. Protocol & API Reference

| Endpoint / Command | Success | Error Semantics |
| :--- | :--- | :--- |
| `GET/HEAD /api/health` | `200` `{ok: true, warming: false, uptimeMs, serveStatic, pool}` | `503` while warming or when no worker is ready; `405` on other methods |
| `GET/HEAD /api/metrics` | `200` `{ok: true, uptimeMs, requestsTotal, eval: {total, solved, timeouts, errors, latencyMs: {p50, p95, p99}}, rateLimited, pool, staticCache}` | `405` on other methods |
| `GET/HEAD /api/packs` | `200` `{ok: true, leanVersion, packs}` (cached) | `503` if pool unavailable |
| `POST /api/eval` | `200` canonical Lean eval envelope (`solved`, `leanSolved`, `kernelVerified`, `sorryCount`, `branches`, `stepSnapshots`, `errors`, `leanTheoremHeader`, `leanProofLines`) | `400` schema/AST error · `405` method · `413` >64 KiB (`Connection: close`) · `415` non-JSON · `429` rate/concurrency (`Retry-After: 1`) · `500` internal · `503` pool busy · `504` timeout |
| `GET/HEAD /*` | Static file from `app/build/web` (existing files including extensionless `assets/NOTICES` served before SPA fallback) | `404` missing asset with extension or blocked `.map`/`.symbols`/dotfile |

---

## 4. Key Architecture Decision Records (ADRs)

1. **Zero-Mathlib Self-Contained Theories over Full Mathlib:**
   Importing Mathlib adds multi-gigabyte `.olean` downloads and minutes of build/startup latency. Self-contained core Lean modules keep cold `lake build` to ~22 s and median kernel evals under 10 ms on a 1 GB container, while still verifying every proof with Lean 4's real kernel.
2. **Closed Block AST over Free-Text Lean Evaluation:**
   Restricting client input to 18 allowlisted tactics and per-level allowlisted theorems/operators (`SafeTerm`/`StepNode`) prevents arbitrary metaprogramming, filesystem/elaborator abuse, and `sorry` bypasses without needing OS-level container-per-request sandboxing.
3. **Native Persistent Lean Worker over Browser WASM:**
   Lean 4's `libleanshared` elaborator + `.olean` runtime has no lightweight browser-WASM build within mobile tab memory budgets. A persistent native worker delivers ~8 ms evals locally on desktop (zero Node.js) and over HTTP for Web/LAN/cloud clients.
4. **Offline Bundled DejaVu Fonts + Vector Icons over Google Fonts CDN:**
   Building Flutter Web with `--no-web-resources-cdn` and strict CSP (`connect-src 'self'`) prevents third-party IP leakage and enables air-gapped classroom LAN hosting. Bundling `DejaVuSans` and `DejaVuSansMono` locally (100% verified Unicode math glyph coverage) and using Material vector icons instead of OS emojis guarantees zero missing-glyph tofu boxes and zero CSP errors across every platform.
5. **Android-Only Native Storage `MethodChannel` over `path_provider`:**
   Keeps the Flutter app at zero native platform plugins (avoiding Windows Developer Mode symlink requirements) while giving Android durable app-private `filesDir` persistence instead of evictable temp storage.
6. **Single Lean Worker (`POOL_SIZE=1`) + Heartbeat Bounds for 1 GB Containers:**
   Tuning Lean's `maxHeartbeats` (`5,000,000`) and `maxRecDepth` (`512`) below Node's `4 s` request timeout returns deterministic Lean errors on pathological proofs instead of triggering `SIGKILL` worker restarts, letting a single worker fit comfortably in 1 GB RAM + 512 MB swap.
