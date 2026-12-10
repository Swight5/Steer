#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

if ! command -v python3 >/dev/null 2>&1; then
  echo "[ERROR] python3 is required. Install with: sudo apt install python3"
  exit 1
fi

if [[ $# -eq 0 ]]; then
  echo "Steer Cross-Platform Companion (Linux X11 / Wayland)"
  echo "Starting UDP IMU Bridge on port 9876 (Air Cursor mode)..."
  echo "Tip: Pass --mode wheel for Racing Wheel, --source camera for Webcam Air Cursor, or --self-test."
  exec python3 "$SCRIPT_DIR/steer_companion.py" --source udp --mode cursor --port 9876
else
  exec python3 "$SCRIPT_DIR/steer_companion.py" "$@"
fi
