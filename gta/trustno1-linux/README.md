# kc/trustno1 on Linux — LINUX-NVIDIA-VI (worked 2026-12-05)

A complete, tested recipe for running the **`kc/trustno1`** branch of
[LINUX-NVIDIA-VI](https://github.com/kc01-8/LINUX-NVIDIA-VI) on a fresh
NVIDIA/Linux box: build `victory.exe`, run it under Proton, fix the two
problems that block it (DXC and input), and measure.

Verified on this host: **RTX 4060 Ti 16 GB, NVIDIA 570.124.06, Ubuntu 22.04,
7 vCPU, 49 GB RAM, X11 :0 (1024x768 virtual screen)**.

> The title is an Xbox Series game. You need your own dump; nothing here
> contains game files. The runtime is a fork of the (currently unavailable)
> VIctory project and its GPL-3.0-or-later licence applies.

---

## Results on this box

| | |
|---|---|
| Boots | ✅ dry run maps the title and binds every import (`0 missing`), console **Xbox Series X** |
| Into the game | ✅ Bink intro → 3D intro cutscenes → prison prologue → cell block → counseling office → yard → ATM/teller objective |
| Subtitles | ✅ in-game dialogue (CO Wilson, NPC chatter, cutscenes), speaker names on |
| Controls | ✅ WASD move, IJKL camera, following CO Wilson through the prologue |
| Frame rate | **3–9 fps while pipelines compile** (2,842 shaders translated/cached in the run), 3,000–9,000 draws/frame |
| Memory | ~19 GB system RAM, card inside the 15.1 GB vkd3d budget |
| Stability | no crash in ~15 min of play; wineserver ≈12 % of one core (views rbtree present) |

The low frame rate is the **cold pipeline cache**, not the runtime: each
session compiled live where the next will hit the driver cache. Run
`warm` (below) after the first session to get a stable frame rate from the
start.

---

## Prebuilt binaries (skip the build)

A GitHub release carries everything a fresh box needs, so the cross-build is
optional:

<https://github.com/vettukal/ubuntu_setup_xrdp/releases/tag/trustno1-20261205>

The repository is private, so a plain `/releases/download/...` link returns a
login page. Use the script (tested end to end; it verifies the hashes):

```sh
GH_TOKEN=<token> ./get-release.sh ~/victory-bin
```

or `gh release download trustno1-20261205 -R vettukal/ubuntu_setup_xrdp`, or
the API asset endpoint with `Accept: application/octet-stream` and a token.
Verified: all four assets downloaded again and their SHA-256 matched.

| Asset | SHA-256 |
|---|---|
| `victory.exe` | `a6fa6c3835099d651bd66534f45ed4c547e853908bd9b096ff2bfbd08264a4e0` |
| `dxcompiler.dll` | `518cca724267f5d89e1ab5610b70cdcb29311ed65bb9f20ce956f451e7245238` |
| `dxil.dll` | `5f85c590a2580c261c8969d1667b8ffeb9bd4bb4e983e067ec880ae4e7039b85` |
| `bcpack-tables.bin` | `1f1d4760419202bb5672f0c428ce51e456b5d08fbaec8f371d043fd94e01c36b` |

Put `victory.exe` (built from `kc/trustno1` `67218f02`) with `dxcompiler.dll`
and `dxil.dll` **beside it** in
`$CARGO_TARGET_DIR/x86_64-pc-windows-gnullvm/release/`, or point `VICTORY_EXE`
at it. The BCPack tables go to `~/.local/share/victory/bcpack-tables.bin`.
`victory.exe` is GPL-3.0-or-later from the LINUX-NVIDIA-VI source above; the
BCPack tables are user-supplied and are not part of that project.

---

## 1. Build `victory.exe` (cross-compile)

Requirements: rustup, and LLVM-MinGW's x86-64 **UCRT** build.

```sh
# isolated rustup (kc-env.sh expects this layout)
mkdir -p ~/.local/opt/victory-rust
export RUSTUP_HOME=~/.local/opt/victory-rust/rustup
export CARGO_HOME=~/.local/opt/victory-rust/cargo
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | \
  sh -s -- -y --no-modify-path --default-toolchain none --profile minimal

# LLVM-MinGW (ubuntu-22.04 build works on 22.04/24.04; 84 MB)
cd ~/.local/opt
curl -LO https://github.com/mstorsjo/llvm-mingw/releases/download/20261202/llvm-mingw-20261202-ucrt-ubuntu-22.04-x86_64.tar.xz
tar -xf llvm-mingw-20261202-ucrt-ubuntu-22.04-x86_64.tar.xz

git clone https://github.com/kc01-8/LINUX-NVIDIA-VI.git
cd LINUX-NVIDIA-VI && git checkout kc/trustno1
. scripts/kc-env.sh                     # finds ~/.local/opt/llvm-mingw-*-ucrt-*
rustup target add x86_64-pc-windows-gnullvm
cargo build --locked --release -p victory --target x86_64-pc-windows-gnullvm
# -> $CARGO_TARGET_DIR ($HOME/vt)/x86_64-pc-windows-gnullvm/release/victory.exe
```

The pinned toolchain is Rust **1.98.1** (`rust-toolchain.toml`); `kc-env.sh`
sets `CARGO_TARGET_DIR=$HOME/vt`, `VICTORY_DXC` and `VICTORY_BCPACK_TABLES`.
Do not run `cargo fmt`.

---

## 2. Proton: GE-Proton11-16 is enough (no Wine build)

`scripts/kc-run.sh` → `victory-proton.sh` → **umu-run** + Proton.

Use **GE-Proton11-16** (released 2026-12-01):

- Wine 11.0 (Staging) with the upstream **views-rbtree** fix (Wine bug 60868,
  upstream 2026-11-25): the wineserver indexes a process's memory views in a
  red-black tree. Its binary shows `compare_view`, `find_mapped_view`,
  `rb_remove`; measured here the wineserver sits at **≈12 % of a core** while
  the title maps/unmaps thousands of views.
- vkd3d-proton at `020fc9441` (2026-11-30), after the dxil-spirv recursion fix
  (2026-11-25), so the title's largest compute shaders build.

So the patched server from
[kc01-8/wine](https://github.com/kc01-8/wine) branch
`experimental_11.0-views-rbtree` is **not needed** (it exists as a fallback;
it is Wine 11.0, server protocol 930). You only need it if you run a Proton
whose wineserver predates 2026-11-25.

Install once:

```sh
# umu-run (any umu-launcher build) and GE-Proton11-16 unpacked somewhere, e.g.
# ~/.local/share/foxhound/runtime/umu-run
# ~/.local/share/foxhound/proton/GE-Proton11-16-x86_64/
```

`local.env` (see `local.env.example`) sets `PROTONPATH`, `WINEPREFIX`,
`GAMEID` and the NVIDIA bits; `kc-run.sh` sources it automatically.

---

## 3. DXC: put **both** DLLs beside the exe (the gotcha)

`dxcompiler.dll` alone is not enough. The runtime loads it, then DXC resolves
`dxil.dll` **by bare name** from the application directory; from a `VICTORY_DXC`
folder that lookup fails with `ERROR_MOD_NOT_FOUND (0x8007007E)`.

Symptoms when missing:

- `compose (vs): DXC failed too ... Module not found`
- `two-plane composer not made ... fallback=true`
- `movie plane gate: 0 plane uploads` and a **black screen at ~800 fps**
- helper passes (depth planes, ambient, scatter, tiles) fall back

Fix:

```sh
cp dxcompiler.dll dxil.dll "$CARGO_TARGET_DIR/x86_64-pc-windows-gnullvm/release/"
```

Check the run log for `compiled by DXC as cs_6_0` and `plane uploads noted`
(instead of 0). `VICTORY_DXC` may still point at the folder; the DLLs beside
the exe are the fallback that matters.

---

## 4. BCPack tables

Needed for the title's BCPack textures, supplied by you (not in the project):

```sh
mkdir -p ~/.local/share/victory
cp /path/to/bcpack-tables.bin ~/.local/share/victory/bcpack-tables.bin
# 77,982 bytes, sha256 1f1d4760419202bb5672f0c428ce51e456b5d08fbaec8f371d043fd94e01c36b
```

`kc-env.sh` exports `VICTORY_BCPACK_TABLES=Z:\...\bcpack-tables.bin`
automatically when the file is there.

---

## 5. Run

```sh
cd ~/LINUX-NVIDIA-VI
export PATH="$HOME/.local/share/foxhound/runtime:$PATH"   # umu-run
export DISPLAY=:0 XAUTHORITY=/tmp/xauth-1000-_0

# check first: map and bind only
./scripts/kc-run.sh --profile linux-foxhound --dry \
    "$HOME/Downloads/game/game_scarlett_master.exe"

# play, detached so it survives a terminal/session end
setsid nohup ./scripts/kc-run.sh --profile linux-foxhound \
    "$HOME/Downloads/game/game_scarlett_master.exe" \
    > "$HOME/victory-run.log" 2>&1 < /dev/null &
```

The run folder is `~/.local/share/victory/runs/<UTC>-<commit>-<profile>-<suffix>/`
with `run.log`, `gpu.csv`, `mem.csv`, `xid.log`, `meta.txt`.

**This box has no `systemd --user`**, so `kc-run.sh --mem-max` / `--watchdog`
(which use `systemd-run --user --scope`) do not work — drop them and watch the
log yourself. On a box with a user session they are recommended
(`--mem-max 18G --watchdog`).

The profile `linux-foxhound` is required: it carries the tuned `VICTORY_*`
switches (relay/copies, in-place views, texture room, `VKD3D_CONFIG=no_descriptor_heap`,
`VICTORY_NATIVE_1440P=1`, `VICTORY_FRAME_INTERVAL_US=1000`, ...). Running
`victory.exe` without it uses code defaults and collapses.

---

## 6. Input without a gamepad (and past a lock screen)

The runtime's stand-in pad maps the keyboard, and **scripted keys work with or
without window focus** — essential when a screen locker holds an input grab:

```sh
export VICTORY_KEYS_FILE=/tmp/vkeys.txt
printf 'Enter 0.2 1\n' >> /tmp/vkeys.txt     # <key> [hold s] [after s]
```

Accepted names: `Enter`, `Esc`, `Tab`, `Back`, `Up`, `Down`, `Left`, `Right`,
and single letters/digits.

| Key | Pad |
|---|---|
| W A S D | left stick (move) |
| I J K L | right stick (camera) |
| Enter | A |
| Backspace (`Back`) | B |
| Esc | Menu / pause |
| Q / E | LB / RB (settings tabs) |
| Z / C | LT / RT (aim / fire) |
| F / H | stick clicks |

For real keyboard state (sticks) use XTEST while focused — see
`sendkey.py`: `python3 sendkey.py w 0x<window> 3000` holds W for 3 s.
Window id from `xwininfo -root -tree | grep Americas`.

**Subtitles:** pause (Esc) → Settings → **UI → SUBTITLES & CAPTIONS →
Subtitles: On (3/3)**, Speaker Names On. Verified for guard dialogue, NPC
chatter and cutscenes.

---

## 7. Warm the pipeline cache (do this next)

The first session compiles pipelines live (NVIDIA's compiler is slow: median
0.4 s, p90 10 s per pipeline). After a session that wrote its pipeline book
(`VICTORY_PIPELINE_BOOK=1` is in the profile):

```sh
cd ~/LINUX-NVIDIA-VI
export VICTORY_SUBCOMMAND=warm
./scripts/kc-run.sh --dry --profile linux-foxhound \
    "$HOME/Downloads/game/game_scarlett_master.exe" --jobs 6
```

Keep the PC awake; it goes on where stopped (`warm-bad.txt` holds pipelines
the driver hangs on). Later launches then start at a stable frame rate. The
NVIDIA disk cache (`~/.cache/victory/nvidia`, set by the launcher) must be
kept between runs — it holds the compiled programs.

---

## 8. Known issues seen here

- **First run stutters/black between scenes** while pipelines compile — normal;
  warm fixes it.
- **Interiors are very dark**, outdoor light can blow out: the console's
  ray-traced indirect light is replaced by an ambient estimate. Tune
  `VICTORY_AMBIENT` (profile 0.8), `VICTORY_AMBIENT_AIR` (1.5),
  `VICTORY_AMBIENT_SPECULAR` (1).
- **Screen lock blocks XTEST** (the locker grabs input); use
  `VICTORY_KEYS_FILE`, which bypasses focus.
- **1024x768 virtual screen** scales the 1440p output; use a real 1440p+
  display for a pixel-perfect picture (`VICTORY_FULLSCREEN=1` is in the
  profile).
- **`create_view` assertion** (Wine ntdll, `!((UINT_PTR)base & host_page_mask)`)
  remains an intermittent risk on stock Wine; GE-Proton11-16 did not hit it in
  these runs.
- Do **not** install `d3dcompiler_47` with winetricks: too old for these
  shaders; DXC is the path.

---

## Files in this folder

- `local.env.example` — machine settings to copy to `LINUX-NVIDIA-VI/local.env`
- `get-release.sh` — downloads and verifies the prebuilt assets (private repo)
- `play.sh` — detached launcher with the env above
- `lighting-tuning.md` — what the ambient switches do, measured settings, and the fog fix
- `field-notes-2026-12-05.md` — every run A→O, the numbers, and the gotchas (DXC, lock screen, stuck loads, crashes)
- `wine-server-kc01.md` — building kc01-8's patched wineserver without autoconf, and why no available Proton client accepts it (931 vs 975)
- `tools/sendkey.py` — XTEST key sender for WASD/IJKL driving without xdotool
- `README.md` — this file
