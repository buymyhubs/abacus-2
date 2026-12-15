#!/bin/bash
clear
SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)

sleep 5
export CAMERA_HWDECODE=0
export CAMERA_SOURCE=webcam
[ "$EUID" -eq 0 ] || SUDO=sudo # skip sudo where not needed
$SUDO bash "$SCRIPT_DIR/scripts/gopro.sh" webcam -f superview -n -r 720 && CAMERA_SOURCE=gopro
clear

# *should* prevent issues with crashing on hotplug
for _ in $(seq 150); do
  pgrep -x fbi >/dev/null || break
  sleep 0.2
done

sleep 2
cd "$SCRIPT_DIR/recordings"
love ../love
