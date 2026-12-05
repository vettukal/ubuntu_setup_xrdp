#!/usr/bin/env python3
"""Measure single-thread DRAM copy bandwidth and dependent-read latency on Linux."""
import argparse
import os
from pathlib import Path
import platform
import shutil
import statistics
import subprocess
import tempfile

NATIVE = r"""
#define _POSIX_C_SOURCE 200809L
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static volatile uint64_t sink;

/* Indirection keeps the compiler from removing redundant benchmark copies. */
static void *(*volatile copy_memory)(void *, const void *, size_t) = memcpy;

static double seconds(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts)) exit(2);
    return ts.tv_sec + ts.tv_nsec * 1e-9;
}

static uint32_t random32(uint32_t *state) {
    uint32_t x = *state;
    x ^= x << 13;
    x ^= x >> 17;
    x ^= x << 5;
    return *state = x;
}

int main(int argc, char **argv) {
    if (argc != 3) return 2;
    const size_t bytes = strtoull(argv[1], NULL, 10);
    const unsigned repeats = strtoul(argv[2], NULL, 10);
    unsigned char *src = NULL, *dst = NULL;
    if (posix_memalign((void **)&src, 64, bytes) ||
        posix_memalign((void **)&dst, 64, bytes)) {
        fputs("Unable to allocate benchmark buffers\n", stderr);
        return 2;
    }

    memset(src, 0x5a, bytes);
    memset(dst, 0, bytes);
    copy_memory(dst, src, bytes);
    const size_t copies = bytes >= (1ULL << 30) ? 4 : (4ULL << 30) / bytes;
    for (unsigned trial = 0; trial < repeats; ++trial) {
        double start = seconds();
        for (size_t i = 0; i < copies; ++i) copy_memory(dst, src, bytes);
        double elapsed = seconds() - start;
        sink = dst[bytes - 1];
        /* Count logical source reads and destination writes once each. */
        printf("bandwidth %.6f\n", 2.0 * copies * bytes / (1ULL << 30) / elapsed);
    }
    free(src);
    free(dst);

    /* Place one link on each 64-byte line and make a single shuffled cycle. */
    uint32_t (*links)[16] = NULL;
    const uint32_t count = bytes / sizeof(*links);
    uint32_t *order = malloc((size_t)count * sizeof(*order));
    if (!order || posix_memalign((void **)&links, 64, bytes)) {
        fputs("Unable to allocate latency buffers\n", stderr);
        return 2;
    }
    for (uint32_t i = 0; i < count; ++i) order[i] = i;
    uint32_t state = UINT32_C(0x872b41ce);
    for (uint32_t i = count - 1; i > 0; --i) {
        uint32_t j = random32(&state) % (i + 1);
        uint32_t tmp = order[i];
        order[i] = order[j];
        order[j] = tmp;
    }
    for (uint32_t i = 0; i < count; ++i)
        links[order[i]][0] = order[(i + 1) % count];
    free(order);

    uint32_t current = 0;
    for (uint32_t i = 0; i < count; ++i) current = links[current][0];
    sink = current;
    for (unsigned trial = 0; trial < repeats; ++trial) {
        double start = seconds();
        for (uint32_t i = 0; i < count; ++i) current = links[current][0];
        double elapsed = seconds() - start;
        sink = current;
        printf("latency %.6f\n", elapsed * 1e9 / count);
    }
    free(links);
    return 0;
}
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mib", type=int, default=512,
                        help="working set per buffer in MiB (default: 512)")
    parser.add_argument("--repeats", type=int, default=3)
    parser.add_argument("--cpu", type=int, help="pin the benchmark to this logical CPU")
    args = parser.parse_args()
    if not 1 <= args.mib <= 4096 or not 1 <= args.repeats <= 30:
        parser.error("use 1–4096 MiB and 1–30 repeats")
    if platform.system() != "Linux":
        parser.error("this benchmark requires Linux")
    if args.cpu is not None:
        if args.cpu not in os.sched_getaffinity(0):
            parser.error("the requested logical CPU is unavailable")
        os.sched_setaffinity(0, {args.cpu})
    compiler = next((path for name in ("cc", "gcc", "clang")
                     if (path := shutil.which(name))), None)
    if compiler is None:
        parser.error("install a C compiler, such as GCC or Clang")
    with tempfile.TemporaryDirectory(prefix="ram-benchmark-") as directory:
        source = Path(directory) / "benchmark.c"
        binary = source.with_suffix("")
        source.write_text(NATIVE, encoding="utf-8")
        subprocess.run([compiler, "-O3", "-std=c11", str(source), "-o", str(binary)],
                       check=True)
        result = subprocess.check_output(
            [str(binary), str(args.mib * 1024**2), str(args.repeats)], text=True)
    samples = {"bandwidth": [], "latency": []}
    for line in result.splitlines():
        name, value = line.split()
        samples[name].append(float(value))
    print(f"{platform.platform()} | {args.mib} MiB per buffer | {args.repeats} trial(s)")
    print("Single worker | CPU affinity:", ",".join(map(str, sorted(os.sched_getaffinity(0)))))
    for key, label, unit in (
        ("bandwidth", "Copy bandwidth (read + write)", "GiB/s"),
        ("latency", "Random dependent-read latency", "ns"),
    ):
        values = samples[key]
        trials = ", ".join(f"{value:.2f}" for value in values)
        print(f"{label}: {statistics.median(values):.2f} {unit} (trials: {trials})")


if __name__ == "__main__":
    main()
