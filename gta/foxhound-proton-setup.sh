#!/usr/bin/env bash
set -euo pipefail

FOX_ROOT="${FOX_ROOT:-${XDG_DATA_HOME:-$HOME/.local/share}/foxhound}"
FOX_RELEASE_DIR="${FOX_RELEASE_DIR:-$FOX_ROOT/v0.8.3.5}"
FOX_PREFIX="${FOX_PREFIX:-$FOX_ROOT/proton-prefix}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BUNDLED_DLL_DIR="$SCRIPT_DIR/prebuilt/vkd3d-proton-55efc-x64"
GAME_ID="${GAME_ID:-umu-foxhound}"
PROTONPATH="${PROTONPATH:?Set PROTONPATH to the GE-Proton directory}"
UMU_RUNNER="${UMU_RUNNER:-$(command -v umu-run || true)}"
if [[ -z "${VKD3D_DLL_DIR:-}" ]]; then
    if [[ -f "$BUNDLED_DLL_DIR/d3d12.dll" && -f "$BUNDLED_DLL_DIR/d3d12core.dll" ]]; then
        VKD3D_DLL_DIR="$BUNDLED_DLL_DIR"
    else
        VKD3D_DLL_DIR="$FOX_ROOT/deps/vkd3d-proton-foxhound-55efc/x64"
    fi
fi

if [[ -z "$UMU_RUNNER" || ! -x "$UMU_RUNNER" ]]; then
    echo "UMU_RUNNER must name an executable umu-run." >&2
    exit 2
fi
[[ -f "$PROTONPATH/proton" ]] || { echo "No Proton launcher at $PROTONPATH/proton" >&2; exit 2; }
[[ -f "$FOX_RELEASE_DIR/victory.exe" ]] || { echo "No victory.exe in $FOX_RELEASE_DIR" >&2; exit 2; }
[[ -f "$VKD3D_DLL_DIR/d3d12.dll" && -f "$VKD3D_DLL_DIR/d3d12core.dll" ]] || {
    echo "Build vkd3d-proton first; expected d3d12.dll and d3d12core.dll in $VKD3D_DLL_DIR" >&2
    exit 2
}

# Let UMU/Proton create the dedicated prefix. --help exits without starting the game.
env GAMEID="$GAME_ID" WINEPREFIX="$FOX_PREFIX" PROTONPATH="$PROTONPATH" UMU_ZENITY=0 \
    "$UMU_RUNNER" "$FOX_RELEASE_DIR/victory.exe" --help >/dev/null

SYSTEM32="$FOX_PREFIX/pfx/drive_c/windows/system32"
[[ -d "$SYSTEM32" ]] || { echo "Proton did not create $SYSTEM32" >&2; exit 2; }
[[ -f "$SYSTEM32/d3dcompiler_47.dll" ]] || {
    echo "Proton's native d3dcompiler_47.dll is missing from $SYSTEM32" >&2
    exit 2
}

# Install the custom DLLs only into Foxhound's prefix, never the shared Proton runtime.
rm -f "$SYSTEM32/d3d12.dll" "$SYSTEM32/d3d12core.dll"
install -m 0644 "$VKD3D_DLL_DIR/d3d12.dll" "$SYSTEM32/d3d12.dll"
install -m 0644 "$VKD3D_DLL_DIR/d3d12core.dll" "$SYSTEM32/d3d12core.dll"

printf 'Foxhound Proton prefix prepared: %s\n' "$FOX_PREFIX"
printf 'Custom vkd3d DLLs installed from: %s\n' "$VKD3D_DLL_DIR"
