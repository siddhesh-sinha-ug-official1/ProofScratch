# Changelog

All notable changes to **ProofScratch** will be documented in this file.

## [1.2.0] - 2026-12-08

### Added

- **Non-Trivial Dyadic Consistency Model (`RealAnalysis.lean`):** Replaced the degenerate `Unit` model (`rlt := False`) with a zero-`sorry`, zero-Mathlib quotient construction of dyadic rationals (`m / 2^k`) proving `realField_nontrivial_consistent` (`0 < 1`).
- **Standalone Bundled Lean 4.33.1 Desktop Sysroot (`Init`-Only):** Decoupled `GameSchema.lean` and `ProofScratch.lean` from `Lean.*`/`Std.*` so the runtime proof environment depends only on `Init`, trimming the Windows x64 standalone sysroot to `553.6 MB` uncompressed (`167.2 MB` zipped). Updated `local_lean_backend_io.dart` (`_discoverBundledSysrootDir`), `ProofRepository`, `.github/workflows/release.yml` (with clean-environment zero-`elan` smoke tests and non-flat `proofscratch-windows-x64/` ZIP layout), and `Dockerfile` (read-only root-owned `/app` and `/opt/lean-sysroot`).
- **Expanded Automated Test Coverage:** Added server regression tests (`server/test-server.mjs` — `8/8`) for IPv6 `/64` bucketing, pool-scaled public concurrency, 15-token timeout penalties, depth-6 AST parity, client-abort lease retention + queue cancellation, `/api/metrics` auth (`403`/`401`/`200` + spoofed-header rejection), `/api/health` PID omission, pre-gzipped `/api/packs` (`304`), `HEAD` gzip parity, and static `Cache-Control`, plus Flutter unit/widget tests (`app/test/` — `47/47`) for bundled sysroot discovery, multi-step cold-start health retries, segmented direction toggle, solved-state collapse, scoped `AppBar` rebuild isolation, and narrow tablet layout overflow checks.

### Changed

- **Modular Flutter Architecture & Scoped Rebuilds:** Extracted `BranchAritySync` into `lib/domain/services/`, split `block_palette_widget.dart` and `state_panel_widget.dart` into focused submodules, and added granular `ValueListenable` slices (`screenListenable`, `storageWarningListenable`, `chromeListenable`) on `ProofAppViewModel` so workspace edits do not rebuild `Scaffold` or `AppBar`.
- **Monorepo Version & Runtime Alignment:** Unified package versions across `lean/lakefile.toml` (`1.2.0`), `server/package.json` (`1.2.0`, `engines.node >= 22.0.0`), and `app/pubspec.yaml` (`1.2.0+3`), and aligned `start.ps1` / `start.sh` to check Node `>= 22`.
- **Documentation & Architecture Overhaul:** Updated `README.md`, `docs/ARCHITECTURE.md` (with `POST /api/eval` sequence diagram, trust-boundary split, and Known Limitations), and `SECURITY.md` following a 5-reviewer EGM audit.

### Fixed

- **Server & Lean Engine Hardening:**
  - Normalized non-loopback IPv6 addresses to `/64` prefixes (`bucketKeyForIp`) and fixed fail-open missing-socket IP fallback in `server/rateLimit.mjs`.
  - Fixed client-abort concurrency slot bypass in `server/index.mjs` by holding concurrency leases until `pool.send()` settles while cancelling queued requests via `AbortSignal` (`ABORT_ERR` in `workerPool.mjs`).
  - Pre-serialized, pre-gzipped, `ETag`-validated, and rate-limited `GET/HEAD /api/packs` in `server/index.mjs`.
  - Separated client-triggered eval timeouts and stdout overflows (immediate respawn) from crash-loop exponential backoff (`leanWorker.mjs`), and added `maxResponseBytes = 1 MiB` + `TreeError` truncation + expanded Lean keyword / Greek-punctuation binder filtering in `Engine/Ast.lean`.
  - Added cold-path gzip promise deduplication (`inFlightGzip`), `HEAD` gzip parity, `8 MiB` max text-cache file limit, and `no-cache` + `ETag` on unhashed `.wasm` (with `public, max-age=86400` on fonts/icons) in `staticAssets.mjs`.
  - Gated `GET/HEAD /api/metrics` to direct unforwarded loopback peers by default (blocking `Fly-Client-IP`/`X-Forwarded-For` header spoofing) or constant-time `METRICS_TOKEN` Bearer auth, omitted raw worker OS PIDs from `/api/health`, restricted CORS `Allow-Methods`/`Allow-Headers` to allowed origins and `OPTIONS`, and narrowed `.github/workflows/release.yml` `contents: write` exclusively to `publish-release`.
- **Studio UI Polish & Scroll Ergonomics:**
  - Replaced raw colliding `⌫` glyph spans in `goal_diff.dart` with a padded inline badge (`WidgetSpan` + tooltip).
  - Replaced cramped direction chips in `palette_rewrite_section.dart` with a full-width non-wrapping `SegmentedButton<bool>`, and set `affinity: Axis.horizontal` on palette `Draggable` tiles so vertical scrolling in the Block Tray is never hijacked.
  - Collapsed redundant empty goal/object/assumption/hint cards in `state_panel_widget.dart` once a level is solved (showing a compact Time-Travel hint instead).

## [1.1.0] - 2026-12-08

### Added

- **Scratch Drag-and-Drop (`Draggable` / `DragTarget`):** Drag tactic and rewrite blocks straight from the Block Tray onto any insertion slot or C-block mouth, and drag existing blocks by their grip handle to reorder within or across branches — alongside 1-tap snapping and on-block `↑`/`↓` reorder buttons.
- **Bundled Offline Unicode Math Fonts & Vector Iconography:** Bundled `DejaVuSans` and `DejaVuSansMono` under `app/assets/fonts/` and replaced decorative OS emojis with Material vector icons for zero-CSP-error, zero-tofu rendering offline.
- **Server Observability & Modular Bridge:** Split `server/index.mjs` into cohesive zero-dependency modules (`validation.mjs`, `rateLimit.mjs`, `staticAssets.mjs`, `metrics.mjs`), added rolling latency (`p50`/`p95`/`p99`) and eval/rate-limit telemetry at `GET /api/metrics`, and added optional structured JSON request logging (`LOG_JSON=1`).
- **Docker Smoke CI & Cross-Platform Release Pipeline:** Added a live multi-stage container build + `/api/health`/`/api/eval` smoke job in `.github/workflows/ci.yml` and a tag-triggered desktop release workflow in `.github/workflows/release.yml`.
- **Formal Consistency Witnesses:** Added zero-`sorry` kernel-verified satisfiability models (`linAlg_nontrivial_consistent` on `Int`, initial `realField_consistent`) and transparent pedagogical scope docs in `LinAlg.lean` and `RealAnalysis.lean`.
- **Post-Release Architecture Documentation:** Added [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) with system diagrams, protocol contracts, and Architecture Decision Records.

### Fixed

- **CI Workflow Action Pins:** Replaced an invalid `actions/cache` SHA and bumped `actions/checkout` / `actions/setup-node` to verified 40-char commit SHAs with Windows grandchild cleanup in live smoke tests.
- **Server `/api/health` Recovery Bug:** Fixed `ReferenceError: packsInFlight is not defined` (should be `packsPromise`) on post-warm-failure health recovery, preserved actionable `504` timeout messages in production, and mapped internal Lean errors to HTTP `500`.
- **Flutter 3.50.1 Analysis (`--fatal-infos`):** Migrated `package:flutter/material.dart` imports to official `package:material_ui/material_ui.dart` (`0` errors, `0` warnings, `0` infos).
- **Live Studio UX:** Added a pinned Current Goal bar at tablet widths (`680–1019px`), hid misleading snap slots below unfinished C-blocks, widened block delete/move touch targets to `32×32`, tightened the desktop canvas toolbar into a single row, and hardened `ProofRepository._writeChain` against write errors.
- **Repository & License Hygiene:** Restored canonical verbatim Apache-2.0 text in `LICENSE` for SPDX detection, removed hardcoded workstation strings from `scripts/check_hygiene.mjs`, and removed pack-specific `VecSpace.smul` hardcoding from `Engine/Ast.lean`.

## [1.0.0] - 2026-12-08

### Added

- **5 Kernel-Verified Lean 4.33.1 Math Games (25 Worlds · 158 Levels):** Natural Number Game 4 (78), Set Theory Game (24), A Lean Intro to Logic (20), Linear Algebra Game (22), and Real Analysis Game (14) — zero Mathlib, zero `sorry`.
- **Modular 3-Module Lean Engine (`Engine/Ast.lean`, `Engine/Evaluator.lean`, `Main.lean`):** Declarative per-pack `OperatorSpec` elaboration, live `maxRecDepth`/`maxHeartbeats` enforcement, `Lean.addDecl` + `Lean.collectAxioms` soundness gate, and 158/158 project-compilable Peek Lean output.
- **Zero-Dependency Node 22 Server (`server/`):** Synchronous-reservation `WorkerPool`, peer-scoped `TRUST_PROXY=fly` rate limiting, bounded text-only gzip caching, offline Flutter Web serving with CSP, and full HTTP/pool + 158-level E2E + Peek compile test suites.
- **Cross-Platform Flutter 3.50.1 Client (`app/`):** Scratch 3.0 interlocking block canvas, step-cursor time-travel from cached snapshots, LCS Goal Diff with pure-simplification `⌫` markers, 50-step Undo/Redo (`Ctrl+Z`/`Cmd+Z`, `Ctrl+Y`/`Ctrl+Shift+Z`/`Cmd+Shift+Z`), atomic disk persistence with `.bak` corruption recovery, Android `MethodChannel` storage, WCAG AA accessible palette, and 7 unit/widget test suites.
- **Supply-Chain & Release Hardening:** SHA-256 verified `elan v4.5.0` archives in Docker/CI, SHA-256 verified Flutter `3.50.1` archive in `Dockerfile` (with commit-SHA-pinned `subosito/flutter-action` in CI/Release), full 40-char SHA-pinned GitHub Actions (Ubuntu + Windows matrix), offline Web/Windows release builds, and automated hygiene/leak CI scanning (`scripts/check_hygiene.mjs`).
