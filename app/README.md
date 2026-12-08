# ProofScratch Flutter Client

Cross-platform Flutter frontend (Web, Windows, macOS, Linux, Android, iOS) for **ProofScratch**, a Scratch-style interlocking block theorem prover backed by the real Lean 4 kernel.

## Prerequisites

- Flutter `3.50.1` (Dart `3.14.0`) — see root [`README.md`](../README.md) for full Lean 4 + Node server setup.

## Commands

```bash
# Install dependencies strictly from pubspec.lock
flutter pub get --enforce-lockfile

# Verify formatting and strict static analysis (zero errors, warnings, or infos)
dart format --output=none --set-exit-if-changed lib test
dart analyze --fatal-infos

# Run unit and widget test suites
flutter test

# Build fully offline Web bundle (zero external CDN calls)
flutter build web --release --no-web-resources-cdn --suppress-analytics

# Build native Windows desktop release
flutter build windows --release --suppress-analytics
```
