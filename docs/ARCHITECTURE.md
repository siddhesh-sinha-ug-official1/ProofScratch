# ProofScratch Architecture

ProofScratch pairs a cross-platform Flutter `3.50.1` (Dart `3.14.0`) client with a native Lean `4.33.1` proof engine (`proofscratch-engine`). Proof block trees are serialized as bounded JSON ASTs, elaborated into Lean tactics, and checked by the Lean kernel without Mathlib, `sorry`, or third-party npm packages.

## 1. System Overview

```mermaid
flowchart LR
  subgraph Client["Flutter 3.50.1 Client (Desktop, Web, Mobile)"]
    Views["UI Views<br/>(Hub, World Map, Level Studio)"]
    VM["ProofAppViewModel<br/>(Scoped ValueListenable Slices)"]
    Domain["Domain Layer<br/>(SafeTerm, TreeOps, BranchAritySync, History)"]
    Repo["ProofRepository<br/>(FIFO Persistence)"]
    Store["StorageService<br/>(Web, Desktop IO, Android Channel)"]
    Local["LocalLeanBackend<br/>(Direct NDJSON IPC)"]
    Remote["RemoteHttpBackend<br/>(Cancel-Prior HTTPS / LAN HTTP)"]
  end

  subgraph Bridge["Node 22 Bridge Server (server/)"]
    HTTP["HTTP Router<br/>(index.mjs)"]
    Guard["Validation & Rate Limits<br/>(validation.mjs, rateLimit.mjs)"]
    Static["Streaming Static Assets<br/>(staticAssets.mjs, ETag, CSP)"]
    Pool["Pull-Queue WorkerPool<br/>(workerPool.mjs, leanWorker.mjs)"]
  end

  subgraph Engine["Lean 4.33.1 Proof Engine (lean/)"]
    Main["Main.lean<br/>(Pack Validation, NDJSON Loop)"]
    Ast["Engine/Ast.lean<br/>(Bounds, Parsers, Formatters)"]
    Eval["Engine/Evaluator.lean<br/>(Tactic Eval, Peek Lean, Kernel Gate)"]
    Packs["ProofScratch Library (Init-Only)<br/>(Math Modules, GameSchema, 5 Packs)"]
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

### Trust Boundaries

- **Mathematical soundness TCB:** The Lean `4.33.1` kernel (`Lean.addDecl` plus `Lean.collectAxioms` restricted to `{propext, Classical.choice, Quot.sound}`), the level theorem statements in `lean/ProofScratch/Packs/`, and the algebraic interfaces checked by `ProofScratchConsistency`. Bugs in the Flutter client or tactic evaluator cannot forge a kernel-verified proof.
- **Application isolation boundary:** Request framing, structural validation (`server/validation.mjs`, `Engine/Ast.lean`), per-IP rate and concurrency caps (`server/rateLimit.mjs`), and Lean execution budgets (`maxRecDepth`, `maxHeartbeats`, per-level tactic/rule allowlists).

## 2. Evaluation Pipeline & HTTP API

```mermaid
sequenceDiagram
  autonumber
  participant UI as Flutter LevelStudioView
  participant Net as RemoteHttpBackend
  participant API as server/index.mjs
  participant RL as server/rateLimit.mjs
  participant Pool as WorkerPool / LeanWorker
  participant Lean as proofscratch-engine

  UI->>Net: Debounced eval (cancels prior in-flight HTTP request)
  Net->>API: POST /api/eval (application/json)
  API->>API: Check method (405) & Content-Type (415)
  API->>RL: Resolve client IP & IPv6 /64 bucket key
  RL-->>API: Acquire token & per-bucket concurrency lease
  API->>API: Read bounded body (413) & validate AST (400)
  API->>Pool: pool.send(payload, { signal })
  alt Client aborts while queued
    Pool-->>API: Reject with ABORT_ERR before worker dispatch
  else Dispatched to idle worker
    Pool->>Lean: Single-line NDJSON on stdin (max 64 KiB)
    Lean->>Lean: Evaluate branches with Term.saveState rollback
    Lean->>Lean: Verify proof via addDecl, collectAxioms & locked-rule check
    Lean-->>Pool: Single-line EvalResult JSON on stdout (capped at 1 MiB)
    Pool-->>API: Resolve EvalResult (timeout/overflow recycles worker)
  end
  API->>RL: Release concurrency lease in finally
  API-->>Net: HTTP 200 EvalResult (or 4xx/5xx error JSON)
  Net-->>UI: Update branch state, goal diff, and solved banner
```

### HTTP API Contract

| Endpoint | Success | Error Semantics |
| :--- | :--- | :--- |
| `GET/HEAD /api/health` | `200` `{ok, ready, warming, leanVersion, poolSize, packsLoaded, uptimeSeconds, pool}` (omits worker OS PIDs) | `405` unsupported method; `503` while warming or when no worker/catalog is ready |
| `GET/HEAD /api/packs` | `200` pre-serialized `{ok, leanVersion, packs}` with gzip, weak `ETag`, and `Cache-Control: private, max-age=60`; `304` on matching `If-None-Match` | `405` unsupported method; `429` rate limited; `503` if catalog failed to load |
| `POST /api/eval` | `200` `EvalResult` (`solved`, `leanSolved`, `kernelVerified`, `sorryCount`, `branches`, `stepSnapshots`, `errors`, `leanTheoremHeader`, `leanProofLines`) | `400` invalid schema/AST; `405` wrong method; `413` oversized body (`Connection: close`); `415` non-JSON; `429` rate/concurrency (`Retry-After: 1`); `500` internal error; `502` stdout overflow; `503` pool busy; `504` timeout |
| `GET/HEAD /*` | `200` static asset from `app/build/web` (existing files such as `assets/NOTICES` are served before SPA `index.html` fallback for extensionless routes); `304` on matching weak `ETag` | `400` malformed percent-encoding; `403` path traversal; `404` missing asset with extension or blocked `.map`/`.symbols`/dotfile |

**Eval booleans:**
- `kernelVerified`: proof term has zero `sorry`, zero metavariables, zero locked-theorem references, and passed `Lean.addDecl` + `Lean.collectAxioms`.
- `leanSolved`: `kernelVerified` with zero errors, zero remaining goals, and `sorryCount == 0`.
- `solved`: `leanSolved` plus any pedagogical level constraints (such as `requireReverse` or `requireArg`).

**Server environment variables:** `HOST`, `PORT` / `PROOFSCRATCH_PORT`, `POOL_SIZE` (`1..16`), `TRUST_PROXY` (`fly` or `1`), `CORS_ALLOW_ALL=1`, `NODE_ENV=production` (masks 5xx internals), `PROOFSCRATCH_ENGINE_BIN`, `PROOFSCRATCH_TMP_DIR`, `LEAN_SYSROOT` / `PROOFSCRATCH_LEAN_TOOLCHAIN`, `ELAN_HOME`. Web builds also accept a `?server=` query override.

## 3. Lean 4.33.1 Engine (`lean/`)

- **`Init`-only runtime library (`ProofScratch.lean`):** Exports `Tactics`, `MyNat`, `NNGTheorems`, `SetTheory`, `LinAlg`, `RealAnalysis`, `GameSchema`, and the 5 packs (`NNG4`, `SetTheory`, `Logic`, `LinAlg`, `RealAnalysis`). It omits `ProofScratch.Engine.*` and `ProofScratchConsistency` so `Lean.importModules #[{ module := \`ProofScratch }]` loads only Lean's `Init` library and local `.olean` files, keeping compiler/IO APIs out of the proof environment and shrinking standalone sysroots.
- **Compile-time consistency library (`ProofScratchConsistency.lean`):** Built as a separate Lake target (`defaultTargets = ["ProofScratch", "ProofScratchConsistency", "proofscratch-engine"]`) so `lake build` verifies non-trivial zero-`sorry` consistency witnesses without loading them into runtime workers:
  - `LinAlg.linAlg_nontrivial_consistent`: concrete `Int` model (`1 ≠ 0`) for `Scalar`, `VecGroup`, `VecSpace`, and `InnerProd`.
  - `RealAnal.realField_nontrivial_consistent`: quotient construction of dyadic rationals (`m / 2^k`) satisfying `RealField` with `0 < 1`.
- **`Main.lean`:** Registers `allPacks`, runs `validateAllPacks` at startup (checking duplicate IDs, unregistered rules, and broken world prerequisites), imports `ProofScratch`, and serves `ping`, `packs`, and `eval` over NDJSON. Stdin enforces a `64 KiB` line cap with a `128 KiB` drain-or-exit framing guard (exit code `2`).
- **`Engine/Ast.lean`:** Enforces hard bounds (`maxTotalNodes = 64`, `maxTreeDepth = 6`, `maxTermDepth = 5`, `maxTermNodes = 24`, `maxNumericLit = 50`, `maxIdentLen = 64`, `maxFormattedStrLen = 16384`, `maxResponseBytes = 1048576`), rejects Lean keywords and unsafe characters in `isSafeUserBinder`, parses `StepNode` and `SafeTerm` under node budgets, and renders `SafeTerm` via `GamePack.operatorSpecs` (qualifying constants when shadowed by local binders). If a serialized eval response exceeds `1 MiB`, `evalResultToJson` drops intermediate `stepSnapshots` to stay below Node's `2 MiB` stdout cap.
- **`Engine/Evaluator.lean`:** Elaborates the 18 allowlisted tactics and per-level allowed rules/operators inside `Elab.Tactic.withoutRecover` on a fresh synthetic opaque metavariable, rolling back `Term.saveState` on tactic failure and checking expression sizes (`maxGoalExprSize = 4000`, `maxLocalCtxExprSize = 8000`, `maxProofExprSize = 100000`) under `maxRecDepth = 512` and `maxHeartbeats = 5,000,000`. Emits **project-compilable** Lean 4 code (`import ProofScratch`) for **Peek Lean**.

## 4. Node 22 Bridge (`server/`)

The server uses only Node 22 built-in modules (`node:http`, `node:child_process`, `node:zlib`, `node:net`, `node:fs`, `node:stream`, `node:crypto`):

- **`index.mjs`:** Binds immediately while warming Lean workers asynchronously (`503` on `/api/health` until at least one worker and the pack catalog are ready, retrying catalog load if initial warm-up fails). Pre-serializes and pre-gzips `/api/packs` once with weak `ETag` support. Holds per-bucket concurrency leases in `finally` until `pool.send()` settles while forwarding `AbortSignal` to cancel queued requests (`ABORT_ERR`). Applies a 15-token penalty on client-triggered `504` timeouts and `502` stdout overflows.
- **`workerPool.mjs` & `leanWorker.mjs`:** Pull-queue pool (`POOL_SIZE` capped at `16`, `maxPending = 64`, `queueWaitTimeoutMs = 8000`) with synchronous `reserved` slot tracking to avoid async double-dispatch. Spawns `proofscratch-engine` with an allowlisted environment, enforces `4 s` request timeouts (`LEAN_TIMEOUT` -> `504`) and a `2 MiB` stdout line cap (`502`), and recycles workers immediately on timeouts/overflows without triggering crash-loop exponential backoff.
- **`validation.mjs`:** Pre-validates the `63 KiB` JSON body cap (`MAX_BODY_BYTES`), `packId`/`worldId` patterns, `levelId` (`1..200`), allowed keys, and recursive AST depth/node bounds before payloads reach `WorkerPool`.
- **`rateLimit.mjs`:** Fails closed when `req.socket.remoteAddress` is absent. Resolves client IPs according to `TRUST_PROXY`: `fly` trusts `Fly-Client-IP` from loopback, Fly 6PN (`fdaa::/16`), or `172.16.0.0/12` peers; `1` trusts the rightmost `X-Forwarded-For` IP from loopback or RFC-1918 peers; unset ignores forwarding headers. Buckets non-loopback IPv6 clients by `/64` prefix (`bucketKeyForIp`) and enforces bounded LRU token buckets (`maxRateEntries = 10000`; `60` burst / `3/s` public, `120` burst / `6/s` direct LAN, direct loopback exempt) plus concurrency caps (`min(8, max(2, poolSize * 2))` public, `16` direct LAN).
- **`staticAssets.mjs`:** Streams `app/build/web` files directly from disk with on-the-fly gzip (`createGzip`) for text assets (`.html`, `.js`, `.mjs`, `.css`, `.json`, `.svg`) larger than `1024` bytes when accepted by the client. Uses weak `ETag` (`304`), `Cache-Control: public, max-age=86400` for static fonts/icons (`.ttf`, `.woff2`, `.png`, `.ico`) and `no-cache` for HTML/JS/CSS, `.wasm`, and tree-shaken `.otf` icon fonts, `Content-Security-Policy`, and `404` blocking for dotfiles, `.map`, and `.symbols`.

## 5. Flutter 3.50.1 Client (`app/`)

- **Layered layout (`app/lib/`):**
  - `domain/models/` & `domain/services/`: Pure-Dart models (`StepNode`, `SafeTerm`, `game_models.dart`, `backend_config.dart`, `TreeOps`) and services (`BranchAritySync`, `ProofHistory`, `CampaignProgress`, `BugReportFormatter`).
  - `data/`: `ProofRepository` (FIFO serialized persistence and backend selection), `StorageService` (Web `localStorage`, atomic desktop file writes, and a zero-plugin Android `MethodChannel('dev.proofscratch/storage')`), `LocalLeanBackend`, and `RemoteHttpBackend`.
  - `ui/`: `ProofAppViewModel`, feature views (`GameHubView`, `WorldMapView`, `LevelStudioView`, `SetupScreen`), split block palette and state panel widgets, and bundled DejaVu fonts (`DejaVuSans`, `DejaVuSansMono`).
- **Backends:**
  - `LocalLeanBackend` (`local_lean_backend_io.dart`) talks directly to `proofscratch-engine` over NDJSON stdin/stdout and probes bundled `lean/sysroot/lib/lean` before `~/.elan`, allowing standalone desktop builds to run without `elan` or Node.js.
  - `RemoteHttpBackend` cancels prior in-flight eval calls on new edits and requires `https://` for non-local hosts (cleartext `http://` is limited to loopback, RFC-1918 private LAN IPv4 addresses, and `.local` mDNS hostnames).
- **State & UI behavior:** `ProofAppViewModel` splits notifications across scoped `ValueListenable` slices (`screenListenable`, `storageWarningListenable`, `chromeListenable`) so block edits do not rebuild the outer `Scaffold` or `AppBar`. Step-cursor replay reads cached `stepSnapshots` locally without extra Lean calls. The in-app **Bug Report** action lives under the **More (⋮)** menu.

## 6. Known Tradeoffs

- **Pedagogical typeclasses vs. Mathlib:** `LinAlg` and `RealAnalysis` define compact interfaces rather than importing Mathlib's real numbers or solvers (`linarith`, `ring`, `omega`). Both are backed by non-trivial compile-time models (`ProofScratchConsistency`), keeping builds fast and sysroots small at the cost of narrower automation.
- **Project-compilable Peek Lean output:** Exported theorems in **Peek Lean** compile cleanly against `import ProofScratch` (verified across all 158 levels in CI) rather than zero-import standalone Lean files, because custom curriculum types (`MyNat`, `VecSpace`, `RealField`) live in `ProofScratch`.
- **Single-worker container default (`POOL_SIZE=1`):** The default `1 GB` RAM Fly.io configuration (`fly.toml`) runs a single Lean worker for demos and classroom study groups. A `4 s` timeout recycles that worker briefly, so public multi-tenant deployments should provision larger hosts with `POOL_SIZE >= 2`.
- **Offline Web first-load size:** Building with `--no-web-resources-cdn` bundles CanvasKit WASM and DejaVu fonts locally so LAN and air-gapped classrooms make zero external requests, at the cost of a larger uncached initial transfer.
- **Application-layer isolation:** Closed ASTs, `Init`-only environments, and Lean resource caps provide application-layer isolation rather than per-request OS containers. Run public servers as a non-root user with OS memory and CPU limits (as in `Dockerfile`).
- **Local-only progress:** Solved progress and saved drafts stay on the client device to keep the server stateless and avoid storing user accounts.
