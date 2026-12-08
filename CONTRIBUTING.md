# Contributing to ProofScratch

Contributions are welcome — including new math game packs, level fixes, accessibility improvements, and Lean/Node/Flutter hardening.

## Prerequisites

- **Lean 4.33.1** via [`elan`](https://github.com/leanprover/elan/releases) (zero Mathlib download; compiles from scratch in ~20 seconds)
- **Node.js `>= 20`** (tested on Node 22/26; zero npm dependencies)
- **Flutter `3.50.1`** (Dart `3.14.0`, locked via `app/pubspec.lock`)

## Running the Full Verification Suite

Before opening a pull request, run all four verification gates locally:

```bash
# 1. Build the Lean 4.33.1 proof engine (0 warnings, 0 errors)
cd lean && lake build

# 2. Run Node HTTP/pool unit tests + 158-level Lean E2E + 158/158 Peek Lean compilation
node --test server/test-server.mjs
node server/test-e2e.mjs

# 3. Verify Flutter formatting, strict static analysis (zero infos/warnings), and all unit/widget suites
cd app
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
dart analyze --fatal-infos
flutter test

# 4. Run the repository hygiene & leak scanner (0 violations)
node scripts/check_hygiene.mjs
```

## Adding Levels or Game Packs

1. Define the mathematical foundations, theorems, `operatorSpecs`, and `GamePack` metadata under `lean/ProofScratch/Packs/`.
2. Register the pack in `allPacks` inside `lean/ProofScratch/Main.lean`. Startup validation (`validateAllPacks`) automatically checks for duplicate IDs, unregistered rules, and broken world prerequisites.
3. Add canonical block solutions for every new level to `server/test-e2e.mjs` so both runtime kernel verification (`kernelVerified: true`, `sorryCount: 0`) and standalone Peek Lean compilation verify your pack on every CI run.

## Licensing

By submitting a pull request, you agree that your contributions will be licensed under the **Apache License, Version 2.0** (see [`LICENSE`](LICENSE)).
