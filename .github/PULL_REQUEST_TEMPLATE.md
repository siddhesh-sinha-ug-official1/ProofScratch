## Summary
<!-- Briefly describe what this pull request changes and why. -->

## Verification Checklist
- [ ] `cd lean && lake build` passes with `0` warnings and `0` errors
- [ ] `npm --prefix server test` passes (`test-server.mjs` + `158/158` levels + `158/158` standalone Peek Lean compile)
- [ ] `cd app && dart format --output=none --set-exit-if-changed lib test` passes
- [ ] `cd app && dart analyze` passes with `0` warnings and `0` errors
- [ ] `cd app && flutter test` passes `100%`
- [ ] `node scripts/check_hygiene.mjs` passes with `0` violations
