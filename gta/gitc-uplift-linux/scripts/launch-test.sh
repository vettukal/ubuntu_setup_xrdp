#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
root="$PWD"
mode="$1"
mkdir -p "$root/$mode"
export DISPLAY=:0
export XAUTHORITY=/etc/X11/.Xauthority-noland
export XDG_RUNTIME_DIR="/run/user/$(id -u)"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
systemctl --user stop vodka-phase4b.service 2>/dev/null || true
rm -f "$root/test/ReShade.log" "$root/data/7952987A/crashes.log"
rm -rf "$root/data/7952987A/temp"
mkdir -p "$root/data/7952987A/temp"
systemd-run --user --collect --unit=vodka-phase4b \
  --working-directory="$root" \
  --setenv=DISPLAY="$DISPLAY" --setenv=XAUTHORITY="$XAUTHORITY" \
  --property="StandardOutput=truncate:$root/$mode/play.log" \
  --property=StandardError=inherit \
  /bin/bash "$root/run-test" "$mode"
date -u
