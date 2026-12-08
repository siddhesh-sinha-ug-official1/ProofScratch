# 🧩 ProofScratch

**Snap Scratch blocks. Prove real theorems in Lean 4.**

ProofScratch turns formal theorem proving into an interlocking Scratch 3.0 block game — backed by a real, zero-`sorry`, **Lean 4.33.1 kernel** across **5 complete math games, 25 worlds, and 158 levels**, built as a **cross-platform Flutter 3.50.1 app** (Windows, macOS, Linux, Web, Android, iOS) with zero Mathlib download and zero npm dependencies.

---

## Architecture

```mermaid
flowchart LR
    UI["Flutter 3.50.1 Client\n(Desktop · Web · Mobile)"]
    Local["LocalLeanBackend\n(Direct NDJSON IPC,\nzero Node.js on Desktop)"]
    HTTP["RemoteHttpBackend\n(HTTPS public / HTTP LAN)"]
    Server["Node 22 Zero-Dep Server\n(WorkerPool · Rate Limits ·\nOffline Web Bundle + CSP)"]
    Lean["proofscratch-engine\n(Lean 4.33.1 Kernel:\nAst → Evaluator →\naddDecl + collectAxioms)"]

    UI -->|"Desktop Mode"| Local
    UI -->|"Web / LAN / Cloud Mode"| HTTP
    Local -->|"Bounded NDJSON (64 KiB)"| Lean
    HTTP -->|"POST /api/eval"| Server
    Server -->|"Pooled NDJSON"| Lean
```

- **Strict Closed AST (`SafeTerm` / `StepNode`):** Clients submit bounded JSON trees over 18 allowlisted tactics and per-level unlocked theorems/operators — never arbitrary Lean text.
- **Genuine Kernel Soundness:** Every solved level is checked via `Lean.addDecl` + `Lean.collectAxioms` (`sorryCount == 0`, zero custom axioms) with live `maxRecDepth = 512` and `maxHeartbeats = 5,000,000` DoS bounds.
- **158/158 Compilable Peek Lean:** Every level's generated **Peek Lean** output compiles cleanly as a standalone Lean 4.33.1 theorem (`import ProofScratch`).

---

## Included Games (5 Games · 25 Worlds · 158 Kernel-Verified Levels)

| Game | Worlds | Levels | Highlights |
| :--- | :---: | :---: | :--- |
| 🔢 **Natural Number Game 4** | 9 | 78 | Full Peano progression: Tutorial, Addition, Multiplication, Power, Implication, Algorithm, Adv. Addition, `≤` World, Adv. Multiplication |
| ⭕ **Set Theory Game** | 5 | 24 | Subset, Complement, Intersection, Union, De Morgan's Laws & Distributivity |
| ⚡ **A Lean Intro to Logic** | 4 | 20 | Implication (`→`), Conjunction (`∧`), Disjunction (`∨`), Negation (`¬`) & Classical Logic |
| 📐 **Linear Algebra Game** | 4 | 22 | Vector Spaces (`0 • v = 0`), Subspaces, Linear Maps & Kernels, Inner Products & Pythagoras |
| 📈 **Real Analysis Game** | 3 | 14 | Ordered Fields & `|x|`, `ε-N` Convergence, Sum Law, Squeeze Theorem & Uniqueness of Limits |

### Key Features
- **True Interlocking Scratch 3.0 Blocks:** Gold hat blocks, blue/teal `rw` blocks (with inline `→/←` flip, `+ arg`, `#occ`, `at h`), emerald Finish caps, amber/purple/orange **C-shaped branching blocks** (`induction`, `cases`, `constructor`) with auto-folding solved branches, **0 ms Step-Cursor Time-Travel**, LCS Goal Diff with pure-simplification `⌫` markers, and 50-step **Undo / Redo** (`Ctrl/Cmd+Z`, `Ctrl/Cmd+Y`).
- **Atomic Local Persistence:** Saves progress and drafts atomically (`temp + flush + rename`) with automatic `.bak` corruption recovery and an Android-native `MethodChannel` storage directory.
- **100% Offline-Capable Web Bundle:** Compiled with `--no-web-resources-cdn` (zero external `gstatic.com` or font CDN requests) and served with strict Content Security Policy headers.
- **WCAG AA Accessible UI:** Every block category and banner meets `>= 4.5:1` contrast with keyboard-focusable blocks and `Semantics` labels.

---

## Measured Performance (Live Suite Benchmarks)

Measured locally on **12th Gen Intel Core i5-12450HX (12 logical cores) · Windows 11 · Lean 4.33.1 · Node 26**:

| Benchmark | Result |
| :--- | :--- |
| **Lean Engine Cold Build (`lake build`)** | 34 jobs, `0` warnings, `0` errors (zero Mathlib) |
| **All 158 Levels Kernel E2E (`node server/test-e2e.mjs`)** | **158/158 passed** · `7.2 ms` avg / level · `74 ms` max · `1,130 ms` total |
| **Standalone Peek Lean Compilation (All 158 Theorems)** | **158/158 compiled** in `2,494 ms` (`lean` exit `0`) |
| **Node Server & Pool Suite (`node --test server/test-server.mjs`)** | **4/4 passed** in `1.4 s` |
| **Flutter Unit & Widget Suite (`flutter test`)** | **44/44 passed** across 7 test suites in `~5 s` |
| **Offline Web & Windows Release Builds** | Web (`--no-web-resources-cdn`): `21.3 s` · Windows x64: `23.0 s` |

---

## 10-Second Quick Start

### Prerequisites
- **Lean 4.33.1:** Install [`elan`](https://github.com/leanprover/elan/releases) (`v4.5.0` or newer), then run:
  ```bash
  elan toolchain install leanprover/lean4:v4.33.1
  ```
- **Flutter `3.50.1`** (Dart `3.14.0`) — [Flutter install guide](https://docs.flutter.dev/get-started/install)
- **Node.js `>= 20`** *(only required for Web / LAN Server mode; Desktop mode runs Lean directly without Node.js)*

### Choose Your Mode

| Scenario | Command (Windows PowerShell) | Command (macOS / Linux) |
| :--- | :--- | :--- |
| **Native Desktop App (offline, zero Node.js)** | `powershell -ExecutionPolicy Bypass -File .\start.ps1 -Desktop` | `./start.sh --desktop` |
| **Local Web App (`http://127.0.0.1:4317`)** | `powershell -ExecutionPolicy Bypass -File .\start.ps1` | `./start.sh` |
| **Offline Classroom / Study-Group LAN Host** | `powershell -ExecutionPolicy Bypass -File .\start.ps1 -Lan` | `./start.sh --lan` |
| **Force Rebuild after `git pull`** | Add `-Rebuild` | Add `--rebuild` |

> **Offline LAN Hosting Notes:** Running with `-Lan` / `--lan` binds `0.0.0.0:4317` (override with `-Port` / `--port=<N>`) and prints your Wi-Fi LAN IP URL. Students on phones, tablets, or laptops open `http://<host-lan-ip>:4317` in any browser with **zero installs** and **zero internet access** required (no CDN assets). Public non-LAN servers must use `https://`.

### Docker / Fly.io Deployment

```bash
docker build -t proofscratch .
docker run -p 8080:8080 proofscratch

# Fly.io (uncomment and customize `app = "..."` in fly.toml first)
fly launch --copy-config
fly deploy
```

---

## Verification & Test Suites

```bash
# 1. Build the Lean 4.33.1 proof engine (0 warnings, 0 errors)
cd lean && lake build

# 2. Run Node server unit tests + 158-level Lean E2E + 158/158 Peek Lean compile
npm --prefix server test

# 3. Verify Flutter formatting, strict analysis, tests, and offline Web build
cd app
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
dart analyze
flutter test
flutter build web --release --no-web-resources-cdn --suppress-analytics

# 4. Run repository hygiene & leak scanner
node scripts/check_hygiene.mjs
```

---

## Reporting Bugs & Contributing

- Enable **Sandbox (Unlock All)** on the Game Hub to jump directly to any world or Boss level.
- Click the in-app **Bug** button to copy a path-redacted Markdown diagnostic bundle matching [`.github/ISSUE_TEMPLATE/bug_report.md`](.github/ISSUE_TEMPLATE/bug_report.md).
- See [`CONTRIBUTING.md`](CONTRIBUTING.md) and [`SECURITY.md`](SECURITY.md) for contribution workflow and security reporting.

---

## License & Credits

Licensed under **Apache-2.0** (`Copyright 2026 ProofScratch Contributors`). See [`LICENSE`](LICENSE), [`NOTICE`](NOTICE), and [`CREDITS.md`](CREDITS.md) for complete upstream attribution (NNG4, Lean 4, `lean4game`, Set Theory, Logic, Linear Algebra, Real Analysis, and Scratch 3.0).
