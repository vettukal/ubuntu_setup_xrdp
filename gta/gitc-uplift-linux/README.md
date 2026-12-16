# GITC Uplift 2.1.0 on Linux / Proton

Working Direct3D 12 compatibility fix for **GITC Uplift** (v2.1.0, `82db951`) with **ReShade 6.8.0.2155** under **GE-Proton / Wine** and **VODKA**.

The original add-on crashes in ReShade's CUDA descriptor conversion during neural feature creation on Linux because GITC supplies NVIDIA the native D3D12 device and native descriptor handles while ReShade expects its own wrapped device and encoded descriptor handles. The patched add-on keeps GITC, NGX and ReShade on one consistent device/descriptor ownership model.

## Validated result

Isolated test installation with VODKA v0.7.0, GE-Proton11-16, ReShade 6.8.0.2155, VKD3D-Proton 3.2.0, DXVK-NVAPI 0.9.3, NVIDIA driver 620.73.04, RTX 5070 Ti, NR model 310.8.0.0:

- **After DLSS (gameplay):** `NR feature created 2560x1440`, `NGX 0x00000001`, `NR trigger: after DLSS`, seven traced `NR applied after DLSS` frames, continued gameplay >60 seconds with completion tokens advancing, no crash dump.
- **On Present (title/player selection):** `NR feature created 2560x1440`, `NGX 0x00000001`, `NR trigger: before effects`, eight traced `NR applied at before effects` frames, stable >30 seconds, no crash dump.
- **Normal VODKA:** also confirmed loading the patched build and logging successful `CreateFeature` / `EvaluateFeature` on Present placement with GITC enabled.

Full evidence is in `docs/`, `evidence/`, and the patched binaries are in `build/`.

## What is fixed

On Wine/Proton with ReShade 6.8:

1. **ReShade device proxy detection.** GITC reads ReShade's non-owning proxy pointer from the native `ID3D12Device` private data (`2523AFF4-978B-4939-BA16-8EE876A4CB2A`).
2. **NR built on ReShade's device proxy.** `DeviceContext::Create`, the timeline, `RealHost`, NR pipeline, colour pipeline, descriptor heaps and `Snippet::Bind` / `Init_Ext` all use ReShade's `D3D12Device` proxy, so GITC's descriptor heaps and handles are wrapped consistently with ReShade. `ShutdownD3D12Core` uses the same proxy device.
3. **After DLSS / Before upscaling / motion copy** record through ReShade's **proxy game command list** for the same underlying native list. A `Recording` guard validates the native/proxy relationship before NGX calls, and GITC's own compute-state tracking skips its own recording through that list.
4. **On Present** uses a dedicated `ProtonPresentList` created through the proxy device: three allocators + fence ring, recording through the ReShade proxy command list, target barriers on that list, and submission on the present queue at the end of `DeviceContext::Run`. ReShade's internal immediate list is native-only and has no COM proxy, which is why the separate proxy list is required.
5. **Non-Proton paths are unchanged.** Without Wine or without a ReShade proxy device, the original native-device/native-list path is used.

Source changes are in `source-gitc-uplift/` (the full modified working tree is included; `.git` metadata is intentionally not archived). Notable files:

- `src/nr/proton_d3d12.hpp` (new: proxy detection, recording guard, `ProtonPresentList`)
- `src/nr/real_host.{hpp,cpp}`
- `src/nr/snippet.cpp`
- `src/addon/device_context.{hpp,cpp}`
- `src/addon/command_list_tracker.{hpp,cpp}`
- `src/addon.cpp`
- `src/sources/after_dlss_source.{hpp,cpp}`
- `src/sources/pre_sr_source.cpp`

`patch/new-header-proton_d3d12.patch` is the new header's diff; the full source tree already contains all other edits.

## Folder map

| Path | Contents |
|---|---|
| `build/` | Patched `gitc-uplift.addon64`, `gitc-uplift-helper64.exe`, matching `gitc-uplift.pdb`, `SHA256SUMS.txt` |
| `source-gitc-uplift/` | Full modified GITC 2.1.0 source tree including fetched third-party dependency files |
| `reference/reshade-dlss5-linux/` | Working Linux add-on reference source that established the proxy-device/command-list model |
| `reference/reshade-6.8-source-slices/` | ReShade source files inspected during diagnosis |
| `reference/vodka-linux/` | VODKA Linux launcher scripts and docs from this machine |
| `config/` | Working normal `ReShade.ini`, isolated After DLSS `ReShade.ini`, prior config, `VODKA-local.env` |
| `docs/` | Phase 3/4A/4B reports, diagnosis, history, checksums |
| `evidence/` | After DLSS ReShade log, isolated settings, Phase 4A evidence files |
| `scripts/` | Build/deploy/test/capture scripts and logs captured on this machine (reference copies; hardcoded paths from this machine) |
| `rollback-normal-backup/` | Old normal GITC add-on/helper and `ReShade.ini` from before patched install |

## New-machine installation

1. Have a working Linux VODKA/LARP setup with:
   - GE-Proton11-16 (or compatible Proton)
   - ReShade 6.8 `dxgi.dll` loaded by VODKA (`WINEDLLOVERRIDES=dxgi=n,b`)
   - GITC's NVIDIA model at `$VODKA/GITC-Uplift/nvngx_dlssnr.dll` (`310.8.0.0`; not bundled here because it is an NVIDIA file)
   - `Uplift.fx`, `UpliftMask.fx`, and `gitc-uplift.addon32` from the GITC v2.1.0 release if not already present.
2. Close VODKA fully.
3. Copy the patched binaries from `build/` into the VODKA directory:
   ```bash
   VODKA="$HOME/Code/vodka"   # adjust to the new machine
   cp build/gitc-uplift.addon64 "$VODKA/gitc-uplift.addon64"
   cp build/gitc-uplift-helper64.exe "$VODKA/gitc-uplift-helper64.exe"
   ```
   Optional: copy `build/gitc-uplift.pdb` beside them for crash symbolization.
4. In `$VODKA/ReShade.ini`:
   - remove any `DisabledAddons=GITC Uplift@gitc-uplift.addon64` line, and
   - under `[Uplift]` set `Enabled=1` and `StartEnabled=1`.
   - `Source=2` selects On Present. Use `Source=1` (After DLSS) or `Source=0` (Auto) in the overlay/ini for DLSS placements.
5. Start VODKA via the normal desktop shortcut or `play-desktop.sh`. Open the ReShade overlay with **Home**; the **GITC Uplift** tab should be present.
6. Confirm from `$VODKA/ReShade.log`:
   ```text
   Proton NR: building NR on ReShade device proxy ...
   Proton NR: binding NGX to ReShade device proxy ...
   Proton Present: recording list ...
   NR feature created 2560x1440 ...
   NR diagnostic: enabled D3D12 evaluation recorded (NGX 0x00000001, ...)
   NR trigger: before effects
   ```
   For After DLSS, `NR trigger: after DLSS` and `evaluate: NR applied after DLSS` should appear once in gameplay.

## Crash / log capture on the new machine

Paths used by this setup:

- ReShade log: `$VODKA/ReShade.log`
- VODKA launcher/game stdout: `~/.local/state/vodka/play.log`
- VODKA crash log (if present): `~/.local/share/vodka/data/7952987A/crashes.log`
- Game process maps: `/proc/<vodka pid>/maps`

`scripts/live_watch.sh` is the reference watcher used here; it copies ReShade/play/crash logs, process maps, ReShade.ini, GPU/service state and dmesg into a timestamped capture folder on crash, GPU-relay failure, new `crashes.log`, or session exit. Its paths are hardcoded for this machine—adjust `v`, `state`, `data`, and `root` before use. On crash, record the crashing module/offset and keep `build/gitc-uplift.pdb` for symbol matching.

## Build from source

The prebuilt binaries are in `build/`; to rebuild:

- Source: `source-gitc-uplift/`
- The original build used MSVC 19.44 (`cl`, Windows SDK 10.0.26100, `cmake` + `ninja`) via an `msvc-wine` workspace, `RelWithDebInfo`, x64 target.
- Reference build scripts/logs are in `scripts/`: `fetch-deps.reference.sh`, `rebuild.reference.sh`, `configure.log`, `build.log`, `install.log`, `vs.log`, `wine.log`.
- Required third-party headers are already present under `source-gitc-uplift/third_party/_deps/` (ReShade, MinHook, ImGui, DLSS, Vulkan).
- The resulting DLL is `gitc-uplift.addon64`; helper is `gitc-uplift-helper64.exe`.

## Rollback

- `rollback-normal-backup/` contains the original `gitc-uplift.addon64`, `gitc-uplift-helper64.exe`, and `ReShade.ini` from before the patched install.
- To restore old normal GITC:
  ```bash
  cp rollback-normal-backup/gitc-uplift.addon64.old "$VODKA/gitc-uplift.addon64"
  cp rollback-normal-backup/gitc-uplift-helper64.exe.old "$VODKA/gitc-uplift-helper64.exe"
  cp rollback-normal-backup/ReShade.ini.before-patched "$VODKA/ReShade.ini"
  ```
  (Close VODKA first.)
- To return to the pre-GITC DLSSNR Linux setup, use `scripts/Restore-DLSSNR.py` with the backup directory from `~/.local/state/vodka/backups/pre-gitc-*` on the original machine.

## Known scope / notes

- The NVIDIA model (`nvngx_dlssnr.dll`, ~166 MB) is not included; copy it from the new machine's GITC/vendor location to `$VODKA/GITC-Uplift/`.
- Normal VODKA on the source machine was tested with VODKA's patched build and log capture; Present was validated in isolated title/player selection and After DLSS in isolated gameplay. Longer Present gameplay, HUD-less, Before-FG and D3D11/D3D10 bridge paths were not separately exercised.
- Original installation checksums are recorded in `docs/installed-before-patch.sha256` and `build/SHA256SUMS.txt`.
