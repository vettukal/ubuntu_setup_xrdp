#!/usr/bin/env bash
set -euo pipefail

FOX_ROOT="${FOX_ROOT:-${XDG_DATA_HOME:-$HOME/.local/share}/foxhound}"
DEPS="$FOX_ROOT/deps"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SRC="$DEPS/vkd3d-proton-55efc-src"
BUILD="$DEPS/build-vkd3d-proton-foxhound-55efc"
OUT="$DEPS/vkd3d-proton-foxhound-55efc"
PATCH="$SCRIPT_DIR/rebar-budget-lock.patch"
COMMIT=55efc5324aec1c94387540d77df352a4f0435be3
REPOSITORY=https://github.com/HansKristian-Work/vkd3d-proton.git

command -v git >/dev/null || { echo "Install git first." >&2; exit 2; }
command -v docker >/dev/null || { echo "Install Docker first; this build uses Ubuntu 24.04 in a container." >&2; exit 2; }
[[ -f "$PATCH" ]] || { echo "Missing patch file: $PATCH" >&2; exit 2; }
mkdir -p "$DEPS"
if [[ ! -d "$SRC/.git" ]]; then
    git clone "$REPOSITORY" "$SRC"
fi
git -C "$SRC" fetch origin "$COMMIT"
git -C "$SRC" checkout --detach "$COMMIT"
git -C "$SRC" submodule update --init --recursive
if ! git -C "$SRC" apply --reverse --check "$PATCH" >/dev/null 2>&1; then
    git -C "$SRC" apply --check "$PATCH"
    git -C "$SRC" apply "$PATCH"
fi

# PATHCCH_NONE is the Windows API's zero-valued flag; older MinGW headers omit its name.
docker run --rm \
    -v "$SRC:/src" \
    -v "$DEPS:/out" \
    --workdir /src \
    ubuntu:24.04 bash -euc '
        apt-get update -qq
        DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
            build-essential meson ninja-build mingw-w64 mingw-w64-tools \
            glslang-tools python3-mako pkg-config
        BUILD=/out/build-vkd3d-proton-foxhound-55efc
        PREFIX=/out/vkd3d-proton-foxhound-55efc
        if [ -f "$BUILD/build.ninja" ]; then
            meson configure "$BUILD" -Dc_args=-DPATHCCH_NONE=0
        else
            meson setup "$BUILD" --cross-file /src/build-win64.txt \
                --buildtype release --prefix "$PREFIX" --bindir x64 --libdir x64 \
                --strip -Dc_args=-DPATHCCH_NONE=0
        fi
        ninja -C "$BUILD" -j 8 install
    '

printf 'Built DLLs: %s/x64/d3d12.dll and d3d12core.dll\n' "$OUT"
