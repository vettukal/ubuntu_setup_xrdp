#!/bin/bash
root="/home/user/Documents/Codex/2026-12-15/ok-so-reshade-is-installed-in/work/phase4b/diag"
echo "=== time ==="; date -u +%T
echo "=== service ==="; systemctl --user is-active vodka-phase4b || true
echo "=== log ==="
grep -a -n "Proton\|CreateFeature\|EvaluateFeature\|NR feature\|NR diagnostic\|NR trigger\|snippet\|Init_Ext\|Weight heap\|session \|Placement:\|Enabled\|enabled\|ERR\|failed\|unhandled" "$root/test/ReShade.log" 2>/dev/null | tail -45 | cut -c1-280
echo "=== crashes ==="
if [ -f "$root/data/7952987A/crashes.log" ]; then tail -25 "$root/data/7952987A/crashes.log"; else echo "none"; fi
echo "=== gpu ==="; nvidia-smi --query-gpu=memory.used --format=csv,noheader
