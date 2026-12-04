#!/usr/bin/env bash
set -euo pipefail

FOX_ROOT="${FOX_ROOT:-${XDG_DATA_HOME:-$HOME/.local/share}/foxhound}"
FOX_RELEASE_DIR="${FOX_RELEASE_DIR:-$FOX_ROOT/v0.8.3.5}"
FOX_PREFIX="${FOX_PREFIX:-$FOX_ROOT/proton-prefix}"
GAME_ID="${GAME_ID:-umu-foxhound}"
GAME_EXE="${1:-${GAME_EXE:-}}"
BCPACK_TABLES="${BCPACK_TABLES:-$FOX_RELEASE_DIR/bcpack-tables.bin}"
PROTONPATH="${PROTONPATH:?Set PROTONPATH to the GE-Proton directory}"
UMU_RUNNER="${UMU_RUNNER:-$(command -v umu-run || true)}"
SYSTEM32="$FOX_PREFIX/pfx/drive_c/windows/system32"

if [[ -z "$GAME_EXE" || ! -f "$GAME_EXE" ]]; then
    echo "Pass the game executable as the first argument or set GAME_EXE." >&2
    exit 2
fi
if [[ -z "$UMU_RUNNER" || ! -x "$UMU_RUNNER" ]]; then
    echo "UMU_RUNNER must name an executable umu-run." >&2
    exit 2
fi
[[ -f "$FOX_RELEASE_DIR/victory.exe" ]] || { echo "No victory.exe in $FOX_RELEASE_DIR" >&2; exit 2; }
[[ -f "$BCPACK_TABLES" ]] || { echo "No BCPack table at $BCPACK_TABLES" >&2; exit 2; }
[[ -f "$SYSTEM32/d3d12.dll" && -f "$SYSTEM32/d3d12core.dll" ]] || {
    echo "Run foxhound-proton-setup.sh first to install the custom vkd3d DLLs." >&2
    exit 2
}

# Preserve the logged-in desktop audio route when a PulseAudio-compatible PipeWire socket exists.
if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi
if [[ -z "${PULSE_SERVER:-}" && -n "${XDG_RUNTIME_DIR:-}" && -S "$XDG_RUNTIME_DIR/pulse/native" ]]; then
    export PULSE_SERVER="unix:$XDG_RUNTIME_DIR/pulse/native"
fi

export GAMEID="$GAME_ID"
export WINEPREFIX="$FOX_PREFIX"
export PROTONPATH
export UMU_ZENITY=0
export WINEDLLOVERRIDES='d3d12,d3d12core=n,b;d3dcompiler_47=n,b'
export VKD3D_DISABLE_EXTENSIONS=VK_NV_raw_access_chains
export VICTORY_FAULT_UNLOCKED=0
export VICTORY_BCPACK_TABLES="$BCPACK_TABLES"

# Deliberately starts immediately; it does not invoke victory warm.
exec "$UMU_RUNNER" "$FOX_RELEASE_DIR/victory.exe" run "$GAME_EXE" --console series-s --execute
