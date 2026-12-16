#!/bin/bash
root="/home/user/Documents/Codex/2026-12-15/ok-so-reshade-is-installed-in/work/phase4b/diag"
for i in $(seq 1 120); do
  if grep -aq "NR starts disabled" "$root/test/ReShade.log" 2>/dev/null; then break; fi
  sleep 1
done
sed -i 's/^Enabled=0\r$/Enabled=1\r/' "$root/test/ReShade.ini"
echo "enabled at $(date -u +%T)"
