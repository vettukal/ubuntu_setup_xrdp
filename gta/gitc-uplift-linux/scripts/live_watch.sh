#!/bin/bash
set -u
root="/home/user/Documents/Codex/2026-12-15/ok-so-reshade-is-installed-in"
v="/home/user/Code/vodka"
state="/home/user/.local/state/vodka"
data="/home/user/.local/share/vodka/data/7952987A"
cap="$root/outputs/Phase-4B/live-capture"
rlog="$v/ReShade.log"
plog="$state/play.log"
clog="$data/crashes.log"
mkdir -p "$cap"
tag=$(date -u +%Y%m%dT%H%M%SZ)
start="$cap/session-start-$tag"
mkdir -p "$start"
for f in "$v/ReShade.ini" "$v/ReShade.log" "$v/linux/local.env" "$plog" "$clog"; do
  [ -f "$f" ] && cp -a "$f" "$start/$(basename "$f")"
done
[ -d "$data" ] && ls -la "$data" > "$start/data-dir.txt" 2>&1
sha256sum "$v/gitc-uplift.addon64" "$v/gitc-uplift-helper64.exe" "$v/dxgi.dll" > "$start/hashes.txt" 2>&1
systemctl --user status vodka-play.service --no-pager -l > "$start/service-status.txt" 2>&1
nvidia-smi --query-gpu=name,memory.used,memory.total,utilization.gpu --format=csv > "$start/gpu.txt" 2>&1
echo "capture started $tag"
echo "start dir: $start"

crash_base=0; [ -f "$clog" ] && crash_base=$(stat -c '%s' "$clog" 2>/dev/null || echo 0)
play_base=0; [ -f "$plog" ] && play_base=$(grep -a -c -E 'unhandled exception|host GPU failure|LARP_CARD_WAIT_BOUND|first-chance exception' "$plog" 2>/dev/null || true)
rlog_base=0; [ -f "$rlog" ] && rlog_base=$(grep -a -c -E 'NR evaluate failed|CreateFeature failed|device removed|DeviceLost|Proton NR: missing|Proton NR: ReShade command list|unhandled exception' "$rlog" 2>/dev/null || true)
inactive=0
last_maps=""
while true; do
  # Keep a fresh map snapshot of the game processes
  for p in $(pgrep -u "$USER" -f 'vodka\.exe' 2>/dev/null); do
    if [ -r "/proc/$p/maps" ] && grep -aq 'vodka\.exe' "/proc/$p/maps" 2>/dev/null; then
      cp "/proc/$p/maps" "$cap/latest-maps-$p.txt" 2>/dev/null || true
      last_maps="$cap/latest-maps-$p.txt"
    fi
  done
  active=no
  systemctl --user is-active --quiet vodka-play.service && active=yes
  crash_now=0
  [ "$active" = yes ] || inactive=$((inactive + 1))
  if [ "$active" = yes ]; then inactive=0; fi
  if [ -f "$clog" ]; then
    crash_size=$(stat -c '%s' "$clog" 2>/dev/null || echo 0)
    if [ "$crash_size" -gt "$crash_base" ] && [ "$crash_size" -gt 0 ]; then
      # Only treat growth as new if it contains a crash header
      if tail -c 4000 "$clog" | grep -aq 'unhandled exception\|host GPU failure\|LARP_CARD_WAIT_BOUND'; then
        crash_now=1
      fi
    fi
  fi
  play_hits=0
  [ -f "$plog" ] && play_hits=$(grep -a -c -E 'unhandled exception|host GPU failure|LARP_CARD_WAIT_BOUND|first-chance exception' "$plog" 2>/dev/null || true)
  if [ "${play_hits:-0}" -gt "${play_base:-0}" ]; then crash_now=1; fi
  rlog_hits=0
  [ -f "$rlog" ] && rlog_hits=$(grep -a -c -E 'NR evaluate failed|CreateFeature failed|device removed|DeviceLost|Proton NR: missing|Proton NR: ReShade command list|unhandled exception' "$rlog" 2>/dev/null || true)
  if [ "${rlog_hits:-0}" -gt "${rlog_base:-0}" ]; then crash_now=1; fi
  if [ "$crash_now" = 1 ] || [ "$inactive" -ge 3 ]; then
    sleep 1
    exit_tag=$(date -u +%Y%m%dT%H%M%SZ)
    dest="$cap/session-end-$exit_tag"
    mkdir -p "$dest"
    for f in "$v/ReShade.ini" "$rlog" "$plog" "$clog" "$v/linux/local.env"; do
      [ -f "$f" ] && cp -a "$f" "$dest/$(basename "$f")"
    done
    [ -n "$last_maps" ] && [ -f "$last_maps" ] && cp -a "$last_maps" "$dest/latest-maps.txt"
    nvidia-smi --query-gpu=name,memory.used,memory.total,utilization.gpu --format=csv > "$dest/gpu.txt" 2>&1
    systemctl --user status vodka-play.service --no-pager -l > "$dest/service-status.txt" 2>&1
    ps -eo pid,stat,pcpu,etime,args > "$dest/ps.txt" 2>&1
    dmesg 2>/dev/null | tail -50 > "$dest/dmesg.txt" || true
    cat > "$dest/summary.txt" <<EOF
tag=$exit_tag
active=$active
crash_now=$crash_now
inactive_count=$inactive
crash_base=$crash_base
crash_size=${crash_size:-missing}
play_base=$play_base play_hits=${play_hits:-0}
rlog_base=$rlog_base rlog_hits=${rlog_hits:-0}
EOF
    echo "CAPTURE_SAVED $dest crash_now=$crash_now active=$active"
    exit 0
  fi
  sleep 1
done
