# ProofScratch — Architecture & Hardening Specification

> **Document Status:** Reference Architecture Specification (`v1.0.0`, Apache-2.0)  
> **Document Structure:** Sections 1–7 define system architecture, external contracts, trade-offs, and risk mitigations. `## Detailed Implementation Plan` defines exact file boundaries, module contracts, 6 incremental buildable phases, and verification gates.

---

## 1. Problem Statement & Current System Overview

**ProofScratch** is a local-first, cross-platform visual theorem-proving game that turns formal Lean 4 proofs into interlocking Scratch-style puzzle blocks with zero IDE clutter, zero `sorry` placeholders (Lean's escape hatch that accepts unproven goals without proof), and genuine kernel verification.

### Core Domain Concepts
- **Game Packs, Worlds & Levels:** Curricula are structured into **Game Packs** (e.g., Natural Number Game 4 (`NNG4`), Set Theory, Logic, Linear Algebra, Real Analysis), each containing a 5-tier prerequisite DAG of **Worlds** (with final **Boss** levels) and progressive **Levels**. Each level declares an allowlist of unlocked tactics and rules (`allowedTactics`, `allowedRules`), an optional `unlockBanner` celebrating newly unlocked blocks, and optional **mastery constraints** (e.g., requiring reverse rewrite `←` or explicit rule arguments on tutorial levels, emitting a `masteryNudge` when a proof is mathematically valid but skips the taught mechanic).
- **Zero-Mathlib Core Theories:** Rather than importing Mathlib (Lean's multi-gigabyte standard math library), ProofScratch ships tiny, self-contained core Lean 4 theories (`MyNat`, `NNGTheorems`, `SetTheory`, `LinAlg`, `RealAnalysis`, `Tactics`; the Logic pack uses Lean's built-in `Prop` connectives directly) with irreducible definitions so students cannot cheat arithmetic levels via reflexivity (`rfl`).
- **Scratch Proof Blocks & C-Blocks:** Linear tactics (`rfl`, `rw`, `intro`, `exact`, `apply`, `use`, `have`, `symm`, `left`, `right`, `simp_add`, `decide`, `contrapose`, `trivial`, `contradiction`) snap vertically as stack blocks or flat-bottom finish caps. Branching tactics (`induction`, `cases`, `constructor`) render as **C-blocks**—C-shaped frames with labeled branch mouths (`case 0`, `case succ`, etc., with a top interlocking notch bump on `cHeader`) enclosing nested child step lists whenever Lean produces `>= 2` subgoals (0-subgoal and 1-subgoal `cases` execute flat; `_syncBranchArities` in the client reconciles stored child branch counts with Lean's actual `childBranchKeys`). Clicking any block activates **step-cursor time-travel** (displaying that step's cached proof state in 0 ms without re-querying Lean).
- **Peek Lean:** An in-app modal displaying plain, copyable Lean 4 source code generated from the player's snapped blocks (`import ProofScratch` + `open <pack.openNamespaces>` + `leanTheoremHeader` + `leanProofLines`), guaranteed to compile inside the ProofScratch Lean workspace via `lake env lean`.
- **Campaign Sandbox Toggle (`sandboxMode`):** A UI setting allowing educators/reviewers to browse and open locked worlds and levels out of order without completing prerequisite worlds (unrelated to the Lean kernel's execution security sandbox).

### How the Existing System Works Today
ProofScratch is an uncommitted ~18,000-LOC monorepo across three deterministic runtimes (zero external Lake packages, zero npm dependencies, and three pure-Dart runtime packages `http`, `path`, `web`):

1. **Lean 4.33.1 Kernel Engine (`lean/`):**
   - Compiles `proofscratch-engine`, a native Lean 4 executable dynamically linked against Lean's runtime shared library (`libleanshared`) that loads ProofScratch's precompiled `.olean` theory modules via `LEAN_PATH` at startup.
   - Serves **5 Game Packs, 25 Worlds, and 158 Levels** (`NNG4`: 9 worlds / 78 levels; Set Theory: 5 / 24; Logic: 4 / 20; Linear Algebra: 4 / 22; Real Analysis: 3 / 14) over line-delimited JSON (`NDJSON`) on `stdin`/`stdout` supporting `ping`, `packs`, and `eval`.
   - Evaluates tactic block trees step-by-step on a fresh opaque goal metavariable (a placeholder representing the unproven theorem target) inside non-recovering elaboration with state rollback on failure. A level turns solved only after confirming zero `sorry`, zero unresolved metavariables, zero disallowed pack theorems, Lean kernel acceptance via `Lean.addDecl` on an isolated environment copy, and axioms restricted to `{propext, Classical.choice, Quot.sound}`.
2. **Zero-Dependency Node 22 Bridge (`server/`):**
   - Manages persistent `proofscratch-engine` child processes via a shared pull-queue `WorkerPool` wrapping `LeanWorker` (crash restart + per-request timeout).
   - Serves the compiled Flutter Web bundle (`app/build/web`) and exposes `GET /api/health`, `GET /api/packs`, and `POST /api/eval` with AST validation and per-IP token-bucket rate limiting for localhost, classroom LAN Wi-Fi, and Fly.io container hosting.
3. **Flutter 6-Platform Client (`app/`):**
   - Renders the Game Hub, 5-tier World Map, Level Studio (block palette, C-block proof stack, live Objects/Assumptions/Goals panel with goal diff, Peek Lean dialog), and Setup screen.
   - Runs behind a unified `ProofBackend` interface in **Local Mode** on Desktop (spawns `proofscratch-engine` directly via `LocalLeanBackend`, zero Node server needed) or **Remote Mode** on Web/Mobile/Desktop (talks HTTP to the Node bridge via `RemoteHttpBackend`).
   - Persists solved levels, saved block trees, `sandboxMode`, and backend settings via `ProofRepository` + platform `StorageService` (`localStorage` on Web, `state.json` on desktop/mobile).
4. **Repository & Launch Tooling:**
   - Ships Windows/POSIX launchers (`start.ps1`, `start.sh`), a 3-stage `Dockerfile`, `fly.toml`, `.github/workflows/ci.yml`, `LICENSE` (Apache-2.0), and `CREDITS.md`. Git is initialized on an unborn `main` branch (`0` commits, no remote).

### Why the Prototype Cannot Ship to Public GitHub Yet
Read-only archaeology exposed concrete defects across every layer:
- **Lean 4 Engine & Packs:** `Main.lean` is a 1,603-LOC monolith coupling generic evaluation to NNG4 error strings and hardcoded pack operators alongside an orphaned v1 `Levels.lean`. Recursion depth capping is inactive; `stdin` line reads and recursive JSON parsing permit pre-cap memory blowups; high heartbeat ceilings (Lean's internal elaboration compute budget) exceed Node's request timeout (amplifying slow requests into worker `SIGKILL`s); `intro rfl` bypasses safe-binder rules (performing equality elimination or shadowing `rfl`); `nng4/algorithm/4–5` leak `succ_inj`/`succ_ne_zero` allowing 1-click cheats; `set_theory/demorgan` L2–L4 reference three **ghost rules** (rule IDs listed in `allowedRules` but unregistered in the pack rule table); `real_analysis` dumps all 26 rules at `sequences` L1; and **Peek Lean** exports uncompilable Lean across ~150+ levels (missing `import`/`open` preambles, missing `Sort`/typeclass binders, untyped `NNG4`/`LinAlg` numerals, ambiguous `•` notation, unbounded binder telescoping, emitting `rw` instead of `rewrite`, emitting Mathlib-only `contrapose!`, and mis-indenting single-subgoal `cases`).
- **Node Server & Worker Pool:** An async microtask race in `LeanWorker` breaks `WorkerPool` queue caps and routes burst traffic onto one worker; unbounded stdout line buffering risks V8 OOM; `TRUST_PROXY=fly` accepts spoofed `Fly-Client-IP` headers from untrusted peers; aborted POSTs leak in-flight IP slots; static serving re-reads and gzips multi-megabyte bundles on every GET and HEAD while serving dev `.map`/`.symbols` files and risking 1-hour cache skew on unhashed JS; `server/` lacks `package.json` and HTTP/pool tests.
- **Flutter Client & Platform Packaging:** Android stores progress in OS-evictable system temp storage; IO writes are non-atomic and unserialized across concurrent saves, and corrupt JSON silently wipes progress; `LocalLeanBackend` has an infinite 250 ms respawn loop, a 20 s disposal hang, and a coalescing race; `RemoteHttpBackend` lacks single-flight request cancellation; undo/redo keyboard shortcuts fail when blocks are tapped or tabs switch; four palette/hero colors violate WCAG AA (`< 4.5:1`); phone widths `< 380px` overflow in Setup and World Map; simplification rewrites produce zero visual diff; `intro`/`have` binder inputs are mis-validated; and interactive canvas controls lack accessibility semantics.
- **Supply-Chain, Leak & Legal Hygiene:** Tracked files hardcode workstation drive paths; CI and `Dockerfile` pin Flutter `3.29.3` (Dart `3.7.2`) while `app/pubspec.lock` requires Dart `>= 3.13.0`; Web builds omit `--no-web-resources-cdn` (leaking player IPs to Google CDN without SRI and breaking offline campus LANs); `Dockerfile`/CI install `elan` via unpinned `master` `curl | sh` and floating GitHub Actions tags; `LICENSE` lacks a copyright owner while native runners include proprietary rights-reserved strings conflicting with Apache-2.0; no Apache-2.0 `NOTICE` exists for `NNG4`; and `Credits & License` omits Apache-2.0, Lean FRO, and Flutter's third-party license registry.

---

## 2. Goals, Non-Goals & Locked Architectural Decisions

### Locked Design Decisions
1. **Attribution & Issue Links:** Use `Copyright 2026 ProofScratch Contributors` under Apache-2.0 across `LICENSE`, `NOTICE`, and native manifests. Keep issue references repo-relative (`.github/ISSUE_TEMPLATE/bug_report.md`) with clear copyable instructions in-app until a public GitHub remote is configured, shipping zero placeholder URLs.
2. **Cohesive Modularization (Full Flagship):** Decompose `Main.lean` into three cohesive Lean modules driven by declarative `GameSchema` metadata; split Flutter's monolithic model/service concerns cleanly behind the existing `ChangeNotifier` architecture without introducing external state frameworks.
3. **Offline Privacy & SDK Parity:** Build Flutter Web with `--no-web-resources-cdn` and `--suppress-analytics` so LAN and hosted deployments make zero third-party runtime CDN requests. Standardize local, Docker, and CI builds on **Flutter `3.50.1`** (Dart `3.14.0`, enforcing `app/pubspec.lock`) and **Lean `4.33.1`**.
4. **Android-Only Native Storage Channel (Zero Plugins):** Preserve ProofScratch's **zero native Flutter plugin / Zero Windows Developer Mode** guarantee by scoping a ~20-line native `MethodChannel` (`dev.proofscratch/storage`) strictly to **Android** (where system temp is evictable), keeping desktop and iOS on verified pure-Dart paths with atomic writes.

### Measurable Goals
- **Kernel, Pack & Peek Soundness:** 158/158 canonical level solutions verified by Lean 4.33.1 (`0 sorry`, allowed axioms only), zero cheat bypasses on `nng4/algorithm/4–5`, zero ghost rules (enforced at boot by pack validation), accurate progressive unlocks across all packs, and **158/158 exported Peek Lean proofs compile cleanly under core Lean 4.33.1** (`lake env lean`).
- **Server & Pool Determinism:** Synchronous `WorkerPool` load accounting passing concurrent burst, queue-cap, timeout, crash-recovery, rate-limit, proxy-spoof, static-cache, and malformed-input HTTP test suites via `node --test`, with Lean heartbeat limits tuned below Node's timeout so slow proofs return deterministic Lean errors without `SIGKILL` amplification.
- **Client Reliability & Accessibility:** Atomic crash-safe IO storage with `.bak` corruption recovery and durable Android storage, bounded backoff and clean process disposal in `LocalLeanBackend`, single-flight coalescing in Remote Mode, verified WCAG AA contrast (`>= 4.5:1`) everywhere, studio-wide undo/redo keyboard shortcuts, zero overflow at `360x800` across all screens, and accessibility semantics on interactive controls.
- **Release & Supply-Chain Hygiene:** Zero workstation path leaks, SHA-pinned GitHub Actions, checksum-verified `elan` and Flutter downloads, dual-OS CI (`ubuntu-latest` + `windows-latest`), Apache-2.0 `NOTICE` + `showLicensePage`, and clean initial public git history.

### Non-Goals
- Adding Mathlib or free-text Lean code editing (ProofScratch remains a closed, sandboxed Scratch-block AST language).
- Adding user accounts, cloud sync databases, telemetry backends, or AI/LLM runtime integrations.
- Shipping signed Play Store APKs, notarized macOS DMGs, or App Store IPAs (manifests are cleaned and build-ready; release signing remains user-supplied).
- Expanding beyond the existing 5 packs / 25 worlds / 158 levels.

---

## 3. System Architecture (100% Deterministic Core)

ProofScratch is **100% deterministic**: every AST parse, proof step, Lean kernel check, rate-limit decision, goal diff, and persistence write executes in pure deterministic code with automated verification and zero runtime LLM or external AI calls.

```mermaid
flowchart LR
  subgraph Client["Flutter Client (Thin UI + Pure-Dart Core)"]
    Views["UI Views + Shared Primitives + Semantics"]
    UICore["UI Core: Theme, ScratchPainter, GoalDiff"]
    VM["ProofAppViewModel (ChangeNotifier Facade)"]
    Domain["Domain: SafeTerm, TreeOps, StepNode, GameModels, History, Campaign, BugReport"]
    Repo["ProofRepository (Serialized Write Queue)"]
    Store["StorageService (Web localStorage / Atomic IO / Android Channel)"]
    Local["LocalLeanBackend (Desktop NDJSON + Backoff)"]
    Remote["RemoteHttpBackend (Single-Flight HTTP Client)"]
  end

  subgraph Bridge["Node 22 Zero-Dep Bridge"]
    HTTP["HTTP Router + Strict Validator + Safe Rate/Concurrency Limiter + Text Gzip Cache"]
    Pool["Pull-Queue WorkerPool (Sync Reservation + Backoff)"]
  end

  subgraph TCB["Lean 4.33.1 Trusted Computing Base (Zero Mathlib, Zero sorry)"]
    Main["Main (Pack Registry, Startup Pack Check, Bounded NDJSON Loop)"]
    Ast["Engine.Ast (Limits, Cumulative Parsers, Strict JSON Codecs)"]
    Eval["Engine.Evaluator (Declarative Operators, Rollback Eval, Peek Emitter, Kernel Gate)"]
    Packs["GameSchema + 5 Game Packs (25 Worlds · 158 Levels)"]
  end

  Views --> VM
  Views --> UICore
  VM --> Domain
  VM --> Repo
  Repo --> Store
  Repo --> Local --> Main
  Repo --> Remote --> HTTP --> Pool --> Main
  Main --> Ast
  Main --> Eval
  Main --> Packs
  Eval --> Ast
  Eval --> Packs
```

### Frozen Minimal Core vs. Thin Outer Adapters
1. **Lean 4.33.1 Trusted Computing Base (`lean/ProofScratch/`):**
   - **Three cohesive modules:** `Engine/Ast` (bounds, safe binder/identifier rules, cumulative-budget parsers, strict JSON codecs), `Engine/Evaluator` (declarative operator elaboration, pack-agnostic errors, rollback tree evaluation, core-compilable Peek Lean emission, active recursion/heartbeat caps, kernel `addDecl`/`collectAxioms` gate), and thin `Main` (pack registry, boot-time pack integrity verification, bounded chunked NDJSON framing, cached pack catalog).
   - **Declarative Data Layer:** `GameSchema` + 5 independent `Packs/*.lean` modules declare all operators, rules, and object terminology; zero pack names or NNG4 copy exist inside `Engine/`.
2. **Node 22 Outer Adapter (`server/`):**
   - Thin HTTP + static asset adapter over a synchronous-reservation `WorkerPool` and minimal-env, line-capped `LeanWorker`.
   - Binds the HTTP port immediately on boot while warming workers asynchronously, returning HTTP `503` on `/api/health` until ready so container health checks and client boot retries coordinate cleanly.
   - Serves Flutter Web static assets with a small bounded in-memory gzip cache strictly for compressible text bundles (streaming `.wasm` directly with `ETag`/`304`), strips/blocks `.map`/`.symbols`/dotfiles, serves extensionless existing files (such as `assets/NOTICES`) before SPA fallback, skips body I/O on `HEAD`, enforces strict CSP and `Vary` headers, and drains idle connections on shutdown.
3. **Flutter Client (`app/`):**
   - **Domain Core:** Separates strict `SafeTerm` parsing/formatting (curried applications, precedence, client-side limit parity, safe binder checks), deterministic `TreeOps` (dot-path addressing, index-safe focus/expansion updates), typed `GameModels`, bounded `ProofHistory`, pure `CampaignProgress`, and path-redacted `BugReportFormatter`.
   - **Data Adapters:** `ProofRepository` serializes all storage writes via a FIFO queue; `StorageService` performs atomic temp-replace IO writes with corruption backup and uses an Android-only native channel for durable app-private storage; `LocalLeanBackend` enforces synchronous latest-wins `eval` coalescing (superseding earlier queued `eval` requests cleanly), exponential backoff with circuit breaker, raw-byte stdout caps, and clean process termination; `RemoteHttpBackend` enforces public-HTTPS / LAN-HTTP policy and single-flight request coalescing.
   - **UI Layer:** Keeps `GoalDiff` in UI core with prefix/suffix trimming and inline deletion markers; enforces WCAG AA `>= 4.5:1` palette contrast, studio-level keyboard shortcuts, accessible `Semantics`, shared pickers/headers, and zero-overflow phone layouts.

---

## 4. External Contracts, Schemas & Exit Codes

### A. Lean NDJSON Protocol (`stdin` -> `stdout`, 1 JSON object per line, UTF-8)
- **Framing & Line Limits:** Max `65,536` UTF-8 bytes per stdin line. If a line exceeds `65,536` bytes, Lean drains up to `131,072` bytes looking for `\n`: if found, it emits `{"id":"","ok":false,"error":"Request exceeds 64 KiB limit"}` and stays synced; if no newline appears within `131,072` bytes, it emits the error and exits with code `2` so the supervisor respawns cleanly. Clients serialize one request per worker at a time and enforce the `65,536`-byte cap before writing. Worker stdout lines are capped at `2 MiB` by supervisors (`LeanWorker`, `LocalLeanBackend`); exceeding the cap kills and restarts the worker and fails the active request.
- **Startup Handshake (Preserved):** Emits `{"type":"ready","leanVersion":"4.33.1"}` after startup pack validation succeeds.
- **Commands:**
  - `{"id":"<str>","cmd":"ping"}` -> `{"id":"<str>","ok":true,"pong":true,"leanVersion":"4.33.1"}`
  - `{"id":"<str>","cmd":"packs"}` -> `{"id":"<str>","ok":true,"leanVersion":"4.33.1","packs":[<GamePack>...]}` (cached once in memory; `<GamePack>` contains `{id, title, subtitle, openNamespaces: string[], operators: string[], rules: RuleMeta[], worlds: WorldMeta[]}`, where `RuleMeta = {id, label, statement, arity, category}`, `WorldMeta = {id, title, shortTitle, description, icon, tier, requires, levels: LevelMeta[]}`, and `LevelMeta = {id, packId, worldId, slug, title, subtitle, isBoss, allowedTactics, allowedRules, allowReverse, allowArgs, allowAtHyp, allowOcc, requireReverse, requireArg, unlockBanner, hint, leanTheoremHeader, initial: StateSnapshot}`).
  - `{"id":"<str>","cmd":"eval","packId":"<str>","worldId":"<str>","levelId":<int>,"steps":[<StepNode>...]}` -> strict validation; missing or mistyped required fields return `{"id":"<str>","ok":false,"error":"..."}` (no silent fallback to `"nng4"/"tutorial"`). The legacy `"levels"` command is removed.
- **Canonical `SafeTerm` & `StepNode` Schemas:**
  - `<SafeTerm>`: either `{ "atom": "<ident-or-int-0..50>" }` (or bare JSON string/int shorthand `0..50`) or `{ "op"|"head": "<string>", "args": [<SafeTerm>...] }` (max depth `5`, max `24` nodes).
  - `<StepNode>` (canonical shorthand uses `"kind": "<TacticKind>"`; legacy grouped wrappers `{kind: "simple"|"term_tac"|"branch", op: "<TacticKind>"}` and `{kind: "nth_rewrite"}` are accepted and normalized to canonical shorthand `"kind"` = `op` or `"rw"`): `{ "uid"?: "<str<=64>", "kind": "<TacticKind|simple|term_tac|branch|nth_rewrite>", "op"?: "<str>", "rule"?: "<str<=64>", "rev"?: <bool>, "args"?: [<SafeTerm>...], "target"?: "<str<=64>", "occ"?: <int 0..64>, "name"?: "<str<=64>", "expr"?: <SafeTerm>, "witness"?: <SafeTerm>, "branches"?: [[<StepNode>...]...] }` (max `64` total nodes, max depth `6`, max `8` branches per step).
  - Valid `TacticKind` values (18): `rfl`, `rw`, `induction`, `cases`, `constructor`, `intro`, `exact`, `apply`, `use`, `have`, `left`, `right`, `symm`, `simp_add`, `decide`, `contrapose`, `trivial`, `contradiction`.
- **Canonical Eval Success Envelope (100% Wire-Compatible with Flutter & E2E):**
  - `{ id, ok: true, packId, worldId, levelId, solved: bool, leanSolved: bool, kernelVerified: bool, sorryCount: int, masteryNudge?: string, initial: StateSnapshot, objects: ObjectItem[], assumptions: AssumptionItem[], goals: string[], branches: Record<branchKey, BranchState>, stepSnapshots: Record<stepKey, StepSnap>, errors: TreeError[], leanTheoremHeader: string, leanProofLines: string[] }`.
  - Semantics: `leanSolved` & `kernelVerified` turn `true` when Lean proves the theorem with `0` `sorry` and allowed axioms; `solved` equals `leanSolved && kernelVerified && masteryNudge == null` (so a valid proof skipping a required tutorial mechanic yields `leanSolved: true, kernelVerified: true, solved: false, masteryNudge: "..."`).
  - Nested shapes (preserving every live field consumed by Flutter & `test-e2e.mjs`): `StateSnapshot = { objects: [{name, type}], assumptions: [{name, prop}], goals: string[] }`; `BranchState = { branchKey, caseTag, label, initial: StateSnapshot, current: StateSnapshot, prevGoal?: string, solved: bool, error?: TreeError }`; `StepSnap = { stepKey, stepIndex: int, leanLine: string, comment?: string, childBranchKeys: string[], objects, assumptions, goals }`; `TreeError = { stepKey, branchKey, stepIndex: int, friendly: string, leanMessage: string }`.
  - Unused duplicate aliases (`snapshots`, top-level `error` on `ok: true`) are removed; all live keys consumed by Flutter and `test-e2e.mjs` are preserved.
  - Peek Lean standalone text (`generateLeanFileText` in Flutter and `test-e2e.mjs` compiler verification) prepends `import ProofScratch` + `open <pack.openNamespaces>` above `leanTheoremHeader` + `leanProofLines`.
- **Exit Codes:** `0` on clean `stdin` EOF; `1` on unrecoverable environment/module/pack-validation failure (`stderr` diagnostic); `2` on unrecoverable stdin framing overflow (>128 KiB without `\n`). Unexpected exceptions inside request dispatch return `{"id":"<extracted-or-empty>","ok":false,"error":"..."}` without terminating the worker.

### B. HTTP API Contract (`server/index.mjs`)
| Endpoint | Success | Error Codes & Semantics |
| :--- | :--- | :--- |
| `GET/HEAD /api/health` | `200` `{ok: true, warming: false, uptimeMs, serveStatic, pool: {ok, poolSize, readyWorkers, totalPending, queued, leanVersion, workers}}` | `503` `{ok: false, warming: bool, uptimeMs, serveStatic, pool}` while warming or when `readyWorkers == 0`; `405` on other methods |
| `GET/HEAD /api/packs` | `200` `{ok: true, leanVersion, packs}` (cached) | `503` if pool warming/unavailable; `405` on other methods |
| `POST /api/eval` | `200` canonical Lean eval envelope (`Content-Type` media type `application/json` required; body `{packId, worldId, levelId, steps}`) | `400` malformed JSON / schema violation; `405` non-POST; `413` body > 64 KiB (`Connection: close`); `415` non-JSON Content-Type; `429` rate/concurrency limit (`Retry-After`); `503` pool saturated/down; `504` Lean eval timeout |
| `Unknown /api/*` | — | `404` JSON `{ok: false, error: "Not found"}` (never SPA HTML fallback) |
| `GET/HEAD /*` | Static file from `app/build/web` (`ETag`, `304` with `Vary` & `Cache-Control`, text gzip cache, `HEAD` skips body). Existing files (including extensionless `assets/NOTICES`) serve directly before SPA fallback; extensionless non-existent routes fall back to `index.html`. | `404` missing asset with extension or blocked `.map`/`.symbols`/dotfile segment |

- **Rate & Concurrency Baselines:** Public/remote IPs: burst `60`, refill `3.0` tokens/s, max concurrent `8`. LAN RFC-1918 clients (`HOST=0.0.0.0`, no proxy): burst `120`, refill `6.0` tokens/s, max concurrent `16`. Loopback (`127.0.0.1`, `::1`): exempt from rate limit, still bounded by pool `maxPending = 64`. Timeouts (`504`) cost `1` token (not `5`). `TRUST_PROXY=fly` reads `Fly-Client-IP` (validated via `net.isIP`) only when `TRUST_PROXY=fly` is explicitly enabled and `req.socket.remoteAddress` is loopback (`127.0.0.1`/`::1`), Fly 6PN (`fdaa::/16`), or Fly's internal IPv4 Machine bridge (`172.16.0.0/12`, used when `fly-proxy` forwards to `0.0.0.0:8080`). Local/LAN scripts (`start.ps1`/`start.sh`) and `Dockerfile` leave `TRUST_PROXY` unset, so LAN peers can never spoof proxy headers.

### C. Persistent Local State (`schemaVersion: 2`, Wire-Compatible)
- **Canonical Keys (Preserved):** `{ "schemaVersion": 2, "solvedKeys": ["pack/world/id", ...], "proofs": { "pack/world/id": [<StepNode>...] }, "sandboxMode": bool, "config": { "mode": "local"|"remote", "elanHome": str, "toolchainName": str, "leanProjectDir": str, "remoteUrl": str, "manualRemoteOverride": bool } }`.
- **IO Atomicity & Recovery:** Desktop/Android writes persist via temp-file + flush + atomic replace. Unparseable JSON is moved aside to a timestamped `.bak` file and surfaced via a non-blocking corruption notice so user progress is never silently overwritten.
- **Web Storage (`localStorage` key `proofscratch.flutter.state.v1`):** Corrupt JSON is copied to `proofscratch.flutter.state.v1.corrupt_bak` before resetting; `QuotaExceededError` is caught and surfaced without crashing.

### D. Android Native Storage Channel (`dev.proofscratch/storage`)
- Active exclusively on Android: single method `getAppDataDir` returning Android's private `filesDir` path (`String?`), falling back cleanly in headless tests when no platform channel is bound. Windows, Linux, macOS, and iOS retain their existing pure-Dart directory paths (zero migration break, zero Swift boilerplate).

---

## 5. State Migration & Release Compatibility

1. **State Migration Parity:** Existing `schemaVersion: 2` files (`solvedKeys`, `proofs`, `sandboxMode`, `config`) and Web `proofscratch.flutter.state.v1` entries remain 100% readable with zero user progress loss, while legacy serialized `StepNode` payloads (`simple`/`term_tac`/`branch`/`nth_rewrite`) normalize automatically on load.
2. **Corrupt State Safety:** Any unreadable or malformed `state.json` is backed up to `state.json.corrupt.<timestamp>.bak` before starting fresh, surfacing a dismissible recovery banner to the user.

---

## 6. Alternatives Considered

1. **In-Place Patches on Monolithic `Main.lean` (1,603 LOC) vs. 3-Module Split (`Ast`, `Evaluator`, `Main`):**
   - *Rejected (Monolith):* Patching inside 1,603 lines leaves pack-specific NNG4 strings and operators tangled inside the generic evaluator. Conversely, splitting into 6 tiny 40-line files adds unnecessary module boilerplate. Three cohesive modules eliminate pack leakage with zero runtime overhead.
2. **Client-Side Browser Lean-WASM vs. Stateful Node + `proofscratch-engine` Bridge:**
   - *Rejected (Browser WASM):* Lean 4's compiler/elaborator runtime (`libleanshared` + `.olean` environment) has no official lightweight browser-WASM build and would require multi-hundred-MB downloads plus browser memory caps far exceeding mobile/laptop tab budgets. A persistent native Lean process delivers ~7 ms median evaluations on localhost, classroom LANs, and a 1 GB container.
3. **Single-Process Node Static+API Server (`POOL_SIZE=1`) vs. Separate Static CDN / `POOL_SIZE>=2` on 1 GB Fly VM:**
   - *Rejected (External CDN / Multi-Worker on 1 GB):* Offloading static assets to a separate CDN complicates single-command self-hosting (`docker run` / `start.ps1` / `fly deploy`) and fails air-gapped LAN setups; running `POOL_SIZE>=2` inside a 1 GB VM risks OOM from duplicate Lean RSS footprints. Keeping a single Lean worker (`POOL_SIZE=1`) with tuned heartbeats (`5M`), stripped debug `.symbols`, streaming `.wasm`, and a tiny `8 MiB` text gzip cache fits safely inside 1 GB RAM + 512 MB swap.
4. **`path_provider` Plugin or 3-Platform `MethodChannel` vs. Android-Only Zero-Plugin `MethodChannel`:**
   - *Rejected (`path_provider` / 3-Platform Channel):* Adding `path_provider` introduces Windows symlink build steps requiring Windows Developer Mode; adding iOS/macOS Swift channels duplicates paths that already work natively (`$HOME/Documents/.proofscratch` inside iOS's sandbox container; `$HOME/.proofscratch` on un-sandboxed macOS) and would orphan existing saves. Scoping the channel strictly to Android fixes Android's evictable `systemTemp` bug with zero plugins and zero Apple runner churn.
5. **Keep Default Google CDN CanvasKit vs. Self-Hosted Offline Web (`--no-web-resources-cdn`):**
   - *Rejected (Default CDN):* Flutter's default bootstrapper fetches `canvaskit.js`/WASM and fonts from `gstatic.com` without browser `<script integrity>` SRI, leaking player IPs and failing on offline/firewalled campus Wi-Fi. Self-hosting adds ~29 MB to the server build artifact (~7.3 MB single browser WASM download, cached via `ETag`/`304`) in exchange for 100% air-gapped reliability and zero runtime third-party requests.
6. **Rewrite Flutter State in Riverpod/Bloc vs. Pure-Dart Delegation Under `ChangeNotifier`:**
   - *Rejected (Framework Rewrite):* Replacing `ChangeNotifier` adds external dependencies and churns every widget for a 3-screen app. Extracting pure-Dart domain modules (`SafeTerm`, `TreeOps`, `ProofHistory`, `CampaignProgress`, `BugReportFormatter`) behind `ProofAppViewModel` removes god-class coupling cleanly.

---

## 7. Risks, Security, ToS & Resource Mitigations

| Risk / Failure Mode | Impact | Deterministic Mitigation |
| :--- | :--- | :--- |
| **Timeout -> `SIGKILL` DoS amplification (`POOL_SIZE=1`)** | Slow proof stalls/restarts sole worker for all users | Lower Lean's per-request heartbeat ceiling well below Node's 4 s timeout (verified across all 158 levels) so expensive proofs return deterministic Lean errors without killing the worker; add single-flight request coalescing in Remote Mode. |
| **Oversized NDJSON / deep AST / runaway stdout OOM** | Persistent worker desync or 1 GB VM OOM | Enforce 64 KiB stdin cap with bounded 128 KiB drain-or-exit framing in Lean and pre-write caps in clients; cumulative AST node counters during recursive parsing; active Lean recursion limit; 2 MiB raw-byte stdout line cap triggering clean kill/restart. |
| **Fly 1 GB VM memory & static asset skew** | OOM from caching 29 MB WASM or 1-hour client/server JS mismatch | Strip `.symbols`/`.map` in container builds; cap in-memory gzip cache to `8 MiB` for text assets `<= 4 MiB` (stream `.wasm` directly); serve unhashed JS/HTML/JSON with `Cache-Control: no-cache` + `ETag`/`304`. |
| **Proxy header spoofing & campus-Wi-Fi NAT contention** | Rate-limit bypass or classroom-wide `429` lockouts | Trust `Fly-Client-IP` only from loopback / Fly private ingress peers with validated IP literals; give LAN clients higher burst/concurrency headroom (`16` concurrent) paired with client-side single-flight coalescing; evict only idle rate buckets first. |
| **Supply-chain drift & unverified binary downloads** | Non-reproducible builds or compromised CI/Docker steps | Pin GitHub Actions to full 40-char commit SHAs; verify downloaded `elan` and Flutter archives against explicit SHA-256 checksums; enforce `app/pubspec.lock` in both CI and Docker; run dual-OS (`ubuntu-latest` + `windows-latest`) CI. |
| **Non-HTTPS LAN clipboard restrictions** | Copy buttons fail on `http://<wifi-ip>` origins | Catch clipboard errors gracefully and keep selectable text visible with an inline manual-copy hint. |
| **Apache-2.0 §4 & workstation path leaks** | Legal non-compliance or local path leakage on public GitHub | Ship root `NOTICE` attributing `NNG4` (Apache-2.0) and Lean 4, unified Apache-2.0 copyright headers, in-app `showLicensePage`, and an automated CI hygiene scanner blocking drive paths, personal user paths, `sorry` tactics, and unpinned installer URLs. |

---

## Detailed Implementation Plan

> **Zero-Decision Rule:** Every file path, symbol name, schema, constant, WCAG hex value, progressive rule list, and test case below is pre-determined and verified against the repository. Execute strictly inside the allowlist across 6 sequential, independently buildable phases.

### Target Scope & File Boundary (Strict Write Allowlist)

| Action | Repo-Relative File Path | Responsibility |
| :--- | :--- | :--- |
| **Delete** | `lean/ProofScratch/Levels.lean` | Remove orphaned v1 8-level duplicate |
| **Create** | `lean/ProofScratch/Engine/Ast.lean` | DoS limits, `reservedKeywords`, safe ident/binder checks (`<= 64` chars), cumulative-budget `SafeTerm`/`StepNode` parsers, `formatSafeTerm`, DTO structs & strict JSON encoders |
| **Create** | `lean/ProofScratch/Engine/Evaluator.lean` | Declarative `OperatorSpec` elaboration, pack-agnostic errors, tactic compiler, rollback tree evaluator, scoped `renameCasesSubgoal`, core-compilable Peek Lean emitter, live `maxRecDepth`/`maxHeartbeats` `Core.Context`, `addDecl`/`collectAxioms` gate |
| **Modify** | `lean/lakefile.toml` | Keep `supportInterpreter = true` (required by Lean 4 `enableInitializersExecution` + `importModules` for `Init`/`Std`/`Lean` native symbols); keep `ProofScratch` lib & `proofscratch-engine` exe |
| **Modify** | `lean/ProofScratch.lean` | Import `ProofScratch.Engine.Ast` and `ProofScratch.Engine.Evaluator` |
| **Modify** | `lean/ProofScratch/GameSchema.lean` | Add `OperatorNotation`, `OperatorSpec`, `GamePack.operatorSpecs`, `GamePack.hintObjectLabel`, `"operator"` category doc, and `validateAllPacks` |
| **Modify** | `lean/ProofScratch/Tactics.lean` | Retain `contrapose_imp`, `not_ne_iff`, `eq_symm_apply`, `ne_symm_apply` (zero Mathlib) |
| **Modify** | `lean/ProofScratch/Main.lean` | Thin entrypoint (~110 LOC): `allPacks`, startup `validateAllPacks`, bounded chunked `stdin` reader (64 KiB cap / 128 KiB drain-or-exit code `2`), `packsCache`, strict command dispatch (`ping`, `packs`, `eval`), `id`-preserving `catch` |
| **Modify** | `lean/ProofScratch/Packs/NNG4.lean` | Remove `succ_inj`/`succ_ne_zero` from `alg_4`/`alg_5` `allowedRules`; fix `amul_8` hint binder names (`d`/`d1`); reorder world declarations in source to match `nng4Pack.worlds`; add `operatorSpecs` & `hintObjectLabel` |
| **Modify** | `lean/ProofScratch/Packs/SetTheory.lean` | Register `compl_union`, `compl_inter`, `inter_union_distrib` in `setRules`; add `operatorSpecs` & `hintObjectLabel` |
| **Modify** | `lean/ProofScratch/Packs/Logic.lean` | Add `operatorSpecs := []` & `hintObjectLabel := "proposition"` |
| **Modify** | `lean/ProofScratch/Packs/LinAlg.lean` | Add `operatorSpecs` (unary/binary `-`, `+`, `•`, `applyMap`) & `hintObjectLabel`; fix `subspaces` L4 hint & `vector_spaces` L7 hint |
| **Modify** | `lean/ProofScratch/Packs/RealAnalysis.lean` | Replace `raBase` on 9 levels with exact enumerated progressive `allowedRules` lists & matching `unlockBanner`s; move `max`/`rhalf` out of `raRules` into `operatorSpecs` (eliminating duplicate chips); add `hintObjectLabel` |
| **Create** | `server/package.json` | Zero-dependency ESM package (`"type": "module"`, `"engines": { "node": ">=20.0.0" }`, scripts: `test`, `test:e2e`, `test:server`, `check:hygiene`) |
| **Modify** | `server/leanWorker.mjs` | Remove hardcoded workstation paths; read `lean/lean-toolchain` dynamically; allowlisted child env (prepending local `.lake` lib; adding `TOOLCHAIN_DIR/lib` to `LD_LIBRARY_PATH`/`DYLD_LIBRARY_PATH`); 2 MiB raw-byte stdout line cap; synchronous `this.reserved` load tracking; backoff-safe timeout restarts; explicit `LEAN_TIMEOUT` error code |
| **Modify** | `server/workerPool.mjs` | Synchronous slot reservation via `LeanWorker.reserved` eliminating microtask TOCTOU; validate `POOL_SIZE` (`1..16`); `Promise.allSettled` startup; restart any dead worker in `dispatchNext()` |
| **Modify** | `server/index.mjs` | Export `createProofScratchServer(options)` factory + safe CLI guard; bind immediately + async warm-up (`503` on `/api/health` while warming); strict `Content-Type` prefix check (`415`); Node 22 `!settled && !req.complete` `'close'` guard; full AST & length validation matching Lean; peer-scoped `TRUST_PROXY=fly` (`127.0.0.1`/`::1`/`fdaa::/16` + `net.isIP()`); bounded LAN limits; `504`/`503` status mapping; `8 MiB` text-only gzip cache + streaming `.wasm` + `stat`-first `assets/NOTICES` + `HEAD` zero-body + `.map`/`.symbols`/dotfile blocking + `Cache-Control: no-cache` on unhashed bundles + Flutter CSP + `Vary` on `200`/`304`; `closeIdleConnections()` shutdown |
| **Modify** | `server/test-e2e.mjs` | Keep 158-level kernel suite + add negative anti-cheat/DoS tests (`alg_4`/`alg_5`, `intro rfl`, ghost rules, `real_analysis` early-level lock, 64 KiB / >64 node limits) + **compile all 158/158 exported Peek Lean proofs** in one temp `.lean` file via `lean` |
| **Create** | `server/test-server.mjs` | `node --test` suite testing HTTP status matrix (`200/304/400/404/405/413/415/429/503/504`), `Fly-Client-IP` spoofing rejection, aborted POST `ipInFlight` cleanup, 2-worker concurrent burst + `maxPending` cap, text gzip cache + `HEAD` + `assets/NOTICES` + `.map`/`.symbols`/dotfile blocking + `Vary` headers, graceful shutdown |
| **Create** | `app/lib/core/app_config.dart` | Single source of truth: `kAppName`, `kLeanExpectedVersion` (`'4.33.1'`), `kDefaultToolchainDir` (`'leanprover--lean4---v4.33.1'`), `kLicenseName` (`'Apache-2.0'`), `kCopyrightHolder` (`'ProofScratch Contributors'`) |
| **Create** | `app/lib/domain/models/safe_term.dart` | `SafeTerm` sealed ADT (`SafeAtom`, `SafeApp`), strict lexer/parser (flattening `(f a) b` -> `SafeApp('f', [a, b])`, rejecting non-ident heads, `-a ^ 2` -> `-(a ^ 2)`, `applyMap`/`max`/`rhalf` operators, client-side depth/node/literal/ident limits, `isSafeUserBinder`), paren-aware `parseArgList`, `format()` |
| **Create** | `app/lib/domain/models/tree_ops.dart` | Pure immutable `TreeOps`: deterministic sequential UIDs (`'s_1'`, `'s_2'`, ...), dot-path keys (`"root"` / `"root.0"` / `"root.0.b0"`), index-safe `rewriteFocusAfterRemove`, `rewriteExpandedAfterMutation`, `findFirstUnsolvedBranch` |
| **Modify** | `app/lib/domain/models/step_node.dart` | Clean `StepNode` + `TacticKind` (remove visual `isFinishCap` from domain; `==`/`hashCode`, `clearRule`/`clearTarget`/`clearName`, canonical `op`/`nth_rewrite` normalization, null-returning safe `fromJson`, omit empty `'rule'` in `toJson`); re-export `safe_term.dart` & `tree_ops.dart` |
| **Modify** | `app/lib/domain/models/backend_config.dart` | Use `kDefaultToolchainDir` from `app_config.dart` instead of hardcoded literal |
| **Modify** | `app/lib/domain/models/game_models.dart` | Strict typed JSON helpers (zero unchecked `as` casts -> `FormatException`), add optional `StepSnap.comment`, use `kLeanExpectedVersion` |
| **Create** | `app/lib/domain/services/proof_history.dart` | Immutable bounded undo/redo stack (`maxHistory = 50`) |
| **Create** | `app/lib/domain/services/campaign_progress.dart` | Pure campaign unlock DAG evaluation (`isWorldUnlocked`, `isLevelUnlocked`, `totalSolvedCount`) |
| **Create** | `app/lib/domain/services/bug_report_formatter.dart` | Pure Markdown bug-report generator redacting local Windows/POSIX paths to `<local-path>` |
| **Modify** | `app/lib/data/services/storage_service.dart` | Define `StorageLoadResult(Map<String, dynamic> data, {bool recoveredFromCorruption = false})` and `Future<StorageLoadResult> loadState()` |
| **Modify** | `app/lib/data/services/storage_service_io.dart` | Android-only `MethodChannel('dev.proofscratch/storage')` (`getAppDataDir`, catching `MissingPluginException`), `@visibleForTesting Directory? directoryOverride`, atomic temp+flush+rename writes, corrupt JSON `.bak` preservation |
| **Modify** | `app/lib/data/services/storage_service_web.dart` | Return `StorageLoadResult`, back up corrupt JSON to `proofscratch.flutter.state.v1.corrupt_bak`, catch quota errors cleanly |
| **Modify** | `app/lib/data/services/local_lean_backend_io.dart` | Remove hardcoded drive paths; read `lean/lean-toolchain` dynamically; validate `toolchainName` against `..`/separators; async `.cache/tmp` creation at startup (not inside env builder); exponential backoff (`250ms * 2^n`, cap `5s`, circuit breaker after `5` crashes); synchronous coalescing before `await _ensureStarted()`; pre-write 64 KiB check; complete `_readyCompleter` on `dispose()` + await `exitCode.timeout(2s)`; raw-byte 2 MiB line-capped UTF-8-safe framing + `onError`; `@visibleForTesting` `executableOverride`/`argumentsOverride` seam |
| **Modify** | `app/lib/data/services/remote_http_backend.dart` | Cross-platform `http.ClientException`/`TimeoutException` (zero `dart:io`); strict `normalizeBaseUrl` (loopback/RFC-1918 default `http://`; public domain defaults `https://` and rejects explicit `http://` or non-http(s) schemes); retry `checkHealth` only on `503`/`502`/`504` or `http.ClientException`/`TimeoutException`; single-flight cancelable client per eval |
| **Modify** | `app/lib/data/repositories/proof_repository.dart` | Serialized async FIFO `_writeChain`; generation counter on `_rebuildBackend`; pass through `recoveredFromCorruption` notice; use `kLeanExpectedVersion` |
| **Modify** | `app/lib/ui/features/workspace/view_models/proof_app_view_model.dart` | Delegate history/campaign/bug-report to domain services; `_connectNonce` guard on `initialize`/`applyConfigAndConnect`; `_evalNonce` + 60 ms remote coalescing; clear stale snapshot on `moveBlock`; rewrite `_focusedStepKey` & `_expandedSolvedBranches` on mutations; persist *after* `_syncBranchArities`; expose `Future<void> disposeAsync()` & `storageCorruptionWarning` + `dismissStorageWarning()` |
| **Modify** | `app/lib/ui/core/theme.dart` | Verified WCAG AA `>= 4.5:1` palette (`motionFill: 0xFF1D5FD6`, `motionBorder: 0xFF1547A3`, `finishFill: 0xFF157330`, `finishBorder: 0xFF0E5422`, `orangeFill: 0xFFA64400`, `orangeBorder: 0xFF7D3300`, `controlFill: 0xFFF59E0B`, `controlBorder: 0xFFC27803`, `darkGoldInk: 0xFF3B1A00`, `darkPillScrim: Color(0x38000000)`); move `isFinishCapForKind(TacticKind)` here |
| **Modify** | `app/lib/ui/core/scratch_painter.dart` | Clamp narrow/short geometry (`w < 66` / `h < 16`) cleanly; batch `DotGridPainter` via `canvas.drawPoints` inside `RepaintBoundary`; add `Material(type: MaterialType.transparency)` inside `ScratchBlockFrame` |
| **Modify** | `app/lib/ui/core/goal_diff.dart` | Prefix/suffix trimming before bounded LCS DP; Unicode superscript/operator tokenization (`Aᶜ`, `ℝ`, `ℕ`, subscripts); emit amber `⌫` deletion marker segment when `previous != current` and zero tokens were added |
| **Create** | `app/lib/ui/features/workspace/views/shared_widgets.dart` | Shared `SectionHeader`, `ScratchChipButton` (`minHeight: 40`), `AssumptionPickerDialog`, `copyToClipboardWithFallback(context, text)` |
| **Modify** | `app/lib/ui/features/workspace/views/block_palette_widget.dart` | Derive groups from `TacticKind` + colors from `ScratchPalette.colorsForKind`; reuse `shared_widgets.dart`; move search reset out of `build()` into `didUpdateWidget`; empty-search feedback; occ selector `[0..4]` |
| **Modify** | `app/lib/ui/features/workspace/views/proof_stack_widget.dart` | Remove dead local `CallbackShortcuts`; keyboard-focusable `InkWell` + `Semantics` on blocks; add `siblingIndex`/`siblingCount` + `↑`/`↓` reorder on `_CBlockWidget`; paint error/selected border on C-block spine & foot; add `6px` top padding on solved branch header so `cHeader` bump is never clipped; inline `occ` picker (`[0..4]`) & `cases` target picker (`AssumptionPickerDialog`); read `StepSnap.comment` directly |
| **Modify** | `app/lib/ui/features/workspace/views/state_panel_widget.dart` | Move hint reset out of `build()`; balanced-paren top-level connective check for `canQuickIntro` (incl. `≠`) and `canQuickConstructor` (ignoring `∀ ... ,` and `→` heads); apply `vm.rewriteTarget`/`rewriteOcc` to assumption quick chips; make extra goals/objects/errors `SelectableText`; show evaluating indicator + Retry button |
| **Modify** | `app/lib/ui/features/workspace/views/term_input_dialog.dart` | Add `binderOnlyMode` (`isSafeUserBinder`) for `intro`; validate `_nameCtrl` (`have`) with `isSafeUserBinder` when non-empty; cursor-aware `_insertToken` without stray space before `)`; search `meta.label`; remove nested scroll trap |
| **Modify** | `app/lib/ui/features/workspace/views/setup_screen.dart` | Fix `<380px` overflows (`Flexible` in binary status row + compact `SegmentedButton` labels); sync controllers on external config change; make Auto-Detect overwrite all path fields cleanly; use dynamic `vm.health.leanVersion` & `%USERPROFILE%\.elan` placeholder; use `errorBg` on offline errors; clean copy |
| **Modify** | `app/lib/ui/features/workspace/views/level_studio_view.dart` | Host top-level `CallbackShortcuts` (`Ctrl/Cmd+Z`, `Ctrl/Cmd+Y`, `Ctrl/Cmd+Shift+Z`) on root `Focus`; auto-scroll active level tab; suppress false `"Block snapped"` SnackBar when Lean returns an error; `Semantics` on mobile status strip |
| **Modify** | `app/lib/ui/features/workspace/views/world_map_view.dart` | Fix `<380px` `_LevelPill` overflow (`Flexible` + ellipsis); add `Semantics` & tooltips |
| **Modify** | `app/lib/ui/features/workspace/views/game_hub_view.dart` | Fix hero WCAG AA contrast (`#FFFFFF` on dark scrim); `Semantics` & tooltips |
| **Modify** | `app/lib/ui/features/workspace/views/dialogs.dart` | Update `showCreditsDialog(context, {required packCount, required worldCount, required levelCount})` with Apache-2.0 summary, Lean FRO credit, and `showLicensePage` button; update `showBugReportDialog` with clear issue-filing instructions and `copyToClipboardWithFallback` |
| **Modify** | `app/lib/main.dart` | Fix AppBar pill WCAG AA contrast (`darkPillScrim`); render dismissible `MaterialBanner` when `vm.storageCorruptionWarning != null`; call `await vm.disposeAsync()` on exit; pass dynamic counts to `showCreditsDialog` |
| **Modify** | `app/android/app/src/main/kotlin/dev/proofscratch/proofscratch_app/MainActivity.kt` | Register `MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dev.proofscratch/storage")` handling `"getAppDataDir"` -> `filesDir.absolutePath` |
| **Modify** | `app/android/app/src/main/AndroidManifest.xml` | Document why `usesCleartextTraffic="true"` is retained for classroom LAN HTTP (public HTTPS enforced in `RemoteHttpBackend`) |
| **Modify** | `app/android/app/build.gradle.kts` | Remove stock `TODO`s; keep optional `key.properties` lookup falling back cleanly to `signingConfigs.getByName("debug")` |
| **Modify** | `app/ios/Runner/Info.plist` | Set `CFBundleName` to `ProofScratch` |
| **Modify** | `app/macos/Runner/Info.plist` | Set `CFBundleDisplayName` to `ProofScratch` |
| **Modify** | `app/macos/Runner/Configs/AppInfo.xcconfig` | Keep `PRODUCT_NAME = proofscratch_app` (preserving `project.pbxproj` `TEST_HOST` & `start.sh`); set `PRODUCT_COPYRIGHT = Copyright 2026 ProofScratch Contributors. Licensed under Apache-2.0.` |
| **Modify** | `app/macos/Runner/Base.lproj/MainMenu.xib` | Replace unreplaced `APP_NAME` template labels with `ProofScratch` |
| **Modify** | `app/windows/runner/Runner.rc` | Update `ProductName`/`FileDescription` to `ProofScratch` and `LegalCopyright` to `Copyright 2026 ProofScratch Contributors. Licensed under Apache-2.0.` |
| **Modify** | `app/web/manifest.json` | Set `name`/`short_name` to `ProofScratch`, accurate description, `#1D5FD6` theme color, `any` orientation |
| **Modify** | `app/web/index.html` | Uncomment mobile `viewport` meta tag; keep zero external CDN tags |
| **Modify** | `app/README.md` | Replace default Flutter boilerplate with concise client build/test instructions |
| **Modify** | `app/test/domain/step_node_test.dart` | Expand tests: `TacticKind`, curried `(f a) b` flattening & invalid head rejection, `-a^2` precedence, client-side limits, `isSafeUserBinder`, `StepNode` equality & null-safe `fromJson`, deterministic UIDs, index-safe `rewriteFocusAfterRemove` |
| **Create** | `app/test/core/goal_diff_test.dart` | Verify exact highlighted spans, amber `⌫` deletion marker on `add_zero`, Unicode `Aᶜ`/`ℝ`, and `>25000` prefix/suffix trim |
| **Create** | `app/test/data/storage_and_repo_test.dart` | Verify atomic temp+rename writes (`directoryOverride`), corrupt JSON `.bak` recovery + `recoveredFromCorruption`, concurrent `_persist()` queue ordering |
| **Create** | `app/test/data/local_lean_backend_test.dart` | Unit tests using `@visibleForTesting` `executableOverride` running a mock NDJSON script verifying framing, 2 MiB stdout cap, timeout + exponential backoff + 5-crash circuit breaker, coalescing, and clean `dispose()` during startup |
| **Modify** | `app/test/data/remote_http_backend_test.dart` | Test scheme policy (`http` loopback/LAN, `https` public, explicit `http://public` rejection), 503 retry vs 4xx non-retry, single-flight cancellation, malformed JSON rejection |
| **Create** | `app/test/ui/proof_app_view_model_test.dart` | Verify 50-step `ProofHistory` cap, `CampaignProgress` DAG gating, `BugReportFormatter` path redaction, `_evalNonce` stale dropping, `moveBlock`/`removeBlock` focus & expanded rewriting |
| **Modify** | `app/test/widget_test.dart` | Update `_MemoryStorage` to `StorageLoadResult`; add `addTearDown` resets; pump `SetupScreen` (`supportsLocal: true`) & Boss `WorldMapView` at `360x800`; test `TermInputDialog` (`intro`/`have`/`exact`/`+ arg`), `dialogs.dart`, UI-driven Undo/Redo/`Ctrl+Z`, Time-Travel, error banners, `storageCorruptionWarning` banner, and `Semantics` |
| **Create** | `scripts/check_hygiene.mjs` | Deterministic Node CI scanner using `git ls-files --cached --others --exclude-standard` blocking hardcoded drive paths, personal user paths, secrets, `sorry` tactics (comment/string-stripped in `lean/ProofScratch/`), `elan/master` in `Dockerfile`/`.github/`, and proprietary rights-reserved strings in `LICENSE`/source/manifests (excluding `docs/designs/` prose and scanner self-patterns) |
| **Modify** | `LICENSE` | Add `Copyright 2026 ProofScratch Contributors` Apache-2.0 notice |
| **Create** | `NOTICE` | Formal Apache-2.0 §4(b)–(d) attribution for `leanprover-community/NNG4` (Kevin Buzzard, Jon Eugster & contributors) and Lean 4 |
| **Modify** | `CREDITS.md` | Add repository links and license identifiers for all 5 games, `lean4game`, Lean 4, and Scratch 3.0 |
| **Create** | `CONTRIBUTING.md` | Prerequisites, running Lean/Node/Flutter/hygiene suites, adding levels/packs |
| **Create** | `SECURITY.md` | Sandbox guarantees (`0 sorry`, DoS bounds, closed AST), reporting vulnerabilities |
| **Create** | `CHANGELOG.md` | `v1.0.0` initial public release notes |
| **Modify** | `README.md` | Architecture Mermaid diagram, 10-second quickstart, measured benchmark table (collected live in Checkpoint 3 with CPU/OS/metrics), offline LAN notes, accurate Flutter `3.50.1` / Lean `4.33.1` pins, repo-relative issue link |
| **Modify** | `Dockerfile` | Stage 1: pinned `elan v4.5.0` release tarball with per-arch `ARG ELAN_SHA256_AMD64` & `ARG ELAN_SHA256_ARM64` (`sha256sum -c`); Stage 2 (`FROM --platform=$BUILDPLATFORM` for x86_64 Flutter SDK): `FLUTTER_VERSION=3.50.1` + `ARG FLUTTER_SHA256` (`sha256sum -c`), copy `app/pubspec.lock` (`--enforce-lockfile`), `--no-web-resources-cdn --suppress-analytics`, strip `*.map`/`*.symbols`/`.last_build_id`; Stage 3: include `/opt/lean-sysroot/lib`, selectively copy `server/{package.json,index.mjs,leanWorker.mjs,workerPool.mjs}`, copy `NOTICE`, add Node `HEALTHCHECK` (`interval=30s`, `timeout=5s`, `start-period=30s`) |
| **Modify** | `fly.toml` | Comment out colliding `app = "proofscratch"` (`# app = "your-proofscratch-app"`); keep `1gb`, `swap_size_mb = 512`, `POOL_SIZE = "1"`, `grace_period = "30s"` |
| **Modify** | `.dockerignore` | Ignore `app/android/`, `app/ios/`, `app/windows/`, `app/linux/`, `app/macos/`, `app/test/`, `app/.idea/`, `.github/`, `docs/`, `scripts/`, `start.*`, `fly.toml`, `server/test-*.mjs` |
| **Modify** | `.gitignore` | Add `.env*`, `*.pem`, `*.key`, `*.iml`, `.idea/`, `.vscode/`, `coverage/` |
| **Modify** | `.gitattributes` | Enforce LF on `*.sh`, `Dockerfile`, `*.yml`, `*.yaml`, `*.toml`, `*.json`, `*.md`, `*.lean`, `*.mjs`, `*.dart`; mark `*.png`, `*.ico`, `*.woff2`, `*.ttf`, `*.otf` binary |
| **Modify** | `start.ps1` | Remove hardcoded workstation paths; read `lean/lean-toolchain` dynamically; validate Node `>= 20` & `-Port 1..65535`; wrap `Push-Location` in `try/finally`; wrap native invocations (`lake`, `flutter`, `node`) with local `$ErrorActionPreference = 'Continue'` for Windows PowerShell 5.1 stderr safety; pass `--no-web-resources-cdn --suppress-analytics` |
| **Modify** | `start.sh` | Read `lean/lean-toolchain` dynamically; parse `--port=<n>` and validate `1..65535`; symlink-safe script dir; check `.app/Contents/MacOS` binary; pass `--no-web-resources-cdn --suppress-analytics`; respect existing `HOST` |
| **Modify** | `.github/workflows/ci.yml` | `permissions: contents: read`; full 40-char SHA-pinned actions (`actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683`, `actions/setup-node@49933ea5288caeca8642d1e84afbd3f7d6820020`, `actions/cache@0c45773b623bea8c8e75f6c82b208c3cf94d9d67`, `subosito/flutter-action@1a449444c387b1966244ae4d4f8c696479add0b2`); versioned `elan v4.5.0` archive (`.tar.gz` on Ubuntu, `.zip` on Windows) with SHA-256 verification; cache hash including `lean/ProofScratch.lean` & `lean/lake-manifest.json`; Ubuntu + Windows matrix running `lake build`, `npm --prefix server test`, `node scripts/check_hygiene.mjs`, and cross-platform Node HTTP smoke check; Flutter `3.50.1` job (`--enforce-lockfile`, `dart format --output=none --set-exit-if-changed`, `dart analyze`, `flutter test`, `flutter build web --release --no-web-resources-cdn --suppress-analytics`) |
| **Modify** | `.github/ISSUE_TEMPLATE/bug_report.md` | Align section headings (`## Environment`, `## Level & Progress`, `## Proof Blocks`, `## Lean Error / State`, `## Steps to Reproduce`) with `BugReportFormatter` |
| **Create** | `.github/PULL_REQUEST_TEMPLATE.md` | Verification checklist (Lean E2E + Peek compile, Node server tests, Flutter analyze/format/tests, hygiene scan) |

---

### Phased Execution Plan (6 Independently Buildable Phases)

#### Phase 1 — Lean 4.33.1 3-Module Engine, Soundness, Pack Fixes & 158/158 Compilable Peek Lean
1. **Delete `lean/ProofScratch/Levels.lean`** and keep `supportInterpreter = true` in `lean/lakefile.toml` (required by `enableInitializersExecution` / `importModules`).
2. **Update `lean/ProofScratch/GameSchema.lean`:**
   - Add:
     ```lean
     inductive OperatorNotation where
       | unaryPrefix | binaryInfix | fnApp
       deriving Repr, BEq

     structure OperatorSpec where
       symbol : String
       constName : Lean.Name
       arity : Nat
       notationKind : OperatorNotation
       deriving Repr
     ```
   - Add `operatorSpecs : List OperatorSpec := []` and `hintObjectLabel : String := "value"` to `GamePack`. Update `RuleMeta.category` doc comment to `-- "axiom" | "theorem" | "numeral" | "operator"`.
   - Add `def validateAllPacks (packs : List GamePack) : Except String Unit` verifying: (a) unique pack/world/level IDs, (b) every rule ID in every level's `allowedRules` exists in `pack.rules`, and (c) every world prerequisite in `world.requires` exists in `pack.worlds`.
3. **Exact `operatorSpecs` Table & Elaboration Mapping Across All 5 Packs (Disambiguated by `(symbol, args.length)`):**
   - **Exact Lean `Term` Elaboration by `notationKind`:**
     - `.binaryInfix` -> `` `(binop% $(mkIdent spec.constName) $l $r) `` (verified on Lean 4.33.1 for `HAdd.hAdd`, `HMul.hMul`, `HPow.hPow`, `HSub.hSub`, `SetGame.inter`, `SetGame.union`, and `LinAlg.VecSpace.smul` so polymorphic numerals synthesize cleanly).
     - `.unaryPrefix` -> `` `(unop% $(mkIdent spec.constName) $x) `` (specifically `- $x` for `Neg.neg`).
     - `.fnApp` -> `` `($(mkIdent spec.constName) $args...) ``.
   - **`nng4`** (`hintObjectLabel := "natural number (ℕ)"`):
     - `("succ", ``NNG.succ, 1, .fnApp)`, `("pred", ``NNG.pred, 1, .fnApp)`, `("is_zero", ``NNG.is_zero, 1, .fnApp)`, `("+", ``HAdd.hAdd, 2, .binaryInfix)`, `("*", ``HMul.hMul, 2, .binaryInfix)`, `("^", ``HPow.hPow, 2, .binaryInfix)`.
   - **`set_theory`** (`hintObjectLabel := "set"`):
     - `("∩", ``SetGame.inter, 2, .binaryInfix)`, `("∪", ``SetGame.union, 2, .binaryInfix)`.
   - **`logic`** (`hintObjectLabel := "proposition"`): `[]`.
   - **`linalg`** (`hintObjectLabel := "vector or scalar"`):
     - `("+", ``HAdd.hAdd, 2, .binaryInfix)`, `("-", ``Neg.neg, 1, .unaryPrefix)`, `("-", ``HSub.hSub, 2, .binaryInfix)`, `("•", ``LinAlg.VecSpace.smul, 2, .binaryInfix)`, `("applyMap", ``LinAlg.applyMap, 2, .fnApp)`.
   - **`real_analysis`** (`hintObjectLabel := "real number or index"`):
     - `("+", ``HAdd.hAdd, 2, .binaryInfix)`, `("-", ``Neg.neg, 1, .unaryPrefix)`, `("-", ``HSub.hSub, 2, .binaryInfix)`, `("max", ``Nat.max, 2, .fnApp)`, `("rhalf", ``RealAnal.rhalf, 1, .fnApp)`.
   - **Rule vs Operator Resolution:** `Engine/Evaluator.lean` resolves `SafeTerm.app` heads by first matching `(symbol, args.length)` against `pack.operatorSpecs` (pack-wide), then falling back to `LocalContext` identifiers and `lvl.allowedRules`.
4. **Create `lean/ProofScratch/Engine/Ast.lean`:**
   - Constants: `maxLineBytes := 65536`, `maxDrainBytes := 131072`, `maxUidLen := 64`, `maxIdentLen := 64`, `maxTotalNodes := 64`, `maxTreeDepth := 6`, `maxTermDepth := 5`, `maxTermNodes := 24`, `maxGoalExprSize := 4000`, `maxLocalCtxExprSize := 8000`, `maxProofExprSize := 100000`, `maxNumericLit := 50`, `maxOccIndex := 64`, `maxBranchesPerStep := 8`, `maxFormattedStrLen := 16384`.
   - Update `isSafeIdent` to allow `<= maxIdentLen` (`64`) characters; expand `reservedKeywords` to include `"rfl"`, `"admit"`, `"nomatch"`, `"nofun"`, `"opaque"`.
   - Implement `parseSafeTerm` and `parseStepNodeList` with `StateT Nat (Except String)` cumulative counters that abort immediately on exceeding `maxTermNodes` / `maxTotalNodes`; reject non-integer/negative `.num` values, non-array `args`/`branches`, and mistyped `op`/`rule`/`target`/`name`/`occ`/`rev`/`uid`.
   - In `formatSafeTerm`: add a `leanMode : Bool := false` flag; when `leanMode := true` (used for Peek Lean emission), emit `VecSpace.smul (a) (b)` for `"•"` so Peek Lean avoids core Lean's `HSMul.hSMul` vs `LinAlg.VecSpace.smul` notation ambiguity on `0 • v` / `c • 0`.
   - Move DTO structs (`ObjectItem`, `AssumptionItem {name, prop}`, `StateSnapshot`, `TreeError {stepKey, branchKey, stepIndex, friendly, leanMessage}`, `BranchState {branchKey, caseTag, label, initial, current, prevGoal?, solved, error?}`, `StepSnap {stepKey, stepIndex, leanLine, comment?, childBranchKeys, objects, assumptions, goals}`, `EvalResult`) and strict JSON encoders here—preserving all live keys (`initial`, `objects`, `assumptions`, `goals`, `leanSolved`, `leanTheoremHeader`, `leanProofLines`, `stepSnapshots`, `errors`, `branches`), adding `"openNamespaces"` to `GamePack` JSON, emitting `"comment"` on `StepSnap` ONLY when `some c` (omitted when `none`), and removing only unused duplicate keys (`snapshots`, top-level `error`).
5. **Create `lean/ProofScratch/Engine/Evaluator.lean`:**
   - Elaborate operators purely via `pack.operatorSpecs` using the exact `notationKind` rules above (zero hardcoded pack names).
   - Replace hardcoded NNG4 error copy with pack-agnostic phrasing (`"The rw block is not unlocked on this level."`, `"Reverse rewrite ← is not unlocked on this level."`, `"Rule arguments are not unlocked on this level."`, `"Assumption targeting ('at h') is not unlocked on this level."`, `s!"Pick a variable ({pack.hintObjectLabel}) to run induction on."`).
   - Gate `simp_add` on `allowedTactics.contains "simp_add"` AND `["add_assoc", "add_left_comm", "add_comm"].all lvl.allowedRules.contains`.
   - Fix `contrapose at h`: check if any other hypothesis in `lctx` depends on `h` (`lctx.any fun d => !d.isImplementationDetail && d.fvarId != hDecl.fvarId && d.type.containsFVar hDecl.fvarId`); if so, return `"Cannot apply contrapose at h because another assumption depends on it."`. Otherwise execute and emit exact core Lean 4.33.1 syntax:
     - Goal-only: `apply ProofScratch.contrapose_imp; try simp only [Classical.not_not]`
     - `at h`: `revert h; apply ProofScratch.contrapose_imp; try simp only [Classical.not_not]; intro h`
   - Fix `rw` Peek Lean: emit `rewrite [...]` (never `rw [...]`) whenever `rewrite` executes so trailing `rfl` compiles.
   - Fix single-subgoal `cases` Peek Lean: when `chosen.length >= 1` (`[n1, n2]` or `[n1]`), emit core Lean 4.33.1 `have ⟨n1, n2⟩ := <target>` (or `have ⟨n1⟩ := <target>`) and set `StepSnap.comment := some lbl0`; when `chosen.isEmpty` (0-subgoal `False`/`x ∈ ∅` or 0-field 1-subgoal `Eq`/`True`), emit `cases <target>` and set `StepSnap.comment := some lbl0`.
   - Scope `renameCasesSubgoal` to newly added `fvarId`s (diff `lctx` before/after `cases`); fix `pickFreshName` loop cap to `1024`; fix multi-goal + incomplete C-block guard (`if !branchSplitUnsolved.isEmpty` blocks trailing sibling steps regardless of `curGoals.isEmpty`).
   - Fix `makeCoreContext`: set `maxRecDepth := 512`, `maxHeartbeats := 5_000_000` directly on `Core.Context` struct fields, and `options |>.set \`maxHeartbeats (5000 : Nat)` (empirically verified passing all 158 levels including `20 + 20 = 40`, `add_sq`, and `mul_left_cancel`).
   - Fix `buildTheoremHeader`: walk `lvl.propName`'s `Expr` via **`Meta.forallBoundedTelescope goalType (some lvl.binderNames.length)`** (preserving inner `∀`/`→` goals for `intro` tactics!), emitting explicit `(x : T)` for `Sort`/regular binders and `[T]` for `BinderInfo.instImplicit` binders (ignoring leading `_` name filter for typeclass instances); format the theorem goal type with **`pp.numericTypes := true`** unconditionally so closed `NNG4` levels, non-closed `NNG4` power levels (`0 ^ succ m = 0`, `a ^ 2 = a * a`), and `LinAlg` `vector_spaces/{6,7}` (`(0 : ℝ) • v = (0 : V)`) compile cleanly under `import ProofScratch` + `open <pack.openNamespaces>`. Truncate formatted goal/assumption strings exceeding `maxFormattedStrLen` (`16,384` chars).
6. **Rewrite `lean/ProofScratch/Main.lean` (~110 LOC):**
   - Assemble `allPacks`, run `validateAllPacks allPacks` before emitting `{"type":"ready","leanVersion":"4.33.1"}` (exit `1` on error).
   - Implement chunked `stdin` reader enforcing `maxLineBytes := 65536` and `maxDrainBytes := 131072` (exit `2` on framing overflow).
   - Remove legacy `"levels"` command; require explicit string `packId`/`worldId`, int `levelId`, and array `steps` on `"eval"`; extract `"id"` before dispatch so `catch e` always preserves `id`.
7. **Fix Pack Bugs (`Packs/*.lean`):**
   - **`Packs/NNG4.lean`:** Define `private def alg45Base : List String := impDone.filter (fun r => r != "succ_inj" && r != "succ_ne_zero")`; set `alg_4.allowedRules := alg45Base ++ ["pred_succ"]` and `alg_5.allowedRules := alg45Base ++ ["is_zero_zero", "is_zero_succ"]`; fix `amul_8` hint to reference `d`/`d1`; align world definitions in source with `nng4Pack.worlds` order.
   - **`Packs/SetTheory.lean`:** Add `compl_union`, `compl_inter`, `inter_union_distrib` to `setRules`.
   - **`Packs/RealAnalysis.lean`:** Remove `max` and `rhalf` from `raRules` (now resolved via `operatorSpecs`), and assign exact progressive `allowedRules` + aligned `unlockBanner`s:
     - `sequences/1`: `["rsub_self", "rabs_zero"]` — `"Unlocked: ε-N workflow (intro ε, intro hε, use N, intro n, intro hn)"`
     - `sequences/2`: `["rsub_self", "rabs_zero", "nat_le_succ_of_le"]` — `"Unlocked: nat_le_succ_of_le & unpacking ∃ N with flat cases"`
     - `sequences/3`: `["rsub_self", "rabs_zero", "nat_le_succ_of_le", "rsub_add_cancel_eq"]` — `"Unlocked: rsub_add_cancel_eq"`
     - `sequences/4`: `["rsub_self", "rabs_zero", "nat_le_succ_of_le", "rsub_add_cancel_eq", "rneg_sub_neg", "rabs_neg"]` — `"Unlocked: rneg_sub_neg & rabs_neg"`
     - `sequences/5`: `["rsub_self", "rabs_zero", "nat_le_succ_of_le", "rsub_add_cancel_eq", "rneg_sub_neg", "rabs_neg", "rsub_zero"]` — `"Unlocked: rsub_zero"`
     - `limit_laws/1`: `["rhalf_pos", "rhalf_add_half"]` — `"Unlocked: rhalf_pos & rhalf_add_half"`
     - `limit_laws/2`: `["rle_refl", "rle_trans", "rlt_of_le_of_lt", "radd_le_add", "radd_lt_add", "rabs_add_le", "rsub_add_sub", "rhalf_pos", "rhalf_add_half", "nat_le_max_left", "nat_le_max_right", "nat_le_trans"]` — `"Unlocked: rsub_add_sub, rabs_add_le, radd_lt_add & max bounds"`
     - `limit_laws/3`: `limit_laws/2 ++ ["rabs_le_of_squeeze"]` — `"Unlocked: rabs_le_of_squeeze"`
     - `limit_laws/4`: `limit_laws/3 ++ ["rabs_sub_comm", "rsub_tri_eq", "req_of_forall_abs_sub_lt"]` — `"Unlocked: req_of_forall_abs_sub_lt, rabs_sub_comm & rsub_tri_eq"`
   - **`Packs/LinAlg.lean` & `Packs/Logic.lean`:** Populate `operatorSpecs` and `hintObjectLabel`; fix `subspaces/4` hint (`"Branch 1 (0 ∈ S) / Branch 2 (closed under +)"`) and clarify `vector_spaces/7` hint.
8. **Phase 1 Gate:** `lake build` exits `0` (`0` warnings); `node server/test-e2e.mjs` passes all 158 levels.

#### Phase 2 — Node 22 Server, `WorkerPool` TOCTOU Fix, Text Gzip Cache & Full Server Test Suite
1. **Create `server/package.json`** (`"type": "module"`, `"engines": { "node": ">=20.0.0" }`, zero dependencies, scripts `test`, `test:e2e`, `test:server`, `check:hygiene`).
2. **Harden `server/leanWorker.mjs`:**
   - Remove hardcoded workstation drive paths; default Windows `ELAN_HOME` to `process.env.ELAN_HOME || path.join(process.env.USERPROFILE || '', '.elan')` and POSIX to `process.env.ELAN_HOME || path.join(process.env.HOME || '/root', '.elan')`.
   - Resolve toolchain directory by: `process.env.LEAN_SYSROOT || process.env.PROOFSCRATCH_LEAN_TOOLCHAIN || path.join(ELAN_HOME, 'toolchains', normalizeToolchainFile('lean/lean-toolchain'))`.
   - Build allowlisted child env (no `...process.env`): `PATH`/`Path`, `ELAN_HOME`, `LEAN_SYSROOT`, `LEAN_PATH` (always prepending `lean/.lake/build/lib/lean` ahead of `TOOLCHAIN_LIB` and optional `process.env.LEAN_PATH`), `TEMP`/`TMP`/`TMPDIR`, `LD_LIBRARY_PATH`/`DYLD_LIBRARY_PATH` (both `TOOLCHAIN_DIR/lib/lean` and `TOOLCHAIN_DIR/lib`), plus Windows `SYSTEMROOT`/`COMSPEC`.
   - Replace `readline` with a chunked UTF-8 byte-capped line parser (`MAX_STDOUT_LINE_BYTES = 2 * 1024 * 1024`); overflow kills/restarts the worker and fails the in-flight request cleanly.
   - Add synchronous `this.reserved = 0` counter: `send()` increments `this.reserved += 1` synchronously *before* `await this.ensureStarted()` and decrements it inside `try/finally` once pushed to `this.queue`; `isIdle()` checks `this.reserved === 0 && !this.inFlight && this.queue.length === 0`; `getLoad()` returns `this.reserved + (this.inFlight ? 1 : 0) + this.queue.length`.
   - Tag timeout errors with `err.code = 'LEAN_TIMEOUT'` and restart via `scheduleRestart()` (respecting backoff, without double-incrementing `consecutiveFailures`).
3. **Harden `server/workerPool.mjs`:**
   - Parse `POOL_SIZE` safely (`Number.isInteger(n) && n >= 1 ? Math.min(n, 16) : 1`).
   - Start workers with `Promise.allSettled` (succeed if `>= 1` worker is ready); in `dispatchNext()`, restart any dead worker if zero idle workers exist; enforce `maxPending` using synchronous `totalPending()`.
4. **Harden `server/index.mjs`:**
   - Export `createProofScratchServer({ host, port, pool, poolSize, trustProxy, distDir, isProd } = {})` returning `{ server, pool, start(), close() }`, with safe CLI guard `if (process.argv[1] && import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href)`.
   - `start()` binds `server.listen()` immediately while launching `pool.start().then(() => getPacksCached())` in the background; `GET /api/health` returns `503` (`{ok: false, warming: true, uptimeMs, serveStatic, pool}`) until `readyWorkers > 0 && cachedPacks != null`, then `200` (`{ok: true, warming: false, uptimeMs, serveStatic, pool}`).
   - Strict `POST /api/eval`: require media type prefix `application/json` (`415`); guard `req.on('close')` with `if (!settled && !req.complete)` and reject cleanly so `finally` always decrements `ipInFlight`; send `Connection: close` on `413`; reject empty bodies, missing/invalid `packId`/`worldId` (no `'nng4'`/`'tutorial'` defaults), non-integer `levelId` (`typeof !== 'number' || !Number.isInteger`), non-array `steps`, string fields `> 64` chars (`rule`, `target`, `name`, `op`, `uid`), non-boolean `rev`, non-integer or out-of-range (`< 0 || > 50`) numeric literals, and depth/node limits matching Lean (`64`/`6`/`5`/`24`/`8`/`64`).
   - Peer-scoped proxy trust: `TRUST_PROXY === 'fly'` reads `Fly-Client-IP` (validated with `net.isIP(ip) !== 0`) **only** when `req.socket.remoteAddress` is loopback (`127.0.0.1`/`::1`), Fly 6PN (`fdaa::/16`), or Fly's internal IPv4 Machine bridge (`172.16.0.0/12`). `TRUST_PROXY === '1'` trusts `X-Forwarded-For` only from loopback peers. LAN mode (`HOST === '0.0.0.0' && !TRUST_PROXY`) enforces `RATE_BURST_LAN = 120`, `RATE_REFILL_LAN = 6.0`, `MAX_CONCURRENT_LAN = 16` on RFC-1918 clients; public clients get `RATE_BURST = 60`, `RATE_REFILL_PER_SEC = 3.0`, `MAX_CONCURRENT_PER_IP = 8`; loopback is rate-exempt. Evict idle buckets (`> 5m`) before LRU eviction when `ipBuckets.size >= 10000`. Map `LEAN_TIMEOUT` to HTTP `504` (`1` rate token, not `5`) and pool errors to `503`. Return JSON `404` for unknown `/api/*` routes and `405` for wrong methods on `/api/*`.
   - Static asset serving: block any path segment starting with `.` (`rel.split('/').some(s => s.startsWith('.'))`) or ending in `.map`/`.symbols` (`404`); check `stat(targetFile)` *before* SPA fallback so extensionless `assets/NOTICES` serves directly; skip body read/gzip on `HEAD`; cache gzipped buffers ONLY for compressible text extensions (`.html`, `.js`, `.mjs`, `.css`, `.json`, `.svg`) `<= 4 MiB` up to an `8 MiB` total LRU cap (streaming `.wasm` directly with `ETag`/`304`); set `Cache-Control: no-cache` on unhashed assets and emit `Vary: Origin, Accept-Encoding` + `Cache-Control` on both `200` and `304`; emit CSP `default-src 'self'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; font-src 'self' data:; worker-src 'self' blob:; connect-src 'self'; object-src 'none'; base-uri 'self'; frame-ancestors 'none'` and `Permissions-Policy: camera=(), microphone=(), geolocation=()`.
   - Graceful shutdown calls `server.close()` + `server.closeIdleConnections?.()`, waiting up to 5 s before `server.closeAllConnections?.()`.
5. **Expand `server/test-e2e.mjs` & Create `server/test-server.mjs`:**
   - `test-e2e.mjs`: Add anti-cheat & DoS negative checks (`alg_4`, `alg_5`, `intro rfl`, `real_analysis/sequences/1` rejecting late rule, `set_theory/demorgan/2` accepting `compl_union`, 64 KiB / >64-node rejections) AND write all **158/158** exported Peek Lean proofs into a temp `.lean` file (each wrapped in `section Peek_i\nopen <ns>\n<header>\n<lines>\nend Peek_i`) and verify `lean` exits `0`!
   - `test-server.mjs`: Comprehensive `node --test` suite verifying every HTTP status code, `Fly-Client-IP` spoofing rejection, aborted POST `ipInFlight` release, 2-worker concurrent burst distribution & `maxPending` enforcement, gzip cache + `HEAD` + `assets/NOTICES` + `.map`/`.symbols`/dotfile blocking + `Vary` on `304`, and graceful shutdown.
6. **Phase 2 Gate:** `npm --prefix server test` passes 100%.

#### Phase 3 — Flutter Domain, Atomic Storage (+ Android Channel), Backends & Controller Decomposition
1. **Create `app/lib/core/app_config.dart`** (`kAppName`, `kLeanExpectedVersion`, `kDefaultToolchainDir`, `kLicenseName`, `kCopyrightHolder`) and update `backend_config.dart`, `game_models.dart`, `proof_repository.dart`, `local_lean_backend_io.dart`, `proof_app_view_model.dart`, `setup_screen.dart`, `game_hub_view.dart` to reference it.
2. **Split `step_node.dart` into `safe_term.dart`, `tree_ops.dart`, and `step_node.dart`:**
   - `safe_term.dart`: Flatten curried `(f a) b` -> `SafeApp('f', [a, b])` when inner head is a safe identifier; `SafeTerm.parse` throws `FormatException` on invalid tokens or non-identifier heads (`(a + b) c`, `(0) 1`), while `TreeOps.parseSimpleExpr` / `parseArgList` catch `FormatException` and return `null` (preserving existing test & dialog contracts); fix unary `-` vs `^` precedence (`-a ^ 2` -> `-(a ^ 2)`); include `applyMap`, `max`, `rhalf` in `_isOperator`; enforce `maxTermDepth = 5`, `maxTermNodes = 24`, `maxNumericLit = 50`, `maxIdentLen = 64`; export `isSafeUserBinder(String)` matching Lean's exact `reservedKeywords` and char rules.
   - `tree_ops.dart`: Deterministic monotonic `_uidSeq` (`'s_1'`, `'s_2'`, ...); dot-path keys (`"root"`, `"root.0"`, `"root.0.b0"`); fix `rewriteFocusAfterRemove` to decrement sibling step indices when an earlier sibling is deleted; add `Set<String> rewriteExpandedAfterMutation(Set<String> expanded, String branchKey, {int? insertedAt, int? removedAt, int? movedFrom, int? movedTo})` keeping `_expandedSolvedBranches` consistent across insert, remove, and move.
   - `step_node.dart`: Remove `isFinishCap` from `TacticKind`; add `==`/`hashCode`, `clearRule`/`clearTarget`/`clearName` in `copyWith`; normalize legacy `{kind: 'simple'|'term_tac'|'branch', op: X}` -> `kind = X` and `{kind: 'nth_rewrite'}` -> `kind = 'rw'` inside null-returning safe `StepNode.fromJson` (skipping malformed persisted nodes without crashing boot); omit empty `'rule'` in `toJson`; re-export `safe_term.dart` & `tree_ops.dart`.
3. **Harden `game_models.dart`:** Replace all unchecked `as` casts with typed helpers throwing `FormatException`; parse optional `String? comment` on `StepSnap` (`json['comment'] as String?` type-checked) and `List<String> openNamespaces` on `GamePack`.
4. **Extract Domain Services (`proof_history.dart`, `campaign_progress.dart`, `bug_report_formatter.dart`):**
   - `BugReportFormatter.format(...)`: redact `[A-Za-z]:\\[^\s"'`]+` and `/(Users|home)/[^\s"'`]+` to `<local-path>`, emitting markdown matching `.github/ISSUE_TEMPLATE/bug_report.md` headings.
5. **Atomic Durable Storage + Android-Only Native Channel:**
   - `MainActivity.kt`: Override `configureFlutterEngine` registering `MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dev.proofscratch/storage")` handling `"getAppDataDir"` -> `result.success(filesDir.absolutePath)`.
   - `storage_service.dart`: Define `class StorageLoadResult { const StorageLoadResult(this.data, {this.recoveredFromCorruption = false}); ... }`.
   - `storage_service_io.dart`: Accept `@visibleForTesting Directory? directoryOverride`; on Android (when no override), invoke `dev.proofscratch/storage` `getAppDataDir` (catching `MissingPluginException` cleanly); write `state.json.tmp.<pid>.<seq>`, flush (`flush: true`), and `rename` over `state.json`; on corrupt JSON, rename to `state.json.corrupt.<ms>.bak` and return `StorageLoadResult({}, recoveredFromCorruption: true)`.
   - `storage_service_web.dart`: Return `StorageLoadResult`; back up corrupt JSON under `proofscratch.flutter.state.v1.corrupt_bak`; catch `QuotaExceededError` cleanly.
   - `proof_repository.dart`: Serialize `_persist()` via chained `Future<void> _writeChain`; guard `_rebuildBackend()` with `_backendGen` counter; expose `bool get recoveredFromCorruption`.
6. **Harden `local_lean_backend_io.dart` & `remote_http_backend.dart`:**
   - `local_lean_backend_io.dart`: Remove hardcoded workstation paths; read `lean/lean-toolchain` dynamically; validate `toolchainName` against `..`/`/`/`\`; create `.cache/tmp` asynchronously in `_ensureStarted()` (not synchronously inside `_buildLeanProcessEnv`); in `_send()`, push and coalesce queued **`eval`-only** requests synchronously *before* `await _ensureStarted()` (completing any superseded queued `eval` future with `_SupersededEvalException`, leaving `ping`/`packs` uncoalesced); enforce 64 KiB pre-write JSON check; exponential backoff (`250ms * 2^n`, cap `5s`, circuit breaker after 5 consecutive failures); complete `_readyCompleter` with `StateError('Disposed')` in `_killProcess()` and await `proc.exitCode.timeout(const Duration(seconds: 2))` in `dispose()`; replace `LineSplitter` with raw-byte 2 MiB capped line accumulator using `utf8.decode(bytes, allowMalformed: true)` + `onError` handlers; add `@visibleForTesting` `String? executableOverride` and `List<String>? argumentsOverride` constructor params (when `executableOverride != null`, `_start()` launches it directly and falls back to `Directory.current.path` if `leanProjectDir` is empty).
   - `remote_http_backend.dart`: Zero `dart:io` imports (use `http.ClientException` & `TimeoutException`); `normalizeBaseUrl` parses with `Uri.tryParse`, defaults loopback/RFC-1918 hosts to `http://`, defaults public domains to `https://`, and rejects explicit `http://` on public non-LAN hosts or non-`http`/`https` schemes with `FormatException`; retry `checkHealth` once only on `502`/`503`/`504` or `http.ClientException`/`TimeoutException`; add optional `http.Client Function()? evalClientFactory` (defaulting to `http.Client.new` when no shared test `client` is injected, closing the per-eval client on supersede while keeping injected `MockClient` testable via `evalClientFactory`).
7. **Refactor `proof_app_view_model.dart`:** Delegate history/campaign/bug-report; update `generateLeanFileText()` to prepend `import ProofScratch` + `open <activePack.openNamespaces>` above `leanTheoremHeader` + `leanProofLines`; guard `initialize()`/`applyConfigAndConnect()` with `_connectNonce`; add 60 ms single-flight coalescing timer for Remote Mode evals alongside `_evalNonce`; invalidate stale `activeSnapshot` on `moveBlock()`; rewrite `_focusedStepKey` & `_expandedSolvedBranches` in `removeBlock()`/`moveBlock()`; persist proof *after* `_syncBranchArities()` (and also in `catch` if `_steps` changed); add `Future<void> disposeAsync()` awaiting `_repo.dispose()`; expose `storageCorruptionWarning` + `dismissStorageWarning()`.
8. **Phase 3 Gate:** `dart analyze` exits `0` (`0` warnings/errors).

#### Phase 4 — Flutter UI Hardening, WCAG AA Accessibility, `goal_diff` & Platform Hygiene
1. **`theme.dart` & `scratch_painter.dart`:**
   - Update `ScratchPalette`: `motionFill: 0xFF1D5FD6`, `motionBorder: 0xFF1547A3`, `finishFill: 0xFF157330`, `finishBorder: 0xFF0E5422`, `orangeFill: 0xFFA64400`, `orangeBorder: 0xFF7D3300`, `controlFill: 0xFFF59E0B`, `controlBorder: 0xFFC27803`, `darkGoldInk: 0xFF3B1A00`, `darkPillScrim: Color(0x38000000)` (keeping `assumptionFill`, `purpleFill`, `logicFill`, `cyanFill`, all `>= 4.5:1`). Add `static bool isFinishCapForKind(TacticKind kind)`.
   - Clamp `ScratchBlockPainter` paths when `w < 66` or `h < 16` to rounded rects; batch `DotGridPainter` via `canvas.drawPoints(PointMode.points, ...)` inside `RepaintBoundary`; wrap `ScratchBlockFrame` child in `Material(type: MaterialType.transparency)`.
2. **`goal_diff.dart`:**
   - Trim common prefix/suffix tokens before bounded LCS DP (guarding `remA.length * remB.length > 25000`); tokenize `Aᶜ`, `ℝ`, `ℕ`, subscripts `₀-₉`, and operators cleanly.
   - When `previous != current` and zero tokens in `current` are marked added (pure simplification/deletion such as `add_zero`), emit a single amber-highlighted `DiffSegment('⌫', changed: true, isDeletionMarker: true)` at the deletion site between the common prefix and suffix.
3. **Create `shared_widgets.dart` & Harden Views:**
   - `shared_widgets.dart`: `SectionHeader`, `ScratchChipButton` (`minHeight: 40`), `AssumptionPickerDialog`, and `copyToClipboardWithFallback(context, text)` (shows manual-copy SnackBar on clipboard error).
   - `block_palette_widget.dart`: Derive groups from `TacticKind` + colors from `ScratchPalette.colorsForKind`; move search reset to `didUpdateWidget`; render `"No matching theorems"` empty state; occ picker `[0, 1, 2, 3, 4]`.
   - `level_studio_view.dart` & `proof_stack_widget.dart`: Host `CallbackShortcuts` (`Ctrl/Cmd+Z`, `Ctrl/Cmd+Y`, `Ctrl/Cmd+Shift+Z`) on `LevelStudioView` root `Focus`; make canvas blocks keyboard-focusable (`InkWell` + `Semantics(button: true, label: ...)`); add `siblingIndex`/`siblingCount` + `↑`/`↓` reorder on `_CBlockWidget`; paint error/selected border on C-block spine and foot; pad solved branch header by `6px` so `cHeader` bump is never clipped; add inline `occ` dialog (`[0, 1, 2, 3, 4]`) and inline `cases`/`induction` target picker (`AssumptionPickerDialog`); read `StepSnap.comment`; auto-scroll active level tab; suppress `"Block snapped"` SnackBar when Lean returns an error.
   - `state_panel_widget.dart`: Move hint reset to `didUpdateWidget`; write balanced-paren top-level connective helpers for `canQuickIntro` (`→`, `∀`, `⊆`, leading `¬`, top-level `≠`) and `canQuickConstructor` (top-level `∧`/`↔` ONLY when goal does NOT start with `∀` and has no top-level `→`); apply `vm.rewriteTarget`/`rewriteOcc` to assumption quick chips; make extra goals/objects/errors `SelectableText`; show evaluating progress indicator + Retry button on error.
   - `term_input_dialog.dart`: Add `binderOnlyMode` (`isSafeUserBinder`) for `intro`; validate `_nameCtrl` (`have`) with `isSafeUserBinder` when non-empty; insert chips at `TextSelection` cursor without stray space before `)`; filter by `meta.label` too; remove nested `SingleChildScrollView`.
   - `setup_screen.dart`, `world_map_view.dart`, `game_hub_view.dart`, `dialogs.dart`, `main.dart`: Wrap binary status row and `_LevelPill` text in `Flexible` (and tighten `SegmentedButton` labels for `360px`); sync `SetupScreen` controllers on config change + let Auto-Detect overwrite all path fields + use dynamic `vm.health.leanVersion` & `%USERPROFILE%\.elan` placeholder + `errorBg` on offline errors + remove casual copy; fix hero & AppBar pill WCAG AA contrast; update `showCreditsDialog(context, {required packCount, required worldCount, required levelCount})` with Apache-2.0 summary, Lean FRO credit, and `showLicensePage` button; wire `storageCorruptionWarning` `MaterialBanner` and `disposeAsync()` in `main.dart`.
4. **Platform Hygiene:** Update `AndroidManifest.xml`, `build.gradle.kts`, `ios/Runner/Info.plist`, `macos/Runner/Info.plist`, `macos/Runner/Configs/AppInfo.xcconfig`, `macos/Runner/Base.lproj/MainMenu.xib`, `windows/runner/Runner.rc`, `web/manifest.json`, `web/index.html`, `app/README.md`.
5. **Phase 4 Gate:** `dart format --output=none --set-exit-if-changed lib test`, `dart analyze` (`0` warnings/errors), and offline Web + Windows release builds exit `0`.

#### Phase 5 — Expanded Flutter Unit & Widget Test Suite
Implement all 7 test files in the allowlist (`step_node_test.dart`, `goal_diff_test.dart`, `storage_and_repo_test.dart`, `local_lean_backend_test.dart`, `remote_http_backend_test.dart`, `proof_app_view_model_test.dart`, `widget_test.dart` — updating `_FakeBackend`'s `StepSnap` fixture to use `comment: 'unpack (c, hc)'` and `_MemoryStorage` to `StorageLoadResult`) with strict `addTearDown` cleanup, `360x800` local-Setup and Boss-WorldMap zero-overflow tests, UI-driven `TermInputDialog`/`dialogs.dart`/`Ctrl+Z`/Time-Travel/banner tests, and `Semantics` verification.
- **Phase 5 Gate:** `flutter test` exits `0` with 100% pass rate.

#### Phase 6 — Supply-Chain Pinning, Dual-OS CI, Docker/Fly Hardening, OSS Legal/Docs & Leak Scanner
1. Create `scripts/check_hygiene.mjs` scanning `git ls-files --cached --others --exclude-standard` (excluding `scripts/check_hygiene.mjs` self-patterns and `docs/designs/` prose examples), stripping Lean comments/strings before checking `\bsorry\b` in `lean/ProofScratch/`, scoping `elan/master` checks to `Dockerfile`/`.github/`, and failing on drive-letter paths, personal user paths, secrets, and proprietary rights-reserved strings in `LICENSE`/source/manifests.
2. Update `LICENSE`, create `NOTICE`, update `CREDITS.md`, create `CONTRIBUTING.md`, `SECURITY.md`, `CHANGELOG.md`, `.github/PULL_REQUEST_TEMPLATE.md`, align `.github/ISSUE_TEMPLATE/bug_report.md`, and rewrite `README.md` with Mermaid architecture diagram, 10-second quickstart, live-measured benchmark table (hardware/OS/avg ms per proof/full 158-level suite time collected during Phase 2), offline LAN instructions, accurate SDK pins, and repo-relative issue link.
3. Harden `Dockerfile` (Stage 1: per-arch `ARG ELAN_SHA256_AMD64` & `ARG ELAN_SHA256_ARM64` verified with `sha256sum -c`; Stage 2: `FROM --platform=linux/amd64` with `FLUTTER_VERSION=3.50.1` + `ARG FLUTTER_SHA256` verified via `sha256sum -c`, copying `app/pubspec.lock`, `--enforce-lockfile`, `--no-web-resources-cdn --suppress-analytics`, stripping `*.map`/`*.symbols`/`.last_build_id`; Stage 3: `/opt/lean-sysroot/lib`, selective `server/` copy, `NOTICE`, Node `HEALTHCHECK`), `fly.toml`, `.dockerignore`, `.gitignore`, `.gitattributes`, `start.ps1` (PS 5.1 local `$ErrorActionPreference = 'Continue'` around native binaries), `start.sh`, and `.github/workflows/ci.yml` (full 40-char SHA-pinned actions, Ubuntu + Windows matrix with Windows `elan` `.zip` + cross-platform Node HTTP smoke test, hygiene gate, Flutter `3.50.1`).
4. **Phase 6 Gate:** `node scripts/check_hygiene.mjs` exits `0`; full Lean + Node + Flutter test & release build matrix exits `0`.

---

### Stack-Native Verification Matrix

| Layer | Command | Passing Criterion |
| :--- | :--- | :--- |
| **Lean 4.33.1** | `lake build` (in `lean/`) | Exit `0`, `0` warnings, `0` errors, `0` `sorry` |
| **Lean 158-Level E2E + 158/158 Peek Compile** | `node server/test-e2e.mjs` | `158/158` `kernelVerified: true`, `sorryCount: 0`, negative anti-cheat/DoS tests pass, all `158/158` exported Peek Lean proofs compile under `lean` (`exit 0`) |
| **Node Server & Pool** | `node --test server/test-server.mjs` | 100% pass across HTTP status matrix (`200/304/400/404/405/413/415/429/503/504`), proxy spoof, aborted POST cleanup, 2-worker burst & queue cap, text gzip cache + `HEAD` + `assets/NOTICES` + `.map`/`.symbols`/dotfile blocking |
| **Flutter Format & Lint** | `dart format --output=none --set-exit-if-changed lib test` & `dart analyze` (in `app/`) | Exit `0`, `0` errors, `0` warnings |
| **Flutter Unit & Widget** | `flutter test` (in `app/`) | 100% pass across all 7 test suites (incl. `360x800` local Setup + Boss WorldMap + `Semantics` + `LocalLeanBackend` mock worker) |
| **Offline Web & Desktop Build** | `flutter build web --release --no-web-resources-cdn --suppress-analytics` & `flutter build windows --release --suppress-analytics` | Exit `0`; built `app/build/web` contains zero `gstatic.com` runtime URLs |
| **Hygiene & Leak Gate** | `node scripts/check_hygiene.mjs` | Exit `0`, `0` leaks, `0` unpinned `elan/master` refs, `0` `sorry` tactics |
