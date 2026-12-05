# GTA on Linux — `victory-linux-nvidia` (the `linux` branch, a.k.a. cool_fox)

This folder is a self-contained kit to run the same Xbox title on a fresh Linux
box with the performance we measured (about **60% faster than the Foxhound
build**, see *Results*). It captures the build, the launch setup, the tuned
settings, and everything we learned — including what to avoid.

The runtime is a **Windows** program. On Linux it runs under **Wine/Proton +
vkd3d-proton** (D3D12) + **DXVK** (dxgi). This is *not* the unified-memory
`Kowalski` branch; that one is faster still but blocked by the driver (see
*Why not Kowalski*).

---

## What this is

- Repo: <https://github.com/dfmbrollins/victory-linux-nvidia>, branch **`linux`**
  (based on `cool_fox`). Tested commit: **`70e32fb`**.
- It is the VIctory Xbox Series runtime, cross-compiled to a Windows PE and run
  under Wine, tuned specifically for **NVIDIA RTX** cards (32-lane waves).
- Game files are **not** included. You need your own dump folder containing
  `game_scarlett_master.exe` and `shaders.rpf`.

---

## Requirements

| | |
|---|---|
| GPU | NVIDIA RTX (any; we ran a 4060 Ti 16 GB). AMD is not the target. |
| Driver | a current one. No hard floor for the `linux` branch (see *Why not Kowalski* for the 590+ gotcha). |
| OS | Linux, Wine 11.22+ **or** GE-Proton11-16 (both routes below). |
| Build | Rust (`rustup`) + [`cargo-xwin`](https://github.com/rust-cross/cargo-xwin) to cross-compile to Windows. |
| Prefix tools | `winetricks` (once, for `d3dcompiler_47`). |
| RAM | 16 GB minimum; the title sits around 20–25 GB resident here. |

---

## Build victory.exe

```sh
git clone https://github.com/dfmbrollins/victory-linux-nvidia.git
cd victory-linux-nvidia && git checkout linux && git checkout 70e32fb
rustup toolchain install          # the version rust-toolchain.toml pins, + MSVC target
cargo install --locked cargo-xwin
cargo xwin build --release --locked -p victory --target x86_64-pc-windows-msvc
# binary: target/x86_64-pc-windows-msvc/release/victory.exe
```

`cargo-xwin` downloads the MSVC CRT + Windows SDK (accepts Microsoft's license).

---

## Launch: two tested routes

### Route A — GE-Proton11-16 via `umu-run` (what we used)

This is the simplest: GE-Proton11-16 already contains the red-black-tree patch
for the wineserver (see *The patched server*), so nothing extra needs building.

1. Put GE-Proton11-16 somewhere, e.g. `$WORK/GE-Proton11-16`.
2. `shims/wine` must point at a `umu-run` on PATH (we used
   `exec "$HOME/.local/share/foxhound/runtime/umu-run" "$@"`; on a fresh box,
   `umu-run` is the UMU launcher, usually at `~/.local/bin/umu-run`).
3. `launch` sets everything (prefix, `PROTON_VERB=runinprefix`, the tuned env,
   `CONSOLE=series-s`, `RESOLUTION=1080p`, `FPS=unlimited`) and execs
   `linux/play.sh`.

```sh
# edit `launch` once: DUMP, VICTORY_EXE (the built victory.exe), PROTONPATH
./launch            # runs the title
```

### Route B — plain Wine + vkd3d-proton + DXVK

The stock route in `linux/README.cool_fox.md`:

1. `wineboot -i` a prefix; copy `d3d12{,core}.dll` from a recent vkd3d-proton
   and `dxgi.dll` from DXVK into `system32`; `winetricks -q d3dcompiler_47`.
2. Build the patched wineserver (see below), or accept the ~35–40% CPU hit.
3. `DUMP=/path/to/dump linux/play.sh`.

> Use a **recent** vkd3d-proton. The one in GE-Proton11-11 (Oct 2026) crashed
> the NVIDIA driver's compiler on several compute shaders; Proton Experimental
> of 14 Nov 2026 did not.

### The patched server (strongly recommended for route B)

The title maps/unmaps 64 KiB physical pages thousands of times/sec across
~25,000 views; the stock server searched a list on every call (35–40% of CPU).
`linux/wine/0001-server-index-process-views-by-base-address.patch` keeps views
in a tree. Build it for the exact installed Wine version:

```sh
linux/build-wineserver.sh        # builds $WORK/wine-build/build64/server/wineserver
```

GE-Proton11-16 **already has this patch**, which is why route A skips it
(`PATCHED_SERVER=0` in `launch` uses GE's server).

---

## The tuned settings (these are what matter)

`linux/play.sh` exports ~40 `VICTORY_*` switches tuned for NVIDIA under
Wine+vkd3d. The important ones (defaults it sets):

| Setting | Effect |
|---|---|
| `VICTORY_LEAVE_OUT=02384a60fda6f2d0,731a39171b568298,5dc3b25986622949,6f225b641c5b0708` | skips the decal defrag (~13.7 ms/frame), heat haze, and water tiled-light shaders |
| `VICTORY_CARD_AWAKE=0` | drops the 500/s keep-awake queue (~3 ms/frame) |
| `VICTORY_WATCH_CHUNK_MB=0` | one write-watch call per range (~1 ms/frame) |
| `VICTORY_HEAP_SYNC_EARLY=1` | less left for the submission thread to wait on |
| `VICTORY_THIN_THREADS=3` (≤12 CPUs) | fewer translator threads leave cores for the submitter |
| `VICTORY_CARD_BUFFERS_MB=1536`, `VICTORY_CARD_WINDOWS_MB=1024` | 10–14 GB-card memory profile |
| `VICTORY_WIDE_WORKERS=6` | helper threads for refreshes/copies |
| `VICTORY_BVH_BUILDER=0 VICTORY_BVH_MISS=1` | ray-tracing builder off; ambient light estimated from the frame |
| `VICTORY_AMBIENT=0.8 VICTORY_AMBIENT_AIR=1.0 VICTORY_AMBIENT_MOST=2.2 VICTORY_AMBIENT_SPECULAR=0.8,0.0` | indirect-light/reflection stand-in |
| `VICTORY_OUTPUT=1920x1080` (`RESOLUTION=1080p`) | 1080p (Series X's native 4K would exhaust a 12 GB card) |
| `VICTORY_FRAME_INTERVAL_MS=0` (`FPS=unlimited`) | uncapped for measurement |
| `dxgi.hideNvidiaGpu = False` | DXVK must report NVIDIA as NVIDIA, not AMD |

**Do not** run `victory.exe` directly without `play.sh`'s exported block — the
code defaults are not the tuned values, and the frame rate collapses.

---

## Results (measured on this host)

Host: 7 cloud vCPUs, NVIDIA RTX 4060 Ti 16 GB (driver 570.124.06), 49 GB RAM.

| | `linux` branch | Foxhound v0.8.3.5 (same host) |
|---|---|---|
| Steady FPS | **8 fps** (118–127 ms/frame) | 5 fps (217 ms/frame) |
| Draws/frame | ~5,600 | ~3,092 |
| **µs/draw** | **~21 µs** | ~70 µs |
| GPU | 36–64 % util | 12 % util |
| CPU (victory.exe) | ~4.3 of 7 cores | ~4.5 of 7 cores |

So the `linux` branch is **~3.3× more efficient per draw** and **~60% faster**
in FPS, and it finally puts the GPU to work instead of leaving it idle.

The project's own reference machine (desktop Ryzen 5 7600X + RTX 5070) runs
this same build at **21–22 fps, GPU-bound** (card busy ~43–46 ms).

### Where the bottleneck is

- **On our host it is mixed CPU + GPU**, but CPU-dominated: the frame is ~120 ms,
  the GPU is only ~43% busy (≈53 ms of real GPU work/frame), and the CPU is at
  ~70% with 30% idle — a partly-serial submitting thread, so **single-thread
  speed matters more than core count**.
- **With a faster CPU**, the GPU becomes the ceiling: roughly **~15–20 fps** on a
  4060 Ti-class card (the ~53 ms GPU floor). Beyond that you need a faster GPU.

---

## Known issues / gotchas

- **`create_view` assertion crash (intermittent).** Wine can abort with
  `ntdll/unix/virtual.c: create_view: Assertion '!((UINT_PTR)base & host_page_mask)' failed`
  during scene loading — a non-page-aligned view request that neither this fork
  nor Foxhound patches. It is state-dependent: a relaunch often gets past it.
  The only real fix is a custom ntdll patch.
- **Pipeline warm-up is slow on NVIDIA.** `linux/play.sh warm` compiles the
  ~60k known pipelines (median 0.4 s, p90 10 s each); the first warm can take
  hours. `VICTORY_PREPARE=0` / `SKIP_WARM=1` skips it (stutters at first use).
  After `start.sh`'s one-time shader translation + warm, later launches are fast.
- **First run stutters** while pipelines compile; quit after the opening, then
  `./start.sh` builds them ahead.
- **RAM climbs to ~25 GB** during play (normal for this title under the layer).

---

## Why not the unified-memory `Kowalski` branch?

The default branch of the repo (`Kowalski`) removes the per-frame buffer copies
entirely via a Vulkan layer (`nvidia/um-layer`) that dma-buf-exports title
memory and sparse-binds it — that's what makes the reference machine GPU-bound
at 21–22 fps. But it **requires NVIDIA driver 590+ for `VK_EXT_descriptor_heap`**,
plus resizable BAR. Our host has driver 570 (extension absent), so it cannot
run here. On a box with driver 590+ and ReBAR on, prefer Kowalski.

---

## Measuring a change (don't trust one fps reading)

See `linux/tools/ab-run.sh` and `linux/README.cool_fox.md` (*Measuring a change*).
Short version: same save/scene every run, warm cache, uncapped
(`VICTORY_FRAME_INTERVAL_MS=0`), wait for the scene, average the last 10 frame
lines over a fixed 150 s, only lines > 500 draws, back-to-back A/B with nothing
else running.

---

## Files

- `launch` — entry point (route A): env + `linux/play.sh` via umu-run/GE-Proton.
- `linux/play.sh` — the tuned launcher (the ~40 `VICTORY_*` defaults live here).
- `linux/start.sh` — one-command first-time setup (prefix, DLLs, shaders, warm).
- `linux/build-wineserver.sh` — builds the tree-indexed wineserver (route B).
- `linux/wine/*.patch` — the wineserver view-tree patch (two variants).
- `linux/README.cool_fox.md`, `linux/RELEASE-README.txt` — upstream Linux docs.
- `linux/tools/ab-run.sh`, `linux/tools/sample-window.sh` — measurement helpers.
