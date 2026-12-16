#!/bin/bash
set -euo pipefail
dev="/home/user/Documents/Codex/2026-12-15/ok-so-reshade-is-installed-in/work/phase4b"
export PATH="$dev/local/usr/bin:$dev/pip/cmake/data/bin:$dev/msvc/bin/x64:$PATH"
export LD_LIBRARY_PATH="$dev/local/usr/lib/x86_64-linux-gnu:${LD_LIBRARY_PATH:-}"
export WINEPREFIX="$dev/wine-tools"
export WINEDEBUG=-all
cd "$dev/GITC-Uplift"
cmake --build ../build -j 4
