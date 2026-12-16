# Phase 4B · Proton / ReShade Direct3D 12 compatibility fix

**Status: implemented and validated on the isolated installation for both After DLSS and On Present.** The normal VODKA installation was not modified, its file hashes still match the Phase 4A snapshot, and the normal VODKA play service was relaunched afterwards.

## 1. What changed

GITC 2.1.0 was built from the public tag (`82db951`, build id reported as `2.1.0+82db951-dirty`) with Microsoft C++ Build Tools 19.44.35230 through the `msvc-wine` workspace and debug symbols (`RelWithDebInfo`). The source tree is `work/phase4b/GITC-Uplift`.

Under Wine/Proton with ReShade 6.8, NGX and GITC now stay on ReShade's device/descriptor ownership model:

- **ReShade proxy device detected** via the `2523AFF4-978B-4939-BA16-8EE876A4CB2A` private data pointer ReShade stores on the native `ID3D12Device` (`src/nr/proton_d3d12.hpp`).
- **NR objects built on the proxy device**: `DeviceContext::Create` now passes ReShade's `D3D12Device` proxy to the timeline, `RealHost`, NR pipeline, colour pipeline and `Snippet::Bind` / `Init_Ext`. GITC's own descriptor heaps are therefore ReShade-wrapped, and its resource-view creation and descriptor accesses use the wrapped handles consistently. `Snippet::ShutdownD3D12Core` also uses the same proxy device.
- **After DLSS / Before upscaling / motion copy** record on ReShade's **proxy game command list** for the same underlying native list. `Recording` guards validate the native/proxy relationship before NGX calls. GITC's own compute-state tracking skips its own recording through that proxy list, so its state replay is unaffected.
- **On Present** can no longer use ReShade's internal immediate list directly, because that list is created on the native device and has no COM proxy object. A dedicated ReShade proxy command list is now created through the proxy device (`ProtonPresentList`): its own three-allocator/fence ring, recording through the proxy list, and submission on the present queue at the end of `DeviceContext::Run` (keeping the trigger point's place relative to ReShade's frame work). Barriers for the Present target are emitted on this proxy list. Its Close/Reset use the unwrapped native list to avoid re-entering add-on events while the add-on lock is held.
- **Non-Proton paths are unchanged**: without Wine or without a ReShade proxy device, the original native-device and native-list paths are used.

Modified files (archived in `outputs/Phase-4B/source-modified/`):

- `src/nr/proton_d3d12.hpp` (new)
- `src/nr/real_host.{hpp,cpp}`
- `src/nr/snippet.cpp`
- `src/addon/device_context.{hpp,cpp}`
- `src/addon/command_list_tracker.{hpp,cpp}`
- `src/addon.cpp`
- `src/sources/after_dlss_source.{hpp,cpp}`
- `src/sources/pre_sr_source.cpp`

## 2. Build artifacts

Final build (in `outputs/Phase-4B/build/`):

| File | SHA-256 |
|---|---|
| `gitc-uplift.addon64` | `9512ea5dc3adde3c5c8e1d01ec6cce1d3919cc3f22d77ab4459df1d6e94a0dc8` |
| `gitc-uplift-helper64.exe` | `af7d16fb19ad44b26862efebfde32b95583c9b2ab9f749b3bfe4f930ef1afd31` |

Build command/workspace: `work/phase4b/rebuild.sh`; build directory `work/phase4b/build`; PDB beside the deployed test add-on.

## 3. Isolated validation

Test installation: `work/phase4b/diag` (copied prefix/data, add-on deployed only there). The normal VODKA install was closed during tests and relaunched afterwards.

### After DLSS (final build `9512ea5d…`)

In actual gameplay (user advanced the test window past player selection), the log shows the game's first DLSS evaluate, placement switch and successful NR creation/evaluation on the proxy list:

```text
23:11:47:218 [Uplift] First DLSS evaluate: Direct3D 12, DLSS-SR (DLAA), ...
23:11:47:397 [Uplift] Placement: after DLSS (DLAA, 2560x1440 -> 2560x1440)
23:12:34:242 [Uplift] Enabled set to 1 in ReShade.ini
23:12:34:733 [Uplift] session OFF -> LOADING
23:12:34:817 [Uplift] session LOADING -> ACTIVE
23:12:34:841 [Uplift] Proton NR: recording list 0xd7445b20 with proxy device 0x416b85c0 (no separate ReShade wrapper)
23:12:34:841 [NGXCG2R::CreateFeature:855] DLSSNR: CreateFeature begin requested resolution 2560x1440
23:12:35:305 [NGXCG2R::CreateFeature:936] DLSSNR: Created feature 1 ...
23:12:35:305 [Uplift] NR feature created 2560x1440 (D3D12, preset request 1, handle 0xdc460ca0)
23:12:35:308 [Uplift] NR diagnostic: enabled D3D12 evaluation recorded (NGX 0x00000001, ...)
23:12:35:308 [Uplift] NR trigger: after DLSS
23:12:35:308 [Uplift] evaluate: NR applied after DLSS, 1 pass(es)
```

Seven traced frames reported `NR applied after DLSS`, followed by more than 60 seconds of continued gameplay with diagnostic totals advancing, completion tokens stamped (`stamped 1936 by their thread`, `2 outstanding` at the end of the excerpt), `failed 0`, and no `crashes.log`. The copied full test log is `outputs/Phase-4B/after-dlss-ReShade.log`.

### On Present (final build `9512ea5d…`)

At the title/player-selection screen with the isolated config set to `Source=2`, the same build logged:

```text
23:03:04:470 [Uplift] DLSS diagnostic context ... Placement: Present ...
23:03:04:549 [Uplift] Proton NR: recording list 0x484195d0 with proxy device 0x416b8a70 (no separate ReShade wrapper)
23:03:04:549 [NGXCG2R::CreateFeature:855] DLSSNR: CreateFeature begin requested resolution 2560x1440
23:03:05:053 [NGXCG2R::CreateFeature:936] DLSSNR: Created feature 1 ...
23:03:05:053 [Uplift] NR feature created 2560x1440 (D3D12, preset request 1, handle 0xd0f71bf0)
23:03:05:057 [Uplift] NR diagnostic: enabled D3D12 evaluation recorded (NGX 0x00000001, ...)
23:03:05:057 [Uplift] NR trigger: before effects
23:03:05:150 [Uplift] frame 125: NR applied at before effects, 1 pass(es)
```

Eight traced frames applied NR; the process stayed alive with diagnostic totals advancing for over 30 seconds and no crash dump. (The Present run's raw ReShade log was overwritten when the isolated harness was cleared for the subsequent After DLSS run; the excerpt above is from that run's terminal log.)

### Intermediate failures fixed during Phase 4B

Two intermediate patched builds narrowed the remaining requirements:

1. Proxy device with the native game list crashed in `dxgi.dll+0x13626d` during `CreateFeature` — NGX followed the list's `GetDevice` back to the native device. Fixed by recording on the ReShade proxy list.
2. Proxy command list with GITC resources/heaps still created on the native device crashed in `dxgi.dll`/`d3d12core.dll` on `SetDescriptorHeaps` (ReShade unwraps proxy heaps). Fixed by building NR's objects through the proxy device too.
3. Deferring the separate Present proxy-list submission until the next `execute_command_list` event preserved neither order nor state and caused a GPU hang after four frames (`LARP_CARD_WAIT_BOUND_S`). Fixed by submitting the Present proxy list at the end of `DeviceContext::Run` at the trigger point.

## 4. Normal installation

- `sha256sum -c outputs/installed.sha256` from `/home/user/Code/vodka`: all 9 entries OK.
- `dxgi.dll` and `ReShade.ini` still match the pre-Phase-4A hashes.
- The normal VODKA service was relaunched (`vodka-play.service` active).
- The patched add-on/helper are **not installed** into the normal VODKA directory yet; they exist in `outputs/Phase-4B/build/` and in the isolated `work/phase4b/diag/test` directory.

## 5. Follow-up

To apply to normal VODKA, deploy `outputs/Phase-4B/build/gitc-uplift.addon64` and `gitc-uplift-helper64.exe` into `/home/user/Code/vodka` (plus the PDB only for diagnostics) and enable GITC in ReShade if desired. Before that, a longer gameplay run on the Present placement and any HUD-less/Before-FG paths would be prudent; the bridge (D3D11/D3D10) paths are outside this fix and were not exercised by the Direct3D 12 game tests.
