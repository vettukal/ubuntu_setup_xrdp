# VODKA · GITC Uplift 2.1.0 validation

**One pass crashed during initialization in both tests.** The release is still installed. ReShade now skips its add-on at startup, and the Uplift Enable setting is off. The old DLSSNR Linux add-on remains isolated. [Disabled add-on screenshot](GITC-disabled.png) · [Final configuration](GITC-disabled.ini)

## Test conditions

15 December 2026 UTC. VODKA v0.7.0 Series X, GE-Proton11-16, RTX 5070 Ti, D3D12, 64-bit ReShade 6.8.0. GITC used the original NVIDIA 310.8.0.0 NR model. VODKA used DLSS Native at 2560 × 1440, preset K, with Ray Reconstruction and frame generation off. HDR was requested. The display fell back to SDR, so HDR display quality remains untested.

| Test | Observation | Evidence |
|---|---|---|
| Add-on loaded, NR off | ReShade compiled both shaders. Uplift detected DLAA, color and motion vectors at 2560 × 1440. Gameplay ran. | [Screenshots and measurements](GITC-off/) |
| After DLSS, one pass | At 21:24:02, enabling NR during gameplay caused an access violation shortly after model initialization began. | [ReShade log](After-DLSS.log) · [Crash](After-DLSS-crash.txt) |
| On Present, one pass | At 21:26:25, enabling NR at the player selection screen reproduced the same fault without requiring an active DLSS frame. | [Setup](On-Present-setup.png) · [ReShade log](On-Present.log) · [Crash](On-Present-crash.txt) |

Both logs show the expected model SHA-256, adoption of Proton's loaded NGX core, successful initialization and an ACTIVE session. The last entry in each reports a request for 140.9 MB of model weights. Neither log confirms a completed NR pass. Both call stacks match through frame 16 and report 0xc0000005 at dxgi.dll+0x148512, called through nvapi64.dll and nvngx_dlssnr.dll. The memory request alone does not establish a VRAM shortage. The stack does not establish which component caused the fault.

The next useful debugging step is to identify which loaded DXGI module faulted and compare the Direct3D 12 device and command list used by Uplift with those used by the working Linux add-on during model creation. No compatibility patches or binary changes were made.

## Performance

With the GITC add-on loaded and NR switched off, 31 gameplay samples averaged 39.3 FPS (36–41) and 12,602 MiB of total GPU memory. The earlier DLSSNR Linux samples averaged 38.7 FPS off and 29.8 FPS on. They were recorded in a different scene and session. [Measurement summary](Summary.csv)

The first pass failed, so there are no GITC-on performance, image quality, HUD, motion, two-pass or extended stability results. Keep GITC disabled until further testing.

## Recovery check

After disabling GITC in ReShade, VODKA returned to [gameplay](Gameplay-disabled.png) with 2560 × 1440 DLSS Native. Neither neural rendering add-on nor the NR model appeared in the running process's loaded modules. Both optional shader files still compile and their effects are unchecked. The game was left running. [Launch log](Disabled-launch.log) · [Graphics settings and DLSS confirmation](Disabled-launch-settings.txt)
