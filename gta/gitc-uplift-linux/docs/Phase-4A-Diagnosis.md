# Phase 4A · GITC crash diagnosis

**Both GITC tests failed inside the local ReShade 6.8.0 DLL while converting a D3D12 descriptor for CUDA.** The failure happens during neural rendering feature creation, before the first neural rendering evaluation. The leading explanation is that GITC supplies a native device and native descriptor while ReShade expects a handle from one of its own wrapped descriptor heaps.

## Evidence from three isolated runs

On 15 December 2026 I ran VODKA v0.7.0 in a separate directory with a copied Proton prefix and game data. Each run used the same RTX 5070 Ti, NVIDIA driver 620.73.04, GE-Proton11-16, VKD3D-Proton 3.2.0, DXVK-NVAPI 0.9.3, ReShade 6.8.0.2155 and NVIDIA NR 310.8.0.0. The model matched byte for byte. The tests used one full-resolution 2560 × 1440 pass. Trace logging was enabled, so these runs measure correctness only. [Binary hashes](binaries.sha256)

| Run | ReShade device | Device passed to NVAPI on the compared call | Outcome |
|---|---|---|---|
| [GITC On Present](present-evidence.txt) at player selection | 0x416b7450 | 0x42b60080 | The first non-null request crashed. |
| [GITC After DLSS](after-evidence.txt) in gameplay | 0x416ee930 | 0x42b60080 | Eight requests on the wrapper succeeded. The first one on GITC's device crashed. |
| [DLSSNR Linux](control-evidence.txt) in gameplay | 0x416d6670 | 0x416d6670 | All 13 non-null requests returned OK. Neural feature creation and evaluation succeeded. |

Compare addresses **within each row**. Addresses can recur across launches. Counts cover the entire trace per process and exclude null capability probes. The control count includes ordinary DLSS requests. The evidence files show the full request sequence and selected log excerpts.

## Where execution stopped

1. Both new minidumps record exception 0xc0000005 at 0x6ffff9768512. The dump module lists, live maps and Wine exception logs agree. Both app-local copies of dxgi.dll loaded at 0x6ffff9620000, giving **ReShade +0x148512**. The System32 DXGI ranges were separate.
2. In each failing thread, the last NVAPI entry was `NvAPI_D3D12_GetCudaIndependentDescriptorObject`. The preceding UAV capture completed. This descriptor request never returned. The [DXVK-NVAPI device implementation](https://github.com/jp7677/dxvk-nvapi/blob/v0.9.3/src/nvapi/nvapi_d3d12_device.cpp#L192-L197) dispatches the request to the VKD3D device extension.
3. [ReShade's CUDA hook](https://github.com/crosire/reshade/blob/v6.8.0/source/d3d12/d3d12_extensions.cpp#L57-L69) translates the CPU descriptor before forwarding it. The faulting instruction and captured inputs match the heap lookup and original-base read in [ReShade's conversion routine](https://github.com/crosire/reshade/blob/v6.8.0/source/d3d12/d3d12_impl_device.cpp#L2325-L2331). The installed release has no matching debug symbols available here. The module and offset are confirmed, while the source line is a high-confidence match.
4. Applying ReShade's handle format to the two failing descriptors produces apparent heap indices 486241 and 507497. The working control used indices 10 and 12. The last NVIDIA log message about a weight allocation does not establish a VRAM failure.

## What differs and what to test next

[GITC creates the NR context from the native device](https://github.com/ghostinthecamera/GITC-Uplift/blob/v2.1.0/src/addon.cpp#L2971-L2985). The device printed by [GITC's context log](https://github.com/ghostinthecamera/GITC-Uplift/blob/v2.1.0/src/addon/device_context.cpp#L872-L875) matched the failing NVAPI device in both processes. Its [After DLSS path](https://github.com/ghostinthecamera/GITC-Uplift/blob/v2.1.0/src/addon/command_list_tracker.cpp#L238-L243) uses a native command list. The [Linux control](https://github.com/RianGoossens/reshade-dlss5-linux/blob/b3a9008913990f108be330744620616cf68e2e17/src/nr_runner.hpp#L916-L932) obtains its device from the intercepted command list. The available traces show the initial DLSS list but do not directly identify every list and heap used internally during NR creation.

For Phase 4B, first reproduce with a symbolized 64-bit build. Log device, command-list and heap ownership at NR initialization and creation. Test a consistent ReShade-wrapped device and matching list on the After DLSS path, keeping the driver, model and resolution fixed. Validate that the first descriptor request returns OK, creation completes, and frames evaluate correctly. On Present needs its own validation because its command list comes from a different path. No compatibility patch was applied in Phase 4A.

Raw dumps and verbose logs remain local in the private work/phase4a directory. The attached evidence includes only diagnostic excerpts and module ranges.
