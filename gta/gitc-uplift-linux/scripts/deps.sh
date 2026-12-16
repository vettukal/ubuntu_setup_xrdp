#!/bin/bash
set -euo pipefail
target=$PWD/GITC-Uplift/third_party/_deps
mkdir -p "$target"; cd "$target"
fetch_git() {
 local name=$1 url=$2 ref=$3; shift 3
 git init -q "$name"
 git -C "$name" sparse-checkout set --no-cone "$@"
 git -C "$name" -c protocol.version=2 fetch -q --depth=1 --filter=blob:none "https://github.com/$url.git" "$ref"
 GIT_LFS_SKIP_SMUDGE=1 git -C "$name" checkout -q FETCH_HEAD
 echo "$name $(git -C "$name" rev-parse HEAD)"
}
fetch_git reshade crosire/reshade v6.0.0 /include/
fetch_git minhook TsudaKageyu/minhook "$(git -C reshade rev-parse HEAD:deps/minhook)" /include/ /src/ /LICENSE.txt
fetch_git imgui ocornut/imgui "$(git -C reshade rev-parse HEAD:deps/imgui)" /imgui.h /imconfig.h /LICENSE.txt
fetch_git dlss NVIDIA/DLSS 374959484e79a640feaba44c93ac8cfb0a03f5b5 /include/
fetch_git Vulkan KhronosGroup/Vulkan-Headers v1.4.321 /include/
