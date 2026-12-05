# Foxhound on Linux handoff (portable)

Last updated: December 4, 2026. This note records two Linux runs and gives a path-based setup for another machine. Game files and the title BCPack table are supplied separately; they are not part of Foxhound.

> **Newer handoff (2026-12-05):** [`trustno1-linux/`](trustno1-linux/) covers the `kc/trustno1` project
> (LINUX-NVIDIA-VI) on Linux — cross-build or prebuilt release, GE-Proton11-16, the DXC placement fix,
> keyboard input, measured lighting tuning, and the full field notes. Prefer it for a new box; this
> Foxhound note is kept for the older comparisons.

> **Larp:** See [Larp on Linux with visible 3D textures](larp-linux.md) for the verified Larp launch and new-PC setup.

## Run records

### Wine baseline: Foxhound v0.8.3

On December 3, 2026, the Wine 11.22 setup reached the prison yard after Enter at the account picker. The scene was visible at about 5 FPS with some surfaces incomplete. The screenshot from that run was `~/.local/share/foxhound/prison-scene.jpg`; its service log was `~/.local/share/foxhound/run-warmed.log`.

That run used a dedicated Wine prefix, DXVK 3.2, Microsoft's native `d3dcompiler_47`, the X11/PipeWire desktop session, the local BCPack table, `VKD3D_DISABLE_EXTENSIONS=VK_NV_raw_access_chains`, and `VICTORY_FAULT_UNLOCKED=0`. A full title profile was unavailable, so profile-dependent lighting and bake features were off. The verified release was Foxhound v0.8.3 ([release notes](https://github.com/readmet3xt-lab/foxhound/releases/tag/v0.8.3)).

### Proton run: Foxhound v0.8.3.5

On December 4, 2026, Foxhound v0.8.3.5 launched through GE-Proton11-16 and UMU 1.4.4 using Steam Runtime 4, a dedicated Foxhound prefix, and the custom vkd3d-proton DLLs described below. The user confirmed the game was working. The run used `--console series-s`; it did not run a pipeline warm-up.

During first-run work on this host, Foxhound used about 5 CPU cores and 17.6 GiB resident memory. This is an observed startup sample, not a per-machine limit or a guarantee. The host had an RTX 4060 Ti with 16 GiB VRAM, 49 GiB RAM, and 7 CPUs available to the session. Series S is the lower console device profile; it does not cap Linux system RAM.

## Prepare another machine

Use an x86-64 Linux desktop session with a current Vulkan driver, GE-Proton 11-16 (or a compatible GE-Proton 11 build), and UMU (`umu-run`). Launch through UMU so Proton runs inside its Steam Runtime; invoking this GE-Proton build directly with the host's Python did not work. UMU may set up Steam Runtime 4 on its first launch.

Run from the logged-in graphical session so X11 and audio-session variables are available. The provided play script sets `PULSE_SERVER` when a PipeWire Pulse-compatible socket is present. A separate game copy and `bcpack-tables.bin` are required. Put the BCPack table beside `victory.exe`, or set `BCPACK_TABLES` to its path. No `profile.toml` was available for these runs; the layer still starts, but features that need the full title profile remain unavailable.

The release folder must contain the extracted v0.8.3.5 files, including `victory.exe`. `GAME_EXE` is the user's game executable. `PROTONPATH` points at the GE-Proton directory, not its `proton` file.

```bash
export FOX_ROOT="${XDG_DATA_HOME:-$HOME/.local/share}/foxhound"
export FOX_RELEASE_DIR="/path/to/foxhound-v0.8.3.5"
export GAME_EXE="/path/to/game/game_scarlett_master.exe"
export BCPACK_TABLES="$FOX_RELEASE_DIR/bcpack-tables.bin"
export PROTONPATH="/path/to/GE-Proton11-16-x86_64"
export UMU_RUNNER="/path/to/umu-run"   # or leave unset if umu-run is on PATH
export VKD3D_DLL_DIR="$FOX_ROOT/deps/vkd3d-proton-foxhound-55efc/x64"
export FOX_PREFIX="$FOX_ROOT/proton-prefix"
```

From the `gta` directory in this repository:

1. Create the dedicated prefix and install the bundled 64-bit DLLs with `bash foxhound-proton-setup.sh`. The script uses the prebuilt files in this repository by default and places them in `$FOX_PREFIX/pfx/drive_c/windows/system32`, not in the shared Proton runtime. Proton supplies the native `d3dcompiler_47.dll`, which the setup script checks for. UMU also keeps its Steam Runtime under its own user data directory.
2. Start without warm-up with `bash foxhound-proton-play.sh "$GAME_EXE"`.
3. Press **Enter** at the **Player A** account picker. On the first launch, shaders and missing pipelines can compile while playing, so a brief black picture, low frame rate, and missing surfaces are expected. The script intentionally does not run `victory warm`.

To rebuild instead, run `bash build-foxhound-vkd3d-proton.sh`, then set `VKD3D_DLL_DIR="$FOX_ROOT/deps/vkd3d-proton-foxhound-55efc/x64"` before the setup script. That build checks out the exact upstream commit and applies [the ReBAR lock fix](rebar-budget-lock.patch). The Docker build uses Ubuntu 24.04 and defines `PATHCCH_NONE=0` because the MinGW headers in that image omit the zero-valued Windows flag.

The launch script selects the custom `d3d12.dll` and `d3d12core.dll` from the dedicated prefix, enables Proton's native compiler, sets `VKD3D_DISABLE_EXTENSIONS=VK_NV_raw_access_chains`, `VICTORY_FAULT_UNLOCKED=0`, and `VICTORY_BCPACK_TABLES`, then runs `victory.exe run ... --console series-s --execute`.

## Custom vkd3d-proton build

The tested source is upstream vkd3d-proton commit `55efc5324aec1c94387540d77df352a4f0435be3` from [HansKristian-Work/vkd3d-proton](https://github.com/HansKristian-Work/vkd3d-proton). The local ReBAR budget-lock patch prevents a double unlock in memory accounting. The matching prebuilt DLLs, SHA-256 manifest, and LGPL-2.1 license are in [the prebuilt bundle](prebuilt/vkd3d-proton-55efc-x64/README.md). The build script remains available and installs rebuilt DLLs under `$FOX_ROOT/deps/vkd3d-proton-foxhound-55efc/x64`.

Do not install these DLLs into a system-wide Wine or shared Proton directory. The setup script places them in the Foxhound prefix and the launch script selects them for this game. The earlier Wine baseline used DXVK 3.2; the Proton route uses Proton's bundled DXVK and this custom vkd3d-proton for D3D12.

## Logs, caches, and resources

- Proton prefix: `$FOX_PREFIX/pfx`.
- Foxhound caches and logs: the prefix user's `%LOCALAPPDATA%/victory` folder (on the tested prefix, under `pfx/drive_c/users/steamuser/AppData/Local/victory`).
- The historical v0.8.3 Wine warm-up ran with one compiler process and 15 workers. It processed 88,580 recorded pipelines in 29 minutes 31 seconds; 33 produced no host pipeline and no compiler process ended. Its log was `~/.local/share/foxhound/warm.log`. That cache belongs to that version/prefix and is not needed for the no-warm-up Proton launch above.
- Foxhound recommends 32 GiB RAM (16 GiB minimum) and 52 GiB combined RAM/page file. On another machine, check available memory and swap/page-file configuration. The launch scripts set no Foxhound-specific RAM cap.

## Files in this handoff

- [Proton prefix setup](foxhound-proton-setup.sh)
- [Series S launch script (no warm-up)](foxhound-proton-play.sh)
- [vkd3d-proton build script](build-foxhound-vkd3d-proton.sh)
- [ReBAR budget-lock patch](rebar-budget-lock.patch)
- [Prebuilt vkd3d-proton DLLs, license, and hashes](prebuilt/vkd3d-proton-55efc-x64/README.md)
