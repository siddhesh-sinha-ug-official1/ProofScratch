# ProofScratch Flutter Client

Cross-platform Flutter frontend (desktop, web, and mobile) for ProofScratch.

## Prerequisites

- Flutter `3.50.1` (Dart `3.14.0`). See the root [`README.md`](../README.md) for Lean `4.33.1` and Node `22` setup.

## Commands

Run from the `app/` directory:

```bash
# Install dependencies strictly from pubspec.lock
flutter pub get --enforce-lockfile

# Check formatting and static analysis (zero infos, warnings, or errors)
dart format --output=none --set-exit-if-changed lib test
dart analyze --fatal-infos

# Run unit and widget tests
flutter test

# Run locally on desktop (requires built proofscratch-engine in ../lean)
flutter run -d windows    # or: -d linux / -d macos

# Run in Chrome (requires local Node server running on http://127.0.0.1:4317)
flutter run -d chrome

# Build offline Web bundle (bundled CanvasKit and DejaVu fonts, no external CDNs)
flutter build web --release --no-web-resources-cdn --suppress-analytics

# Build desktop release binary
flutter build windows --release --suppress-analytics   # or: linux / macos
```
