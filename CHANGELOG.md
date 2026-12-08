# Changelog

All notable changes to **ProofScratch** will be documented in this file.

## [1.0.0] - 2026-12-08

### Added
- **5 Kernel-Verified Lean 4.33.1 Math Games (25 Worlds · 158 Levels):** Natural Number Game 4 (78), Set Theory Game (24), A Lean Intro to Logic (20), Linear Algebra Game (22), and Real Analysis Game (14) — zero Mathlib, zero `sorry`.
- **Modular 3-Module Lean Engine (`Engine/Ast.lean`, `Engine/Evaluator.lean`, `Main.lean`):** Declarative per-pack `OperatorSpec` elaboration, live `maxRecDepth`/`maxHeartbeats` enforcement, `Lean.addDecl` + `Lean.collectAxioms` soundness gate, and 158/158 standalone-compilable Peek Lean output.
- **Zero-Dependency Node 22 Server (`server/`):** Synchronous-reservation `WorkerPool`, peer-scoped `TRUST_PROXY=fly` rate limiting, bounded text-only gzip caching, offline Flutter Web serving with CSP, and full HTTP/pool + 158-level E2E + Peek compile test suites.
- **Cross-Platform Flutter 3.50.1 Client (`app/`):** Scratch 3.0 interlocking block canvas, 0 ms Step-Cursor Time-Travel, LCS Goal Diff with pure-simplification `⌫` markers, 50-step Undo/Redo (`Ctrl/Cmd+Z`, `Ctrl/Cmd+Y`), atomic disk persistence with `.bak` corruption recovery, Android `MethodChannel` storage, WCAG AA accessible palette, and 7 comprehensive unit/widget test suites.
- **Supply-Chain & Release Hardening:** SHA-256 verified `elan v4.5.0` and Flutter `3.50.1` archives in Docker/CI, full 40-char SHA-pinned GitHub Actions (Ubuntu + Windows matrix), offline Web/Windows release builds, and automated hygiene/leak CI scanning (`scripts/check_hygiene.mjs`).
