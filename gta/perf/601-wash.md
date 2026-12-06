# 601-wash — Performance report

**Host:** 445601  
**Machine ID:** 58827  
**Machine name:** 601-wash  
**Run date:** 2026-12-06

## System

- **CPU:** AMD Ryzen 7 7800X3D 8-Core Processor; this KVM guest exposes 15 logical CPUs.
- **GPU:** NVIDIA GeForce RTX 5070 Ti, 16,303 MiB VRAM.
- **NVIDIA Linux driver:** 620.73.04.
- **System RAM:** 23 GiB. About 19 GiB was available when the CPU and RAM benchmarks ran.
- LARP was closed during the synthetic CPU and RAM benchmarks.

## CPU benchmark

Ran `cpu_render_benchmark.py` with its default workload: 256×192 pixels, 7 spheres, 24 frames per worker, 3 trials. Higher ray throughput is better.

| Workers | Throughput | Trial times |
|---:|---:|---|
| 1 | 0.737 million rays/s | 1.62, 1.57, 1.60 s |
| 15 | 5.894 million rays/s | 3.06, 3.00, 3.00 s |

## RAM benchmark

Ran `ram_benchmark.py` with its defaults: 512 MiB per buffer, 3 trials, single worker.

| Measurement | Median | Trials |
|---|---:|---|
| Copy bandwidth (read + write) | 27.82 GiB/s | 27.01, 27.82, 27.88 GiB/s |
| Random dependent-read latency | 125.16 ns | 125.16, 124.86, 125.22 ns |

## LARP game captures

### Stable scene

A five-minute capture logged 59 frame windows at 60 FPS and 16.7 ms/frame. GPU utilization averaged 25.1%, with a 28% peak. No FPS drop occurred in that scene.

### Slow scene

A separate five-minute capture logged 59 frame windows. FPS averaged 35.0, the median was 32.3, and the minimum was 25.9. Frame time averaged 29.9 ms, with a 31.0 ms median and 36.9 ms p95.

- The busiest game thread averaged 57.8% of one logical CPU and peaked at 94%; another `main` thread peaked at 101% of one logical CPU.
- GPU utilization averaged 84.3%, reached 98% (p95 97%), and averaged 12.8% memory-controller utilization. VRAM use averaged 14,292 MiB and peaked at 14,469 MiB.
- Across the aligned frame windows, higher busiest-thread load tracked slower frames more strongly (correlation `r=0.76`) than GPU utilization did (`r=0.58`). FPS correlations were `r=-0.80` for busiest-thread load and `r=-0.73` for GPU utilization.
- Some slow windows had both high CPU-thread and GPU load. One 28.1 FPS window had the busiest thread at 99.9% while GPU utilization was 48.5%, supporting a CPU-thread limit in that interval. Overall the capture points to a CPU-thread-led mixed limit, not a RAM-bandwidth limit.

These correlations describe what moved together in this run; they do not prove causation.

## GPU benchmark

Ran `glmark2 2021.02` across 33 scenes, fullscreen at the display's 1920×1080 resolution, with vertical-sync throttling disabled.

- **Renderer:** NVIDIA GeForce RTX 5070 Ti/PCIe/SSE2.
- **OpenGL:** 4.6.0 NVIDIA 620.73.04.
- **Score:** 20,612.
- Scene rates ranged from 2,670 to 26,967 FPS; median was 25,400 FPS. The terrain and buffer-update scenes were the slowest.

This is a synthetic OpenGL graphics benchmark, not a direct measurement of LARP's Vulkan/D3D rendering path. The LARP captures above are the workload-specific GPU measurements.
