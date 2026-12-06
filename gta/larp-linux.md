# Larp on Linux with visible 3D textures

[Windows and Linux runtime map](larp-runtime.html) explains the launch layers and tuning points.

## Working setup on NVIDIA 620 and RTX 5070 Ti

Verified December 6, 2026 on Ubuntu 22.04.5 LTS (x86_64), kernel
`6.8.0-87-generic`, and an NVIDIA GeForce RTX 5070 Ti (16 GiB). Larp completed
shader prewarming, released input after about 11½ minutes from a cold launch,
and was confirmed working in-game.

| Component | Tested version |
| --- | --- |
| NVIDIA driver | `620.73.04`, Ubuntu package `nvidia-driver-620-open=620.73.04-0ubuntu0.22.04.1` |
| Larp | `v1.1.12` Linux/Proton FULL, `linux-test` revision `4ca1490` |
| Proton | `GE-Proton11-16-x86_64`, with its bundled VKD3D-Proton |
| Launcher and runtime | UMU Launcher `1.4.4`, Steam Linux Runtime `steamrt4` |
| Display | GPU-backed X11 desktop, also accessible through Sunshine/Moonlight |

1. Install the open NVIDIA 620 driver from Ubuntu's package repositories if
   the next machine supports it. On the tested Jammy machine, the package came
   from `jammy-updates`/`jammy-security` (Multiverse). Check availability with
   `apt-cache policy nvidia-driver-620-open`. If the tested version is available
   and the machine needs the driver, install it with
   `sudo apt install nvidia-driver-620-open=620.73.04-0ubuntu0.22.04.1` and
   reboot. Verify the loaded version with `nvidia-smi` and check that
   `vulkaninfo --summary` lists the NVIDIA GPU with the same driver version.
2. Install UMU Launcher 1.4.4 and put `umu-run` on PATH. Extract the x86_64 Proton
   archive into your Steam compatibility tools directory. UMU manages
   `steamrt4`. [UMU v1.4.4](https://github.com/Open-Wine-Components/umu-launcher/releases/tag/1.4.4),
   [GE-Proton 11-16](https://github.com/GloriousEggroll/proton-ge-custom/releases/tag/GE-Proton11-16).
3. Extract the complete Linux/Proton FULL package and keep its bundled
   shader replacements, upscaler files, and Linux scripts together. The tested
   `bin/larp.exe` SHA-256 was
   `d9f8c074049fe12aa5414f6dcd5c40ef1d42048773a300bd3947c6fe9ff1b85d`.
   Supply your own game files and point the launcher at
   `game_scarlett_master.exe`. [Larp v1.1.12](https://github.com/gamingwithhomie/larp/releases/tag/v1.1.12).

Run the following from a terminal in the NVIDIA-backed X11 desktop. Adjust the
three installation paths to match your machine. Run Larp setup once per new
prefix with `winetricks` available. The setup script prepares the prefix and
installs the native D3D compiler for host ray tracing.

```bash
export PATH="$HOME/.local/bin:$PATH"
export LARP_HOME="$HOME/.local/share/larp-v1.1.12"
export PROTONPATH="$HOME/.steam/steam/compatibilitytools.d/GE-Proton11-16-x86_64"
larp_dir="$HOME/Games/Larp"
game_exe="$HOME/Games/game/game_scarlett_master.exe"

cd "$larp_dir" || exit
bash linux/setup.sh
```

Launch from the same terminal after setup succeeds.

```bash
LARP_FRAME_GENERATION=off LARP_DSTORAGE_CACHE_GB=12 \
  bash linux/run.sh --no-tail "$game_exe"
```

The run used the launcher's default 60 FPS cap and
`VKD3D_CONFIG=pipeline_library_app_cache`. Frame generation was off at
startup. The 12 GB setting caps the DirectStorage cache specifically. Allow
additional disk space for shaders and pipeline blobs.

- **Display access.** The first attempt from a shell with the wrong X11 cookie
  failed in `dxgi.dll`. On the tested Sunshine host, `DISPLAY=:0` and
  `XAUTHORITY=/etc/X11/.Xauthority-noland` matched the running desktop session.
  Use the values from your own desktop if launching via SSH. Verify access
  first with `xprop -root _NET_CLIENT_LIST`.
- **Cache reset.** A new `LARP_HOME` starts with empty caches. When repeating the
  driver-change test with an existing profile, exit Larp and move its
  `$LARP_HOME/cache` directory aside or remove it. The tested cleanup also
  cleared Proton's `$LARP_HOME/pfx/shadercache` and NVIDIA's
  `~/.cache/nvidia/GLCache` and `~/.nv/ComputeCache`. Preserve
  `$LARP_HOME/data` for saves and settings. Keep the rebuilt cache for later
  starts.
- **Verification.** Tail `$LARP_HOME/play.log`. Look for `adapter=NVIDIA-0`,
  `D3D12 device made`, and `every queued one is made, the title gets its input`.
  Then check that the game responds to input and renders the 3D scene.

## Earlier test on NVIDIA 570 and RTX 4060 Ti

Verified December 5, 2026 on the RTX 4060 Ti (16 GiB), NVIDIA driver 570.124.06, and a seven-vCPU KVM guest. Larp rendered the night street with textured pavement, vehicles, buildings, and light reflections. The F9 overlay showed about 13–15 FPS in the sampled 3D scene, with zero dropped draws in several consecutive log entries. This run verified visible rendering in the intro. It was not a full playthrough or a test on a second machine.

## Match the tested setup

- Use the complete **Larp v1.1.0 Linux/Proton** package from the [Larp releases](https://github.com/gamingwithhomie/larp/releases). The tested binary is from the `linux-test` branch at `833dbb3`. Its SHA-256 is `bec469069fc6b30cff821a32593a52ce646e6d63e4dd9bb14cf7d49575decede`. Keep the package's `bin/shader-replace` and `bin/fsr` folders with the executable.
- Use **GE-Proton11-16** with **UMU 1.4.4** on the normal desktop session. Put `umu-run` on PATH and set `PROTONPATH` to the GE-Proton installation. Run the package's `linux/setup.sh` as your desktop user to prepare a dedicated Larp prefix with native `d3dcompiler_47.dll`. The tested prefix used Proton's VKD3D-Proton and the launcher's default `VKD3D_CONFIG=pipeline_library_app_cache`.
- Supply your own copy of the game. The tested executable was `game_scarlett_master.exe` from the Xbox Series 1.0.2.1 title build, SHA-256 prefix `b99f876b`. The game files are separate from Larp.
- Use a **fresh Larp title data directory** for the initial test, and reuse that directory on later starts to retain the new profile. Keep an existing title data directory and its saves available separately. The shader and pipeline cache can be reused across title profiles with the same renderer configuration.

## Launch

Run from your Linux desktop session, with `umu-run` already on PATH. Replace the example paths. Use absolute paths and a prefix dedicated to Larp.

```bash
larp_dir="$HOME/Games/Larp"
export LARP_HOME="$HOME/Games/LarpData"
export PROTONPATH="$HOME/.local/share/foxhound/proton/GE-Proton11-16-x86_64"
game_exe="$HOME/Downloads/game/game_scarlett_master.exe"

cd "$larp_dir"
./linux/setup.sh

profile_dir="$LARP_HOME/textured-profile"
mkdir -p "$profile_dir"
wine_path() { printf 'Z:'; printf '%s' "$1" | tr '/' '\\'; }

export LARP_DATA_DIR="$(wine_path "$profile_dir")"
export LARP_FSR_PATH="$(wine_path "$larp_dir/bin/fsr")"
export LARP_UPSCALER=fsr
export LARP_FRAME_GENERATION=off
export LARP_FRAME_RATE=60
export LARP_PERF_OVERLAY=1
./linux/run.sh "$game_exe" -- --console series-s
```

The 60 setting is the frame-rate cap. F9 toggles the performance panel. After startup prewarming, press Enter at the Player prompt and wait through the intro until a 3D scene is visible.

## Verify the result

- Check `$LARP_HOME/play.log` for the PC FidelityFX loader and `FSR: the title's upscaler context made`. The tested run reported `runs="3.1.6"`, `max_render=960x544`, and `max_upscale=1920x1080`. The 4.1.1 value on that line refers to the headers.
- The tested warm cache queued about 95,600 entries at startup. That counter includes pipelines using cached data. Input is held until the log reports `every queued one is made, the title gets its input`.
- Judge success by the game image. The original black-screen run could present thousands of draws per frame. The test profile with PC FSR showed real pavement detail, vehicle surfaces, building lights, and reflections.

## What the tests established

The stock Linux launch left the bundled PC upscaler paths unset and fell back to the title's Xbox FSR4 path. In that run, the world was black and the log reported rejected FSR4 compute pipelines. The VKD3D single-queue trial crashed. PC FSR and DLSS each initialized with the existing Larp data directory, then hit the same access violation at title offset `0x5247a9b` before showing a 3D scene.

**The verified combination is a fresh Larp data directory plus bundled PC FSR 3.1.6, Series S mode, and frame generation off.** Both the profile and the upscaler differed from the original black-screen run, so their independent effects remain untested. Preserve the tested combination when bringing up a new PC or trying a new Larp build, then change one setting at a time.

## Shader regression test and corridor lighting — December 6, 2026

Built the same Larp v1.1.0 Linux source revision (`833dbb3`) in a separate worktree with `git revert --no-commit 9a42871`. This reverses the water-mosaic translator change in `larp-shader/src/emit/lower.rs` and `larp-shader/src/ir.rs`. The [upstream lighting report](https://github.com/gamingwithhomie/larp/issues/47) identified the same three rejected compute pipelines we saw on the stock build: `eae3498e6553afa8`, `67353810417f6c19`, and `4e9b58cc637d9272` (D3D12 error `0x80070057`).

The patched build reached the opening prison cell and corridor in GE-Proton11-16 with a fresh Larp profile, Series S, PC FSR 3.1.6, frame generation off, and `LARP_EXPOSURE=0.75`. The run recorded none of those three rejections and reported zero dropped draws in the sampled corridor frames at about 12 FPS. The cell showed stronger direct sunlight on the character's hair and shoulder. **The corridor walls and floor remained too dark.** The revert cleared the observed pipeline failures. It did not restore the expected corridor lighting. Water rendering was not tested and the mosaic may return with the revert.

A test with a copied profile crashed after pressing Enter at the Player prompt. The fresh profile passed that point. This establishes a working route for the test build, while leaving the cause of that crash open.

### Next controlled comparison

Keep the patched binary, Proton version, profile, FSR mode, exposure, and camera angle fixed. Compare the current `VKD3D_CONFIG=pipeline_library_app_cache` run against a launch with `VKD3D_CONFIG=pipeline_library_app_cache,no_descriptor_heap`, after confirming the installed VKD3D-Proton recognizes the latter flag. That keeps the cache-policy flag in both runs. The trustno1 launcher used `no_descriptor_heap`, but its ambient-light changes make its screenshots unsuitable as a one-variable comparison.

Use a separate cache for the experimental launch and wait for prewarm before comparing. Capture the opening cell at the window and the corridor facing the barred gate. Check the near wall and floor brightness, window highlight detail, F9 frame time, and shader rejection or device errors. This comparison is proposed and has not been run.
