#!/usr/bin/env python3
"""Fixed-work CPU ray tracing benchmark. Python 3.9+, standard library only."""

import argparse
import math
import multiprocessing as mp
import os
import platform
import statistics
import time

WIDTH = 256
HEIGHT = 192
FRAMES_PER_WORKER = 24
SPHERES = (
    (-1.05, 0.05, 3.4, 0.8),
    (0.62, -0.18, 2.8, 0.6),
    (0.45, 0.73, 4.8, 0.9),
    (-0.1, -0.85, 4.2, 0.55),
    (1.55, 0.28, 5.2, 0.7),
    (-1.7, 0.9, 5.6, 0.55),
    (0.0, -1001.0, 4.0, 1000.0),
)


def render_frames(frame_count):
    checksum = 0
    for frame in range(frame_count):
        offset = (frame % 8) / 120.0
        for row in range(HEIGHT):
            y = (HEIGHT - 2 * row - 1) / WIDTH
            for column in range(WIDTH):
                x = (2 * column + 1 - WIDTH) / WIDTH + offset
                inv_length = 1.0 / math.sqrt(x * x + y * y + 1.0)
                dx, dy, dz = x * inv_length, y * inv_length, inv_length
                distance = math.inf
                surface = None
                for cx, cy, cz, radius in SPHERES:
                    projection = dx * cx + dy * cy + dz * cz
                    discriminant = (
                        projection * projection
                        - (cx * cx + cy * cy + cz * cz - radius * radius)
                    )
                    if discriminant >= 0.0:
                        hit = projection - math.sqrt(discriminant)
                        if 0.0 < hit < distance:
                            distance = hit
                            surface = (cx, cy, cz, radius)
                if surface is None:
                    checksum += 48
                    continue
                cx, cy, cz, radius = surface
                nx = (dx * distance - cx) / radius
                ny = (dy * distance - cy) / radius
                nz = (dz * distance - cz) / radius
                diffuse = max(0.0, -0.48 * nx + 0.64 * ny - 0.60 * nz)
                checksum += int(24 + 210 * diffuse)
    return checksum


def measure(workers, repeats, expected_checksum):
    times = []
    with mp.get_context("spawn").Pool(workers) as pool:
        pool.map(render_frames, [1] * workers, chunksize=1)
        for _ in range(repeats):
            start = time.perf_counter()
            checksums = pool.map(
                render_frames, [FRAMES_PER_WORKER] * workers, chunksize=1
            )
            times.append(time.perf_counter() - start)
            if any(value != expected_checksum for value in checksums):
                raise RuntimeError("Render checksums differ between workers")
    elapsed = statistics.median(times)
    rays = workers * FRAMES_PER_WORKER * WIDTH * HEIGHT
    return rays / elapsed / 1_000_000, times


def main():
    available = len(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else (
        os.cpu_count() or 1
    )
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workers", type=int, default=available)
    parser.add_argument("--repeats", type=int, default=3)
    args = parser.parse_args()
    if args.workers < 1 or args.repeats < 1:
        parser.error("--workers and --repeats must be positive")
    print(f"{platform.platform()} | Python {platform.python_version()} "
          f"({platform.python_implementation()}) | {available} logical CPUs", flush=True)
    print(f"{WIDTH}x{HEIGHT}, {len(SPHERES)} spheres, {FRAMES_PER_WORKER} frames "
          "per worker. Higher million rays/s is better.", flush=True)
    checksum = render_frames(FRAMES_PER_WORKER)
    print(f"Checksum per worker: {checksum}", flush=True)
    for workers in dict.fromkeys((1, args.workers)):
        rate, times = measure(workers, args.repeats, checksum)
        durations = ", ".join(f"{value:.2f}" for value in times)
        print(f"{workers:>2} worker(s): {rate:.3f} million rays/s "
              f"(trial seconds: {durations})", flush=True)


if __name__ == "__main__":
    mp.freeze_support()
    main()
