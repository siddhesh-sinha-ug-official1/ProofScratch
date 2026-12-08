# Changelog

All notable changes to **ProofScratch** will be documented in this file.

## [1.1.0] - 2026-12-08

### Added
- **True Scratch Drag-and-Drop (`Draggable` / `DragTarget`):** Drag tactic and rewrite blocks straight from the Block Tray onto any insertion slot or C-block mouth, and drag existing blocks by their grip handle to reorder within or across branches — alongside 1-tap snapping and `↑`/`↓` keyboard controls.
- **Bundled Offline Unicode Math Fonts & Vector Iconography:** Bundled `DejaVuSans` and `DejaVuSansMono` (100% verified coverage of all Lean 4 math/logic glyphs `⊢`, `ℕ`, `ℝ`, `→`, `←`, `∀`, `∃`, `∪`, `∩`, `⌫`, `★`, `✓`) under `app/assets/fonts/` and replaced decorative OS emojis with Material vector icons for zero-CSP-error, zero-tofu rendering offline.
- **Server Observability & Modular Bridge:** Split `server/index.mjs` into cohesive zero-dependency modules (`validation.mjs`, `rateLimit.mjs`, `staticAssets.mjs`, `metrics.mjs`), added rolling latency (`p50`/`p95`/`p99`) and eval/rate-limit telemetry at `GET /api/metrics`, and added optional structured JSON request logging (`LOG_JSON=1`).
- **Docker Smoke CI & Cross-Platform Release Pipeline:** Added a live multi-stage container build + `/api/health`/`/api/eval` smoke job in `.github/workflows/ci.yml` and a tag-triggered desktop release workflow in `.github/workflows/release.yml`.
- **Formal Consistency Witnesses:** Added zero-`sorry` kernel-verified satisfiability models (`linAlg_nontrivial_consistent` on `Int` with `1 ≠ 0`, `realField_consistent` on `Unit`) and transparent pedagogical scope docs in `LinAlg.lean` and `RealAnalysis.lean`.
- **Post-Release Architecture Documentation:** Added concise, present-tense [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) with system diagrams, protocol contracts, and Architecture Decision Records.

### Fixed
- **CI Workflow Action Pins:** Replaced an invalid `actions/cache` SHA and bumped `actions/checkout` / `actions/setup-node` to Node-24-ready verified 40-char commit SHAs with Windows grandchild cleanup in live smoke tests.
- **Server `/api/health` Recovery Bug:** Fixed `ReferenceError: packsInFlight is not defined` (should be `packsPromise`) on post-warm-failure health recovery, preserved actionable `504` timeout messages in production, and mapped internal Lean errors to HTTP `500`.
- **Flutter 3.50.1 Strict Analysis (`--fatal-infos`):** Migrated `package:flutter/material.dart` imports to official `package:material_ui/material_ui.dart` (`0` errors, `0` warnings, `0` infos).
- **Live Studio UX:** Added a pinned Current Goal bar at tablet widths (`680–1019px`), hid misleading snap slots below unfinished C-blocks, widened block delete/move touch targets to `32×32`, tightened the desktop canvas toolbar into a single row, and hardened `ProofRepository._writeChain` against write errors.
- **Repository & License Hygiene:** Restored canonical verbatim Apache-2.0 text in `LICENSE` for SPDX detection, removed hardcoded workstation strings from `scripts/check_hygiene.mjs`, and removed pack-specific `VecSpace.smul` hardcoding from `Engine/Ast.lean`.

## [1.0.0] - 2026-12-08

### Added
- **5 Kernel-Verified Lean 4.33.1 Math Games (25 Worlds · 158 Levels):** Natural Number Game 4 (78), Set Theory Game (24), A Lean Intro to Logic (20), Linear Algebra Game (22), and Real Analysis Game (14) — zero Mathlib, zero `sorry`.
- **Modular 3-Module Lean Engine (`Engine/Ast.lean`, `Engine/Evaluator.lean`, `Main.lean`):** Declarative per-pack `OperatorSpec` elaboration, live `maxRecDepth`/`maxHeartbeats` enforcement, `Lean.addDecl` + `Lean.collectAxioms` soundness gate, and 158/158 standalone-compilable Peek Lean output.
- **Zero-Dependency Node 22 Server (`server/`):** Synchronous-reservation `WorkerPool`, peer-scoped `TRUST_PROXY=fly` rate limiting, bounded text-only gzip caching, offline Flutter Web serving with CSP, and full HTTP/pool + 158-level E2E + Peek compile test suites.
- **Cross-Platform Flutter 3.50.1 Client (`app/`):** Scratch 3.0 interlocking block canvas, 0 ms Step-Cursor Time-Travel, LCS Goal Diff with pure-simplification `⌫` markers, 50-step Undo/Redo (`Ctrl/Cmd+Z`, `Ctrl/Cmd+Y`), atomic disk persistence with `.bak` corruption recovery, Android `MethodChannel` storage, WCAG AA accessible palette, and 7 comprehensive unit/widget test suites.
- **Supply-Chain & Release Hardening:** SHA-256 verified `elan v4.5.0` and Flutter `3.50.1` archives in Docker/CI, full 40-char SHA-pinned GitHub Actions (Ubuntu + Windows matrix), offline Web/Windows release builds, and automated hygiene/leak CI scanning (`scripts/check_hygiene.mjs`).
