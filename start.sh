#!/bin/bash
clear
SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)

export CAMERA_HWDECODE=0
export GOPRO_SCRIPT="$SCRIPT_DIR/scripts/gopro.sh"

for _ in $(seq 150); do
  compgen -G '/sys/class/drm/card*-*' >/dev/null && break
  sleep 0.1
done

cd "$SCRIPT_DIR/recordings"
love ../love
