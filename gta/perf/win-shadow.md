# win-shadow — CPU performance report

**Run date (local):** 2026-12-18

## System

- **CPU:** AMD EPYC 7543P 32-Core Processor. Windows reports 4 cores and 8 logical CPUs available to the system.
- **OS:** Windows 11 Home, build 26300.
- **Python:** CPython 3.12.10.

## CPU benchmark

Ran `python gta/cpu_render_benchmark.py` with the default workload of 256×192 pixels, 7 spheres, 24 frames per worker, and 3 trials. The checksum was `124682259` per worker. Higher throughput is better.

| Workers | Throughput | Trial times |
|---:|---:|---|
| 1 | 0.553 million rays/s | 2.16, 2.13, 2.13 s |
| 8 | 2.413 million rays/s | 3.87, 3.95, 3.91 s |

## Comparison with 601-wash

| Run | win-shadow | 601-wash | win-shadow difference |
|---|---:|---:|---:|
| 1 worker | 0.553 million rays/s | 0.737 million rays/s | 25.0% lower |
| All available workers | 2.413 million rays/s (8) | 5.894 million rays/s (15) | 59.1% lower |

The all-worker run measures throughput with each system's available CPUs. The [601-wash baseline](601-wash.md) used a Ryzen 7 7800X3D in a Linux guest.

