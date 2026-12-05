#!/bin/bash
# Launch kc/trustno1 victory.exe through kc-run.sh, detached so it survives
# a terminal/session end.
#
#   ./play.sh [title.exe] [victory run options...]
#
# Requires LINUX-NVIDIA-VI at $LINUX_NVIDIA_VI (default ~/LINUX-NVIDIA-VI) with
# its local.env filled in (see README.md), umu-run on PATH, and the built
# victory.exe at $CARGO_TARGET_DIR/x86_64-pc-windows-gnullvm/release/ with
# dxcompiler.dll and dxil.dll beside it.
set -euo pipefail
ROOT="${LINUX_NVIDIA_VI:-$HOME/LINUX-NVIDIA-VI}"
TITLE="${1:-$HOME/Downloads/game/game_scarlett_master.exe}"
[[ $# -gt 0 ]] && shift

export PATH="$HOME/.local/share/foxhound/runtime:$PATH"
export DISPLAY="${DISPLAY:-:0}"
export XAUTHORITY="${XAUTHORITY:-/tmp/xauth-1000-_0}"
export VICTORY_KEYS_FILE="${VICTORY_KEYS_FILE:-/tmp/vkeys.txt}"

# Lighting: AIR=1 removes the brown indoor haze (see lighting-tuning.md).
export VICTORY_AMBIENT="${VICTORY_AMBIENT:-1.5}"
export VICTORY_AMBIENT_AIR="${VICTORY_AMBIENT_AIR:-1.0}"
export VICTORY_AMBIENT_SPECULAR="${VICTORY_AMBIENT_SPECULAR:-1.5}"
export VICTORY_TEXTURE_ROOM_PERCENT="${VICTORY_TEXTURE_ROOM_PERCENT:-85}"
export VICTORY_CARD_ROOM_FOR_TARGETS_MB="${VICTORY_CARD_ROOM_FOR_TARGETS_MB:-1536}"
: > "$VICTORY_KEYS_FILE"

cd "$ROOT"
setsid nohup ./scripts/kc-run.sh --profile linux-foxhound "$TITLE" "$@" \
    > "${LOGFILE:-$HOME/victory-run.log}" 2>&1 < /dev/null &
echo "started (pid $!); log $LOGFILE"
