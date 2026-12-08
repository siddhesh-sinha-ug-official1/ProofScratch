# Changelog

All notable changes to ProofScratch are documented in this file.

## [1.3.1] - 2026-12-08

### Fixed

- **Docker CI Build:** Copied `lean/ProofScratchConsistency.lean` into Stage 1 of `Dockerfile` so `lake build` compiles all default targets cleanly, and parameterized `FLUTTER_BUILD_PLATFORM` to eliminate the BuildKit platform warning.
- **Windows Installer Release Asset:** Fixed the artifact upload path in `.github/workflows/release.yml` so `proofscratch-windows-x64-setup.exe` is uploaded, checksummed in `SHA256SUMS.txt`, and published alongside the portable archives on GitHub Releases.
- **Bundled Font License Registration:** Declared `assets/fonts/DEJAVU_LICENSE.txt` in `app/pubspec.yaml`, registered it with Flutter's `LicenseRegistry` (`View Licenses`), and verified its presence in offline Web CI builds.
- **License & Attribution Audit:** Corrected upstream SPDX license labels (`djvelleman/STG4` and `leanprover-community/lean4game` as `GPL-3.0`, `ZRTMRH/LinearAlgebraGame` and `Trequetrum/lean4game-logic` as `MIT`), expanded per-game/per-world author credits and clean-room provenance notes, and added an explicit Scratch Foundation trademark non-affiliation notice across `CREDITS.md`, `NOTICE`, Lean pack headers, and the in-app Credits dialog.

## [1.3.0] - 2026-12-08

### Added

- **Windows One-Click Installer:** Added Inno Setup 6 installer packaging (`scripts/windows_installer.iss`, `scripts/build_windows_installer.ps1`, and `.github/workflows/release.yml`) producing `proofscratch-windows-x64-setup.exe` with per-user install and in-place upgrades that preserve saved progress.
- **In-App Update Checker:** Added **More (⋮) -> Check for Updates** (`UpdateChecker`) to check GitHub Releases on demand and surface direct installer download links when new levels or versions are published.

### Changed

- **Linear Algebra Level 3 (`linalg/linear_maps/3`):** Replaced a duplicate `linmap_zero` level with **Kernel Closed Under Negation** (`inKer f v → inKer f (-v)`), exercising `inKer_iff` and `linmap_neg`.
- **Compile-Time Consistency Split:** Moved the `LinAlg` (`Int`) and `RealAnalysis` (`Dyadic`) consistency witnesses into a dedicated `ProofScratchConsistency` Lake library so `lake build` verifies them at compile time without loading them into the runtime proof environment.
- **Simplified Node Bridge:** Switched static web asset serving to on-the-fly streaming gzip with weak `ETag` validation and removed unused telemetry plumbing.
- **UI Cleanup:** Consolidated the **Bug Report** action into the **More (⋮)** menu.
- **Documentation & E2E Hardening:** Rewrote project documentation for accuracy and readability, added E2E regression tests for closed bypasses and binder shadowing, ensured worker shutdown in `finally`, and replaced fixed-sleep crash-recovery checks with readiness polling.

### Fixed

- **Algorithm World Level 5 Rule Isolation:** Removed `zero_ne_succ` from `nng4/algorithm/5` allowed rules so the level requires the intended `is_zero` proof.
- **Binder Shadowing in Peek Lean:** Qualified constants in generated Peek Lean output when a user introduces a local variable with the same name as a pack operator or rule (for example, `intro rhalf`).

## [1.2.0] - 2026-12-08

### Added

- **5 Math Games (25 Worlds, 158 Levels):** Natural Number Game 4 (78 levels), Set Theory Game (24 levels), A Lean Intro to Logic (20 levels), Linear Algebra Game (22 levels), and Real Analysis Game (14 levels), all verified live by Lean `4.33.1` with zero Mathlib and zero `sorry`.
- **Visual Block Proof Studio (Flutter `3.50.1`):** Interlocking linear and C-block workspace with drag-and-drop and 1-tap snapping, live goal diffs, step-cursor replay from cached snapshots, 50-step Undo/Redo, bundled DejaVu Unicode math fonts, and local progress persistence across Web, Desktop, and Android.
- **Standalone Desktop Bundles:** Direct NDJSON IPC to `proofscratch-engine` with bundled `Init`-only Lean sysroots for Windows and Linux releases (no `elan` or Node.js required).
- **Zero-Dependency Node 22 Server:** Pooled Lean workers, bounded JSON AST validation, IPv6 `/64` rate limiting and concurrency caps, pre-compressed `/api/packs` with `ETag`, offline Flutter Web serving (`--no-web-resources-cdn`), and multi-stage non-root Docker / Fly.io support.
- **Project-Compilable Peek Lean Export:** Live Lean 4 code view (`import ProofScratch`) verified across all 158 levels in CI alongside automated Lean, Node, Flutter, and repository hygiene checks.
