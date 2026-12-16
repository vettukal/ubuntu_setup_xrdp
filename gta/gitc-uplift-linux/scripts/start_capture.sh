#!/bin/bash
set -euo pipefail
root="/home/user/Documents/Codex/2026-12-15/ok-so-reshade-is-installed-in"
export XDG_RUNTIME_DIR="/run/user/$(id -u)"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
mkdir -p "$root/outputs/Phase-4B/live-capture"
systemctl --user stop vodka-capture.service 2>/dev/null || true
systemd-run --user --collect --unit=vodka-capture \
  --working-directory="$root/work/phase4b" \
  --property="StandardOutput=truncate:$root/outputs/Phase-4B/live-capture/watcher.log" \
  --property=StandardError=inherit \
  /bin/bash "$root/work/phase4b/live_watch.sh"
echo started
