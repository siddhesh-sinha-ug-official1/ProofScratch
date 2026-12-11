# Contributing to ProofScratch

Contributions are welcome, including new math game packs, level fixes, accessibility improvements, and Lean, Node, or Flutter changes.

## Prerequisites

- **Lean `4.33.1`** via [`elan`](https://github.com/leanprover/elan/releases): `elan toolchain install leanprover/lean4:v4.33.1`
- **Node.js `>= 22`** (`22 LTS`, no third-party npm packages)
- **Flutter `3.50.1`** (Dart `3.14.0`, locked via `app/pubspec.lock`)

## Running the Verification Suite

Run each command from the repository root before opening a pull request:

```bash
# 1. Build Lean 4.33.1 libraries (ProofScratch, ProofScratchConsistency) and proofscratch-engine
(cd lean && lake build)

# 2. Run Node server unit tests and 158-level Lean E2E + Peek Lean compilation
node --test server/test-server.mjs
node server/test-e2e.mjs

# 3. Verify Flutter formatting, strict analysis (--fatal-infos), and unit/widget tests
(cd app && flutter pub get --enforce-lockfile && dart format --output=none --set-exit-if-changed lib test && dart analyze --fatal-infos && flutter test)

# 4. Run the repository hygiene scanner
node scripts/check_hygiene.mjs
```

## Adding Levels or Game Packs

1. Add the pack definitions, theorems, `operatorSpecs`, and `GamePack` metadata under `lean/ProofScratch/Packs/`. If you introduce new typeclass axioms, add a non-trivial zero-`sorry` consistency witness to `lean/ProofScratchConsistency.lean`.
2. Register the pack in `allPacks` inside `lean/ProofScratch/Main.lean`. Startup validation (`validateAllPacks`) checks for duplicate IDs, unregistered rules, and broken world prerequisites.
3. Add canonical block solutions for every new level to `server/test-e2e.mjs` so CI verifies both live kernel checks (`kernelVerified: true`, `sorryCount: 0`) and project-compilable Peek Lean output (`import ProofScratch`).

## Licensing & Contact

By submitting a pull request, you agree that your contributions are licensed under the **Apache License, Version 2.0** (see [`LICENSE`](LICENSE)).

For questions, educator/classroom inquiries, or collaboration, email **`siddhesh.sinha.ug.official1@gmail.com`** or open an issue via [GitHub Issues](https://github.com/siddhesh-sinha-ug-official1/ProofScratch/issues/new/choose).
