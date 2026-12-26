#!/bin/bash
# Builds the app and starts it. A running copy is quit first, which erases its history.
#
# Usage:
#   scripts/run.sh             build and start
#   scripts/run.sh --no-build  start the app built earlier
set -euo pipefail

cd "$(dirname "$0")/.."

APP="build/Mac Paste Cache.app"
PROCESS="MacPasteCache"

case "${1:-}" in
    "") scripts/build-app.sh ;;
    --no-build)
        if [[ ! -d "$APP" ]]; then
            echo "The app has not been built yet. Run scripts/run.sh without --no-build." >&2
            exit 1
        fi
        ;;
    *)
        echo "Usage: scripts/run.sh [--no-build]" >&2
        exit 2
        ;;
esac

if pkill -x -U "$(id -u)" "$PROCESS"; then
    echo "Closing the running copy…"
    for _ in {1..50}; do
        pgrep -x -U "$(id -u)" "$PROCESS" >/dev/null || break
        sleep 0.1
    done
fi

open "$APP"
echo "Started: the app icon is in the menu bar."
