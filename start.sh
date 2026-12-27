#!/bin/bash
clear
SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)

export CAMERA_HWDECODE=0
export GOPRO_SCRIPT="$SCRIPT_DIR/scripts/gopro.sh"

for _ in $(seq 150); do
  compgen -G '/sys/class/drm/card*-*' >/dev/null && break
  sleep 0.1
done

mkdir -p "$SCRIPT_DIR/recordings"
export ABACUS_RECORDINGS="$SCRIPT_DIR/recordings"
cd "$ABACUS_RECORDINGS"

bash "$SCRIPT_DIR/scripts/pd.sh" &
PD_PID=$!
trap 'sleep 1; kill $PD_PID 2>/dev/null; sync' EXIT

LOVE=$(command -v love || echo /Applications/love.app/Contents/MacOS/love)
"$LOVE" "$SCRIPT_DIR/love"
