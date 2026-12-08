# ProofScratch Architecture

ProofScratch is an offline-first Flutter client backed by a native **Lean 4.33.1** proof engine. It translates interlocking Scratch-style block-tree ASTs into Lean tactic invocations, elaborates them via `Lean.Meta` and `Lean.Elab`, and verifies completed proofs with `Lean.addDecl` and `Lean.collectAxioms`—without Mathlib, `sorry`, or third-party npm runtime dependencies.

---

## 1. System Overview

```mermaid
flowchart LR
  subgraph Client["Flutter 3.50.1 Client (Desktop · Web · Mobile)"]
    Views["UI Views<br/>(Hub · World Map · Level Studio · Drag-and-Drop)"]
    VM["ProofAppViewModel<br/>(Scoped ValueListenable Slices)"]
    Domain["Pure-Dart Domain<br/>(SafeTerm · TreeOps · BranchAritySync · History · Campaign)"]
    Repo["ProofRepository<br/>(FIFO Serialized Persistence)"]
    Store["StorageService<br/>(Web localStorage · Atomic IO · Android Channel)"]
    Local["LocalLeanBackend<br/>(Direct NDJSON IPC + Bundled Sysroot)"]
    Remote["RemoteHttpBackend<br/>(Latest-Wins / Cancel-Prior HTTPS or LAN HTTP)"]
  end

  subgraph Bridge["Node 22 Zero-Dependency Server"]
    HTTP["HTTP Router & Metrics<br/>(index.mjs · metrics.mjs)"]
    Guard["Validation & Rate Limiter<br/>(validation.mjs · rateLimit.mjs)"]
    Static["Offline Static Asset Server<br/>(staticAssets.mjs · CSP · Coalesced Gzip)"]
    Pool["Pull-Queue WorkerPool<br/>(workerPool.mjs · leanWorker.mjs)"]
  end

  subgraph Engine["Lean 4.33.1 Proof Engine Process"]
    Main["Main.lean<br/>(Pack Validation · Bounded NDJSON Loop)"]
    Ast["Engine/Ast.lean<br/>(Bounds · Budgeted SafeTerm/StepNode Parsers)"]
    Eval["Engine/Evaluator.lean<br/>(Declarative Operators · Rollback Eval · Peek Lean · Kernel Gate)"]
    Packs["ProofScratch Root Lib (Init-Only Env)<br/>(6 Math/Tactic Modules · GameSchema · 5 Packs / 158 Levels)"]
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

**Trust-Boundary Distinction (TCB vs. Application Isolation):**

- **Mathematical Soundness Trusted Computing Base (TCB):** Consists of the **Lean 4.33.1 kernel** (`Lean.addDecl` + `Lean.collectAxioms` restricted to `{propext, Classical.choice, Quot.sound}`), the theorem statements in `Packs/*.lean`, and the consistency-checked axioms in the 6 math/tactic modules. A bug in `Evaluator.lean` or the Flutter client cannot forge a kernel-verified proof.
- **Application-Isolation & DoS Boundary:** Consists of `server/rateLimit.mjs`, `server/validation.mjs`, `Main.lean` framing caps, `Engine/Ast.lean` parser budgets, and `Engine/Evaluator.lean` tactic/rule allowlists and resource caps.

---

## 2. End-to-End `POST /api/eval` Request Lifecycle

```mermaid
sequenceDiagram
  autonumber
  participant UI as Flutter LevelStudioView
  participant Net as RemoteHttpBackend
  participant API as Node index.mjs
  participant RL as rateLimit.mjs
  participant Pool as WorkerPool / LeanWorker
  participant Lean as proofscratch-engine (Lean 4.33.1)

  UI->>Net: Debounced eval request (cancels prior in-flight HTTP call)
  Net->>API: POST /api/eval (application/json, ≤ 64 KiB)
  API->>API: Check method (405) & Content-Type (415)
  API->>RL: Resolve peer-scoped IP → bucketKeyForIp (IPv6 /64)
  RL-->>API: Token bucket + per-bucket concurrency lease acquired
  API->>API: Read bounded body (413) & structural AST check (validation.mjs)
  API->>Pool: pool.send(payload, { signal: abortCtrl.signal })
  alt Client aborts while queued in pendingQueue
    Pool-->>API: Reject immediately with ABORT_ERR (never hits Lean)
  else Dispatched to idle LeanWorker
    Pool->>Lean: Single-line NDJSON on stdin (≤ 64 KiB)
    Lean->>Lean: evalBranch (Term.saveState rollback + goal-size guard)
    Lean->>Lean: Kernel gate: addDecl + collectAxioms + forbidden-const check
    Lean-->>Pool: Single-line JSON EvalResult on stdout (≤ 1 MiB capped / 2 MiB hard guard)
    Pool-->>API: Resolve EvalResult (timeout/overflow triggers immediate worker respawn)
  end
  API->>RL: releaseInFlight() in finally (held until worker settles)
  API-->>Net: HTTP 200 JSON EvalResult (or 4xx/5xx error envelope)
  Net-->>UI: Update branch snapshots, LCS goal diff, and solved banner
```

---

## 3. Core Components

### 3.1 Lean 4.33.1 Kernel Engine (`lean/ProofScratch/`)

- **`Init`-Only Runtime Proof Environment (`ProofScratch.lean`, `GameSchema.lean`):**
  `GameSchema.lean` uses `Lean.Name` from `Init.Prelude` without `import Lean`, and `ProofScratch.lean` exports only the 6 math/tactic modules (`Tactics`, `MyNat`, `NNGTheorems`, `SetTheory`, `LinAlg`, `RealAnalysis`), `GameSchema`, and the 5 packs—omitting `ProofScratch.Engine.*`. At worker startup, ``Lean.importModules #[{ module := `ProofScratch }]`` therefore loads only `Init` (Lean's minimal core library) and local `.olean` (precompiled binary module) files, never `Lean.*` compiler/metaprogramming APIs or `Std.*`. This keeps 2-worker startup around `~700–780 ms`, shrinks the Windows x64 standalone sysroot from `2.76 GB` (full toolchain) to `553.6 MB` uncompressed (`167.2 MB` zipped), and keeps compiler/IO APIs out of the runtime proof environment.
- **`Main.lean`:** Registers all 5 packs, validates pack integrity at startup (`validateAllPacks` catches duplicate IDs, unregistered rules, and broken world prerequisites), imports `ProofScratch`, and runs a bounded NDJSON loop (`ping`, `packs`, `eval`). The `64 KiB` line cap uses a `128 KiB` drain-or-exit framing guard: bytes beyond `64 KiB` are discarded up to `128 KiB` to resync at the next newline, or the worker exits with code `2` if still unterminated.
- **`Engine/Ast.lean`:** Defines resource caps (`maxTotalNodes = 64`, `maxTreeDepth = 6`, `maxTermDepth = 5`, `maxTermNodes = 24`, `maxNumericLit = 50`, `maxOccIndex = 64`, `maxIdentLen = 64`, `maxFormattedStrLen = 16384`, `maxResponseBytes = 1048576`), binder sanitization (`isSafeUserBinder` rejecting Lean parser keywords and non-letter Greek punctuation), budgeted JSON parsers for `StepNode` (proof tactic block) and `SafeTerm` (math expression argument), and declarative `formatSafeTerm` rendering driven by `GamePack.operatorSpecs`. If a serialized response exceeds `1 MiB`, `evalResultToJson` drops intermediate `stepSnapshots` so stdout stays well below Node's `2 MiB` hard cap.
- **`Engine/Evaluator.lean`:** Enforces the 18 allowlisted tactics and per-level theorem/operator allowlists during elaboration (`buildLinearTactic`, `evalBranch`, `buildSafeTermStx`). It evaluates block trees on a fresh opaque goal metavariable inside `Elab.Tactic.withoutRecover` (disabling Lean's editor error-recovery that silently inserts `sorry`), rolling back `Term.saveState` (elaborator checkpoints) on tactic errors and guarding expression sizes (`maxGoalExprSize = 4000`, `maxLocalCtxExprSize = 8000`, `maxProofExprSize = 100000`). A proof passes kernel verification only after:
  1. Zero unsolved goals and zero `sorry` or unassigned metavariables (`!proof.hasSorry && !proof.hasExprMVar`).
  2. Zero locked/forbidden theorem references (`proof.getUsedConstants`, blocking not-yet-unlocked theorems and the level's own target theorem).
  3. Kernel type-checking via `Lean.addDecl` on an isolated per-request environment copy.
  4. Axiom audit via `Lean.collectAxioms` restricted to Lean's three standard axioms `{propext, Classical.choice, Quot.sound}`.
- **Zero-Mathlib Theories & Consistency Witnesses (`lean/ProofScratch/*.lean` & `Packs/*.lean`):**
  - **Custom foundations:** `MyNat.lean` + `NNGTheorems.lean` (with `irreducible` definitions blocking `rfl` auto-unfolding shortcuts), `SetTheory.lean` (`α → Prop` membership predicates), and core `Prop` (`Packs/Logic.lean`).
  - **Pedagogical typeclass interfaces with non-trivial witnesses:** `LinAlg.lean` proves `linAlg_nontrivial_consistent` on `Int` (`1 ≠ 0`), and `RealAnalysis.lean` constructs a zero-`sorry` quotient model of dyadic rationals (`m / 2^k`) proving `realField_nontrivial_consistent` (`∃ R rf one, rf.rlt rf.rzero one`, i.e., `0 < 1`). Both witnesses prove the hand-written axioms are consistent and not satisfied only by a degenerate single-element `{0}` structure.

### 3.2 Zero-Dependency Node 22 Bridge (`server/`)

- **`index.mjs`:** HTTP router exposing `GET/HEAD /api/health`, `GET/HEAD /api/metrics`, `GET/HEAD /api/packs`, `POST /api/eval`, and static web assets. It binds immediately while warming workers asynchronously (`503` while warming, with automatic background retry of `/api/packs` metadata loading if initial warm-up fails).
  - **Abort-safe concurrency & fault penalties:** Holds the per-bucket concurrency lease in `finally` until `pool.send()` settles—preventing clients from opening and aborting connections to bypass `RateLimiter` concurrency limits (`maxConcurrentPublic = min(8, max(2, poolSize * 2))`, `maxConcurrentLan = 16`)—while forwarding `abortCtrl.signal` to cancel still-queued requests (`ABORT_ERR`) before worker dispatch. Client-triggered `504` timeouts and `502` stdout overflows deduct a 15-token penalty (`rateLimiter.penalize`) to deter worker-recycling abuse.
  - **Pre-compressed `/api/packs`:** Serializes, gzips, and hashes the 158-level catalog once into memory (`cachedPacksWire`), serving with weak `ETag` (`304`), `Cache-Control: private, max-age=60`, and per-IP token-bucket rate limiting.
  - **Metrics access control:** `GET/HEAD /api/metrics` permits direct loopback TCP peers (`127.0.0.1` / `::1`) with no `Fly-Client-IP` or `X-Forwarded-For` header by default (`403` otherwise unless `METRICS_PUBLIC=1`), or verifies a constant-time `Authorization: Bearer <METRICS_TOKEN>` header (`401` + `WWW-Authenticate: Bearer`) when `METRICS_TOKEN` is set.
  - **Health & CORS hygiene:** `/api/health` omits raw worker OS PIDs (`includePid: false`). CORS sets `Access-Control-Allow-Origin: *` only when `CORS_ALLOW_ALL=1` and `Origin` is present, or reflects hardcoded loopback origins (`http://127.0.0.1[:port]`, `http://localhost[:port]`, `http://[::1][:port]`) with `Vary: Origin`, emitting `Access-Control-Allow-Methods`/`Headers` only on allowed CORS requests or `OPTIONS`.
- **`validation.mjs`:** Pre-validates the `64 KiB` body cap, `packId`/`worldId` patterns, `levelId` (`1..200`), and JSON structural/depth/node limits before payloads reach `WorkerPool`.
- **`rateLimit.mjs`:** Fails closed when `req.socket.remoteAddress` is absent. Resolves client IPs by mode: `TRUST_PROXY=fly` trusts `Fly-Client-IP` from loopback, Fly 6PN (IPv6 Private Network, `fdaa::/16`), or `172.16.0.0/12` peers; `TRUST_PROXY=1` trusts the rightmost `X-Forwarded-For` IP from loopback peers only; any other value ignores forwarding headers. Normalizes non-loopback IPv6 addresses to `/64` prefixes (`bucketKeyForIp`) and enforces bounded LRU token buckets (`maxRateEntries = 10000`; `60` burst / `3/s` public, `120` burst / `6/s` LAN, direct loopback exempt) and per-bucket concurrency caps (`min(8, max(2, poolSize * 2))` public / `16` LAN). *(Docker note: with `TRUST_PROXY` unset behind Docker NAT bridges such as `172.17.0.1`, all remote traffic shares one RFC-1918 peer IP—deploy behind an explicit reverse proxy or Fly.io with the matching `TRUST_PROXY` setting, and never set `TRUST_PROXY=fly` behind non-Fly `172.16.0.0/12` networks.)*
- **`staticAssets.mjs`:** Serves `app/build/web` using an `8 MiB` LRU text-only gzip cache (max `8 MiB` raw file, `> 1024 B` min size) with in-flight promise deduplication (`inFlightGzip`) preventing duplicate compression on cold misses. Enforces `HEAD` gzip header/length parity, weak `ETag` + `304`, `Cache-Control: public, max-age=86400` for fonts/icons (`.ttf`, `.otf`, `.woff2`, `.png`, `.ico`), `no-cache` + `ETag` for HTML/JS/CSS and unhashed `.wasm` (preventing JS vs. CanvasKit WASM ABI mismatches across upgrades), `Content-Security-Policy` (`connect-src 'self'`), and `404` blocking for `.map`/`.symbols`/dotfile paths.
- **`workerPool.mjs` & `leanWorker.mjs`:** Pull-queue pool (idle workers pull from a shared `pendingQueue`, `maxPending = 64`, `queueWaitTimeoutMs = 8000`, `POOL_SIZE` capped at `16`) using synchronous `reserved` slot accounting to prevent async double-dispatch races. Launches Lean with an allowlisted environment, enforces `2 MiB` raw-byte stdout caps and `4 s` request timeouts (`LEAN_TIMEOUT` → `504`), and recycles workers immediately (`scheduleRestart({ immediate: true })`) on client-triggered timeouts or stdout overflows without incrementing crash-loop exponential backoff.

### 3.3 Cross-Platform Flutter 3.50.1 Client (`app/`)

- **Layered Structure (`app/lib/`):**
  - `domain/`: Pure-Dart models (`StepNode`, `SafeTerm`, `game_models.dart`, `backend_config.dart`, `ProofHistory`, `CampaignProgress`) and services (`TreeOps`, `BranchAritySync` synchronizing C-block child branches with tactic subgoal counts, `BugReportFormatter`).
  - `data/`: `ProofRepository` (FIFO serialized persistence), `StorageService` (Web `localStorage`, desktop atomic disk IO, zero-plugin Android `MethodChannel('dev.proofscratch/storage')` targeting app-private `filesDir`), `LocalLeanBackend` (desktop NDJSON IPC), and `RemoteHttpBackend` (latest-wins/cancel-prior HTTP client; cleartext `http://` restricted to loopback, RFC-1918 private LAN IPv4, and `.local` mDNS).
  - `ui/`: Modular feature views (`GameHubView`, `WorldMapView`, `LevelStudioView`, split block-palette and state-panel widgets).
- **Scoped Rebuilds:** `ProofAppViewModel` exposes granular `ValueListenable` slices (`screenListenable`, `storageWarningListenable`, `chromeListenable`) so block edits inside `LevelStudioView` do not rebuild the root `Scaffold` or `AppBar`.
- **Bundled Sysroot Discovery:** `local_lean_backend_io.dart` (`_discoverBundledSysrootDir`) probes `<leanProjectDir>/sysroot/lib/lean` before `~/.elan`, configuring `LEAN_SYSROOT`, `LEAN_PATH`, and platform library paths (`PATH` on Windows, `LD_LIBRARY_PATH` on Linux, `DYLD_LIBRARY_PATH` on macOS). `ProofRepository` auto-selects local desktop mode whenever a bundled sysroot and compiled `proofscratch-engine` are present—requiring zero `elan` installation.
- **Interaction & Accessibility:** Scratch drag-and-drop (`Draggable(affinity: Axis.horizontal)` so vertical Block Tray scrolling is not hijacked) plus 1-tap snapping, full-width `SegmentedButton<bool>` for equality rewrite direction (`→ Forward` / `← Reverse`), on-block `↑`/`↓` reorder buttons, instant client-side step-cursor replay from cached per-step `stepSnapshots` (zero extra Lean round-trips), LCS Goal Diff with padded inline `⌫` simplification badges (`WidgetSpan`), 50-step Undo/Redo (`Ctrl+Z`/`Cmd+Z`, `Ctrl+Y`/`Ctrl+Shift+Z`/`Cmd+Shift+Z`), WCAG AA (Web Content Accessibility Guidelines, `>= 4.5:1` contrast) palette colors, and locally bundled DejaVu Unicode fonts.

---

## 4. Protocol & HTTP API Reference

| Endpoint | Success | Error Semantics |
| :--- | :--- | :--- |
| `GET/HEAD /api/health` | `200` `{ok: true, warming: false, uptimeMs, serveStatic, pool}` (worker OS PIDs omitted) | `405` unsupported method · `503` while warming or when no worker is ready |
| `GET/HEAD /api/metrics` | `200` `{ok: true, uptimeMs, requestsTotal, eval: {total, solved, timeouts, errors, latencyMs: {p50, p95, p99, samples}}, rateLimited, pool, staticCache}` | `401` (`WWW-Authenticate: Bearer`) when `METRICS_TOKEN` is set and missing/invalid · `403` non-loopback or forwarded request unless `METRICS_PUBLIC=1` · `405` unsupported method |
| `GET/HEAD /api/packs` | `200` pre-serialized `{ok: true, leanVersion, packs}` (supports gzip + weak `ETag`) · `304` on matching `If-None-Match` | `405` unsupported method · `429` rate limited · `503` if pool unavailable |
| `POST /api/eval` | `200` canonical Lean eval envelope (`solved`, `leanSolved`, `kernelVerified`, `sorryCount`, `branches`, `stepSnapshots`, `errors`, `leanTheoremHeader`, `leanProofLines`) | `400` schema/AST error · `404` unknown `/api/*` · `405` unsupported method · `413` `> 64 KiB` (`Connection: close`) · `415` non-JSON · `429` rate/concurrency (`Retry-After: 1`) · `500` internal · `502` worker stdout overflow · `503` pool busy · `504` timeout |
| `GET/HEAD /*` | `200` static file from `app/build/web` (existing files, including extensionless Flutter license file `assets/NOTICES`, served before SPA `index.html` fallback for unknown extensionless routes) · `304` on matching weak `ETag` | `400` malformed percent-encoding · `403` path traversal · `404` missing asset with extension or blocked `.map`/`.symbols`/dotfile |

*Eval status booleans:* `kernelVerified` means the completed proof passed `Lean.addDecl`, axiom audit, and locked-theorem checks; `leanSolved` means `kernelVerified` with zero errors, zero remaining goals, and `sorryCount == 0`; `solved` means `leanSolved` AND all optional pedagogical mastery gates (such as `requireReverse` or `requireArg`) were satisfied.

*Key runtime env vars:* `HOST`, `PORT` / `PROOFSCRATCH_PORT`, `POOL_SIZE` (1..16), `TRUST_PROXY` (`fly` | `1`), `METRICS_TOKEN`, `METRICS_PUBLIC=1`, `CORS_ALLOW_ALL=1`, `LOG_JSON=1`, `NODE_ENV=production` (masks 5xx internals), `PROOFSCRATCH_ENGINE_BIN`, `PROOFSCRATCH_TMP_DIR`, `LEAN_SYSROOT` / `PROOFSCRATCH_LEAN_TOOLCHAIN`, and Web `?server=` query override.

---

## 5. Architecture Decision Records (ADRs)

1. **Zero-Mathlib Self-Contained Theories & `Init`-Only Runtime Env (over Full Mathlib):**
   Importing Mathlib requires multi-gigabyte downloads and long build/startup times; importing `Lean.*` into the runtime proof environment previously added `~1.2 GB` of compiler `.olean`s. Decoupling `GameSchema.lean` and `ProofScratch.lean` to depend only on `Init` keeps local cold builds around `~22 s` and trims the Windows x64 standalone sysroot to `553.6 MB` (`167.2 MB` zipped), trading away Mathlib's built-in automation tactics.
2. **Closed Block AST (over Free-Text Lean Evaluation):**
   Evaluating bounded `StepNode`/`SafeTerm` ASTs instead of arbitrary Lean source prevents metaprogramming and filesystem/IO abuse without per-request container startup overhead, at the cost of limiting players to the 18 supported tactics.
3. **Persistent Native Lean Workers (over Browser WASM):**
   Lean 4's `libleanshared` (native shared runtime library) and `.olean` footprint exceed mobile browser WASM memory budgets. Persistent native workers keep server-side evaluation latency in the single-digit millisecond range for typical proofs (measured `p50 = 1.2 ms` sequential, `6.5 ms` average across all 158 levels locally, excluding network RTT).
4. **Locally Bundled DejaVu Fonts & CanvasKit (over External CDNs):**
   Building Flutter Web with `--no-web-resources-cdn` prevents client IP leakage to third-party CDNs and enables air-gapped classroom LAN deployments, trading off a `~9.2 MB` uncached initial transfer from the application origin.
5. **Zero-Plugin Android Storage `MethodChannel` (over `path_provider`):**
   Using a 20-line native `MethodChannel` (Flutter's platform-code bridge) keeps the Flutter app free of third-party native plugins—avoiding Windows Developer Mode symlink requirements—while storing Android progress durably in `filesDir`.
6. **Single-Worker `POOL_SIZE=1` Default for `1 GB` Demo Containers:**
   Setting `maxHeartbeats = 5,000,000` and `maxRecDepth = 512` returns deterministic Lean errors on most runaway proofs before Node's `4 s` wall-clock timeout fires, leaving memory headroom in `1 GB` RAM + `512 MB` swap demo VMs (`fly.toml`; observed steady-state worker RSS is `~251 MB` on Windows). This is explicitly a budget/classroom topology, not hardened for hostile multi-tenant CPU contention.

---

## 6. Known Limitations & Future Work

- **Single-Worker Contention & Hostile Traffic:** Under `POOL_SIZE=1`, per-IP concurrency is capped at `2` and `504`/`502` faults incur a 15-token penalty, but a `4 s` worker timeout still recycles the sole worker (`~700 ms` respawn) and sustained slow traffic across multiple IPs can saturate one worker. Public multi-tenant hosts should allocate `2 GB+` RAM with `POOL_SIZE >= 2` and measure Linux glibc RSS under sustained load (potentially adding periodic worker recycling).
- **Lean Stdin Framing & Curriculum Scope:** `Main.lean` reads stdin via 1-byte `stdin.read 1` calls to avoid `fread` over-buffering past `\n`, which incurs extra FFI calls on worst-case `64 KiB` lines (chunked buffered line scanning is a straightforward future optimization). `LinAlg` and `RealAnalysis` omit Mathlib algebraic solvers (`linarith`, `ring`, `omega`, `norm_num`).
- **Per-Request HTTP Client Pooling:** Native `RemoteHttpBackend` opens a per-eval `http.Client` to support immediate cancellation (health checks already use 3-step cold-start retry backoff up to `~4.8 s`); migrating to an abortable persistent client would preserve TLS keep-alive sessions across rapid edits.
- **No Server-Side Accounts / Cloud Sync:** Progress is stored locally to keep the server stateless and avoid storing user data server-side; optional JSON progress export/import can be added without server-side accounts.
- **OS-Level Sandbox Hardening:** For hostile public multi-tenant deployments beyond classroom scale, wrapping `proofscratch-engine` workers in Linux `seccomp`/namespace sandboxes or microVMs adds OS-layer containment beneath the closed-AST layer.
