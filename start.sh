#!/usr/bin/env bash
# Launcher for ProofScratch on macOS / Linux
#   ./start.sh                    -> Local Web App (http://127.0.0.1:4317)
#   ./start.sh --desktop          -> Native Flutter Desktop App (direct Lean 4, no Node needed)
#   ./start.sh --lan [--port N]   -> Host on Wi-Fi LAN for classrooms & study groups
#   Add --rebuild to force recompiling Lean and/or Flutter after `git pull`.

set -euo pipefail

SOURCE="${BASH_SOURCE[0]}"
while [ -L "$SOURCE" ]; do
  DIR="$(cd -P "$(dirname "$SOURCE")" >/dev/null 2>&1 && pwd)"
  SOURCE="$(readlink "$SOURCE")"
  [[ "$SOURCE" != /* ]] && SOURCE="$DIR/$SOURCE"
done
PROJECT_ROOT="$(cd -P "$(dirname "$SOURCE")" >/dev/null 2>&1 && pwd)"

DESKTOP=0
LAN=0
REBUILD=0
PORT="${PORT:-4317}"

while [ $# -gt 0 ]; do
  case "$1" in
    --desktop) DESKTOP=1 ;;
    --lan)     LAN=1 ;;
    --rebuild) REBUILD=1 ;;
    --port)
      shift
      PORT="${1:?--port requires a port number}"
      ;;
    --port=*)
      PORT="${1#--port=}"
      ;;
    *)
      echo "Unknown option: $1 (supported: --desktop, --lan, --rebuild, --port <N>, --port=<N>)" >&2
      exit 1
      ;;
  esac
  shift
done

if [ "$DESKTOP" -eq 1 ] && [ "$LAN" -eq 1 ]; then
  echo "[ProofScratch] Cannot combine --desktop and --lan. Use --desktop for the native app or --lan to host the web server on LAN." >&2
  exit 1
fi

if ! [[ "$PORT" =~ ^[0-9]+$ ]] || [ "$PORT" -lt 1 ] || [ "$PORT" -gt 65535 ]; then
  echo "[ProofScratch] Invalid port '$PORT'. Expected an integer in 1..65535." >&2
  exit 1
fi

TOOLCHAIN_SPEC="leanprover/lean4:v4.33.1"
if [ -f "$PROJECT_ROOT/lean/lean-toolchain" ]; then
  RAW_TC="$(tr -d '\r\n' < "$PROJECT_ROOT/lean/lean-toolchain")"
  if [ -n "$RAW_TC" ]; then
    TOOLCHAIN_SPEC="$RAW_TC"
  fi
fi
TOOLCHAIN_DIR="$(printf '%s' "$TOOLCHAIN_SPEC" | sed 's|/|--|g; s|:|---|g')"

export ELAN_HOME="${ELAN_HOME:-$HOME/.elan}"
export PATH="$ELAN_HOME/toolchains/$TOOLCHAIN_DIR/bin:$ELAN_HOME/bin:$PATH"
export PROOFSCRATCH_TMP_DIR="$PROJECT_ROOT/.cache/tmp"
mkdir -p "$PROOFSCRATCH_TMP_DIR"

ENGINE_BIN="$PROJECT_ROOT/lean/.lake/build/bin/proofscratch-engine"
if [ "$REBUILD" -eq 1 ] || [ ! -f "$ENGINE_BIN" ]; then
  if ! command -v lake >/dev/null 2>&1; then
    echo "[ProofScratch] Lean 4 (elan/lake) not found!" >&2
    echo "Install elan from https://github.com/leanprover/elan/releases, then run:" >&2
    echo "  elan toolchain install $TOOLCHAIN_SPEC" >&2
    exit 1
  fi
  echo "[ProofScratch] Building Lean engine ($TOOLCHAIN_SPEC)..."
  (cd "$PROJECT_ROOT/lean" && lake build)
fi

if [ "$DESKTOP" -eq 1 ]; then
  if [ "$(uname -s)" = "Darwin" ]; then
    APP_BUNDLE="$PROJECT_ROOT/app/build/macos/Build/Products/Release/proofscratch_app.app"
    APP_EXEC="$APP_BUNDLE/Contents/MacOS/proofscratch_app"
    if [ "$REBUILD" -eq 1 ] || [ ! -x "$APP_EXEC" ]; then
      if ! command -v flutter >/dev/null 2>&1; then
        echo "[ProofScratch] Flutter SDK not found on PATH. Install Flutter from https://docs.flutter.dev/get-started/install" >&2
        exit 1
      fi
      echo "[ProofScratch] Building macOS Desktop app..."
      (cd "$PROJECT_ROOT/app" && flutter build macos --release --suppress-analytics)
    fi
    echo "[ProofScratch] Launching $APP_EXEC ..."
    cd "$PROJECT_ROOT"
    exec "$APP_EXEC"
  else
    ARCH="$(uname -m)"
    case "$ARCH" in
      aarch64|arm64) LINUX_ARCH="arm64" ;;
      *)             LINUX_ARCH="x64" ;;
    esac
    LINUX_BIN="$PROJECT_ROOT/app/build/linux/$LINUX_ARCH/release/bundle/proofscratch_app"
    if [ "$REBUILD" -eq 1 ] || [ ! -x "$LINUX_BIN" ]; then
      if ! command -v flutter >/dev/null 2>&1; then
        echo "[ProofScratch] Flutter SDK not found on PATH. Install Flutter from https://docs.flutter.dev/get-started/install" >&2
        exit 1
      fi
      echo "[ProofScratch] Building Linux Desktop app..."
      (cd "$PROJECT_ROOT/app" && flutter build linux --release --suppress-analytics)
    fi
    echo "[ProofScratch] Launching $LINUX_BIN ..."
    cd "$PROJECT_ROOT"
    exec "$LINUX_BIN"
  fi
fi

if ! command -v node >/dev/null 2>&1; then
  echo "[ProofScratch] Node.js 22+ not found on PATH. Install Node.js 22 LTS or run ./start.sh --desktop." >&2
  exit 1
fi

NODE_MAJOR="$(node -p "process.versions.node.split('.')[0]")"
if [ "$NODE_MAJOR" -lt 22 ]; then
  echo "[ProofScratch] Node.js >= 22 is required (detected major version: $NODE_MAJOR)." >&2
  exit 1
fi

if [ "$REBUILD" -eq 1 ] || [ ! -f "$PROJECT_ROOT/app/build/web/index.html" ]; then
  if ! command -v flutter >/dev/null 2>&1; then
    echo "[ProofScratch] Flutter Web UI not built yet and Flutter SDK not found on PATH." >&2
    echo "Install Flutter and run: (cd app && flutter build web --release --no-web-resources-cdn --suppress-analytics)" >&2
    exit 1
  fi
  echo "[ProofScratch] Building offline Flutter Web UI bundle..."
  (cd "$PROJECT_ROOT/app" && flutter build web --release --no-web-resources-cdn --suppress-analytics)
fi

export PORT
if [ "$LAN" -eq 1 ]; then
  export HOST="0.0.0.0"
  echo "[ProofScratch] Hosting on Wi-Fi LAN (0.0.0.0:$PORT). Share any LAN URL printed below."
else
  export HOST="${HOST:-127.0.0.1}"
  echo "[ProofScratch] Starting server at http://$HOST:$PORT ..."
fi
echo "               Press Ctrl+C to stop cleanly."
exec node "$PROJECT_ROOT/server/index.mjs"
