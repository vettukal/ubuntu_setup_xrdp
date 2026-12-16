#!/bin/bash
set -euo pipefail
export DISPLAY=:0
export XAUTHORITY=/etc/X11/.Xauthority-noland
export XDG_RUNTIME_DIR="/run/user/$(id -u)"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
bash /home/user/Code/vodka/close-linux.sh || true
for i in $(seq 1 45); do
  if ! systemctl --user is-active --quiet vodka-play.service; then break; fi
  sleep 1
done
systemctl --user is-active vodka-play.service || true
