## Summary
<!-- Briefly describe what this pull request changes and why. -->

## Verification
- [ ] `cd lean && lake build` passes cleanly
- [ ] `npm --prefix server test` passes (server unit tests, E2E suite, and Peek Lean compilation)
- [ ] `cd app && dart format --output=none --set-exit-if-changed lib test` passes
- [ ] `cd app && dart analyze --fatal-infos` passes
- [ ] `cd app && flutter test` passes
- [ ] `node scripts/check_hygiene.mjs` passes
