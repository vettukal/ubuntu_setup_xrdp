# VODKA · GITC Uplift 2.1.0

Installed on 15 December 2026. Both Phase 3 tests crashed on activation. GITC is installed and disabled in ReShade. VODKA returned to gameplay with DLSS Native. See the [Phase 3 report](Phase-3/Results.md).

## Before installation

| DLSSNR Linux | Mean FPS | FPS range | Mean GPU memory | Peak GPU memory | Screenshots and samples |
|---|---:|---:|---:|---:|---|
| Off | 38.7 | 34–42 | 15,478 MiB | 15,623 MiB | [NR off](Baseline/NR-off/) |
| On, one pass | 29.8 | 25–34 | 15,658 MiB | 15,883 MiB | [NR on](Baseline/NR-on/) |

Each set includes three 2560 × 1440 screenshots and 31 readings over about 37 seconds. FPS comes from VODKA's window title. GPU memory from nvidia-smi covers the whole RTX 5070 Ti (16,303 MiB total). The camera moved during gameplay and screenshots can affect timing. These readings cannot isolate the cost of neural rendering. The original off toggle was restored.

VODKA v0.7.0 Series X ran through GE-Proton11-16 with ReShade 6.8.0, DLSS Native, a 60 FPS cap, Reflex Boost, frame generation off and Ray Reconstruction forced off. The display fell back to SDR although HDR was requested. DLSSNR Linux had one full-resolution pass, intensity 0.56 and style 2. See [ReShade settings](Baseline/ReShade.ini), [launch environment](Baseline/local.env), [title settings](Baseline/settings.ini) and [original hashes](Baseline/before.sha256).

## Deployment

The [official release](https://github.com/ghostinthecamera/GITC-Uplift/releases/tag/v2.1.0) ZIP and checksum file matched GitHub's SHA-256 digests. All packaged files passed the [upstream checksums](GITC-upstream.sha256). The add-ons, helper, shaders and model were checked again after installation. See [installed hashes](installed.sha256).

The VODKA executable folder is ReShade's default search directory. It now contains both upstream add-on architectures, the helper, Uplift.fx and UpliftMask.fx. The 64-bit game uses the 64-bit add-on. GITC-Uplift/nvngx_dlssnr.dll is the original 310.8.0.0 model. The old add-on, forwarder and root model are outside the installation. ReShade.ini, dxgi.dll, the DLSS folder and title settings are unchanged.

The standard shortcut still requests ReShade and forces Ray Reconstruction off. VODKA_RESHADE=0 omits the DXGI override independently. VODKA_RR accepts off, on or saved. VODKA_DLSSNR=0 retains the legacy defaults of skipping the override and using saved RR. It does not switch back to the Linux add-on.

## Rollback

Close VODKA fully. Run this in a terminal to restore the previous add-on, forwarder, root model, ReShade.ini and launch scripts. The script archives the displaced GITC files and configuration. It leaves game saves, the Proton prefix and title settings alone.

```sh
python3 ~/.local/state/vodka/backups/pre-gitc-20261215-2111/Restore-DLSSNR.py
```

Keep the backup directory containing this script. The --verify option checks all 14 original files without changing anything. A separate test installation was deployed and restored, then compared byte-for-byte with the snapshot.
