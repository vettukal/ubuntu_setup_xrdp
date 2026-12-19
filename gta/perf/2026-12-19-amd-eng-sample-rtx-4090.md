# AMD engineering sample VM with RTX 4090

**Run date** 2026-12-19, 02:24–02:25 UTC

## System

- CPU model reported by the guest is `AMD Eng Sample: 100-000000053-04_32/20_N`. KVM exposes 30 logical CPUs.
- The guest reported 2.00 GHz in `/proc/cpuinfo`. Actual host core clocks were unavailable.
- GPU is an NVIDIA GeForce RTX 4090 with 24,564 MiB VRAM and driver 620.73.04.
- System RAM is 49 GiB. The OS is Ubuntu 22.04.5 LTS with Linux 6.8.0-87-generic and CPython 3.10.12.

## CPU benchmark

Vodka and LarpCity were closed during both runs. The [CPU ray tracer](../cpu_render_benchmark.py) used its defaults of 256×192 pixels, 7 spheres, 24 frames per worker, and 3 timed trials per worker count. Each invocation also runs the single-worker test. All workers passed the checksum check with 124682259.

Run from the repository root.

```bash
python3 gta/cpu_render_benchmark.py --workers 15
python3 gta/cpu_render_benchmark.py --workers 30
```

| Invocation | Workers | Median throughput (million rays/s) | Trial times (s) |
|---|---:|---:|---|
| `--workers 15` | 1 | 0.261 | 4.55, 4.52, 4.53 |
| `--workers 15` | 15 | 3.662 | 4.68, 4.88, 4.83 |
| `--workers 30` | 1 | 0.257 | 4.61, 4.52, 4.59 |
| `--workers 30` | 30 | 7.027 | 5.64, 4.98, 5.04 |

## Comparison with the Ryzen 7 7800X3D server

| Workers | AMD engineering sample (million rays/s) | Ryzen 7 7800X3D (million rays/s) | Engineering sample vs. 7800X3D |
|---:|---:|---:|---:|
| 1 | 0.261 | 0.737 | 65% slower |
| 15 | 3.662 | 5.894 | 38% slower |
| 30 | 7.027 | — | — |

The comparison uses the same ray-tracing workload and worker counts from the [601-wash performance report](601-wash.md). That report does not record the Python version. The lower single-worker result makes CPU-bound game work a plausible contributor to low frame rates. Identifying the actual bottleneck during play requires an in-game capture of frame times, CPU threads, and GPU utilization.
