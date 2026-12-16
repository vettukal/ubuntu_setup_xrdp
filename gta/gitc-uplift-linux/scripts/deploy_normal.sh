#!/bin/bash
set -euo pipefail
v=/home/user/Code/vodka
root=/home/user/Documents/Codex/2026-12-15/ok-so-reshade-is-installed-in
export DISPLAY=:0
export XAUTHORITY=/etc/X11/.Xauthority-noland
export XDG_RUNTIME_DIR="/run/user/$(id -u)"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
bash "$v/close-linux.sh" || true
for i in $(seq 1 45); do
  if ! systemctl --user is-active --quiet vodka-play.service; then break; fi
  sleep 1
done
cp "$root/outputs/Phase-4B/build/gitc-uplift.addon64" "$v/gitc-uplift.addon64"
cp "$root/outputs/Phase-4B/build/gitc-uplift-helper64.exe" "$v/gitc-uplift-helper64.exe"
python3 - "$v/ReShade.ini" <<'PY'
import sys, re
p = sys.argv[1]
data = open(p, 'rb').read()
data = data.replace(b'DisabledAddons=GITC Uplift@gitc-uplift.addon64\r\n', b'')
data = data.replace(b'DisabledAddons=GITC Uplift@gitc-uplift.addon64\n', b'')
data = data.replace(b'\r\nEnabled=0\r\n', b'\r\nEnabled=1\r\n', 1)
data = data.replace(b'\nEnabled=0\n', b'\nEnabled=1\n', 1)
if b'StartEnabled=' not in data:
    data += b'StartEnabled=1\r\n'
else:
    data = re.sub(rb'StartEnabled=[01]', b'StartEnabled=1', data)
open(p, 'wb').write(data)
PY
sha256sum "$v/gitc-uplift.addon64" "$v/gitc-uplift-helper64.exe"
grep -a -n "^Enabled=\|^StartEnabled=\|^DisabledAddons=\|^Source=" "$v/ReShade.ini"
bash "$v/play-desktop.sh"
echo launched
