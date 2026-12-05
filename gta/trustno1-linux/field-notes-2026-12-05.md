# Field notes — 2026-12-05 (kc/trustno1 on Linux)

Everything tried in one long session, in order, with what worked. Read with
`README.md` (setup) and `lighting-tuning.md` (ambient switches).

Host: RTX 4060 Ti 16 GB, driver 570.124.06, Ubuntu 22.04, 7 vCPU, 49 GB RAM,
X11 `:0` (1024x768 virtual screen), no `systemd --user`.

## What was achieved

- `victory.exe` cross-built from `kc/trustno1` (`67218f02`) on Linux with
  Rust 1.98.1 + LLVM-MinGW 20261202 (gnullvm); `cargo build --locked
  --release -p victory` finished in ~5 min on 7 vCPU.
- Runs under **GE-Proton11-16** via umu-run; the dry run maps the title and
  binds every import (`0 missing`).
- Boots through the Bink intro and intro artwork, the 3D cutscenes, the
  prison prologue and into **controllable gameplay** (cell block, corridor).
- Subtitles enabled in Settings → UI → Subtitles & Captions (On 3/3, speaker
  names), verified on guard/NPC/cutscene dialogue.
- Keyboard stand-in pad works: WASD move, IJKL camera, Enter=A, Back=B,
  Esc=menu, Q/E=LB/RB, Z/C=LT/RT, F/H=stick clicks.
- Played on with WASD/IJKL through the prologue: the cell, the block
  corridor (CO Wilson's dialogue), the common room (CO Johnson; the
  Isabelle/Shayna/Devin card table), following the objectives "Go with the
  prison guard" and "Wait for the guard".
- `VICTORY_KEYS_FILE` injects keys **with or without focus** (works past a
  screen locker).
- Pipeline cache across runs removes the multi-second compile stalls:
  before, frames of 3–7 **seconds**; after, worst frame 162 ms in the same
  scene (steady 6.2–7.1 fps there, copy-bound, not compile-bound).
- Lighting: `VICTORY_AMBIENT_AIR=1` removes the brown indoor haze (see
  `lighting-tuning.md`).
- Published a GitHub release with `victory.exe`, `dxcompiler.dll`,
  `dxil.dll`, `bcpack-tables.bin` (see `README.md`).
- Release **verified end to end**: all four assets downloaded again from
  GitHub (API asset endpoint, `Accept: application/octet-stream`) and every
  SHA-256 matched the published values.

## Runs (A → O)

| Run | Settings | What happened |
|---|---|---|
| A0 | profile `linux-foxhound`, GE-Proton11-16 | First full boot; DXC initially failed (`dxil.dll` not beside the exe) → black intro at ~800 fps, `movie plane gate: 0 uploads`. After the DXC fix: intro movies, 3D cutscenes, prison corridor, subtitles. |
| A/B | restart | Warm cache: no multi-second compile stalls; same scene 6.6 fps mean, 140–162 ms; copies 46–77 ms (31–36 MB), copy-back 35–43 ms, GPU 1–7 ms; card 14.0 GB of 14.6 GB budget. |
| B | `TEXTURE_ROOM_PERCENT=75` + `CARD_ROOM_FOR_TARGETS_MB=1536` | VRAM −600 MB (13.4 GB), frame time unchanged (~150 ms). |
| C | `AMBIENT=1.5 AIR=2.0 SPECULAR=1.5` | Bright yard/window scenes; corridor heavily fogged. Screen **locked at 03:38**, invalidating later captures. |
| D | as C but `TEXTURE_ROOM_PERCENT=70` | All captures after the lock → invalid. The "70 % is black" conclusion was **wrong**; not proven either way. |
| E/F/G/H | C settings ± variations | F (`VICTORY_NATIVE_SIZE=1920x1080`) crashed at init (`0x80000003` at `victory-image+0x247af2d`, 12 s). G crashed ~50 s with the known rare title crash (`0xc0000005`, jump to 0, stack `+0x2215eca → +0x23cf104`); retry got past it. H stalled on one frame for 3+ min (whole process still). |
| I | `VICTORY_VRAM_BUDGET_MB=12000` | Budget capped (card own 10.1 GB of 12) but spill ~9.9 GB; black load never completed in 25 min. |
| J | C settings, unlocked + locker inhibited | Played with WASD/JKLI; diner cutscene/window/corridor render correctly; corridor foggy. |
| L | `AMBIENT=2.0 AIR=1.0` | **Haze largely gone**; daylight slightly washed; night room 0.054. |
| M | `AMBIENT=constant:0.35 AIR=1.0` | Night room 0.037 — no lift; constant is in HDR light units and a daylight-safe level is too dim indoors. |
| O | `AMBIENT=1.5 AIR=1.0` | Corridor as clean as L, less outdoor wash — **the recommended set**. |

Brightness = mean of the game-window screenshot (0..1), useful only while the
screen is unlocked.

## Gotchas that cost time (in order of pain)

1. **DXC needs `dxil.dll` beside the exe.** `dxcompiler.dll` loads from a
   folder, but DXC resolves `dxil.dll` by bare name from the application
   directory. Symptom: `DXC failed too … Module not found (0x8007007E)`,
   `two-plane composer not made`, **black intro at ~800 fps**, `movie plane
   gate: 0 uploads`. Fix: copy both DLLs beside `victory.exe`. Check for
   `compiled by DXC as cs_6_0` and non-zero plane uploads.
2. **A locked screen blacks every window capture** — not just the game;
   Chrome's window is black too. Before trusting any "black" reading, check
   `pgrep -c kscreenlocker_greet`, or `ps -o lstart -p $(pgrep -f kscreenlocker_greet | head -1)`.
   Inhibit it for long captures:
   `dbus-send --session --dest=org.kde.screensaver --type=method_call /ScreenSaver org.freedesktop.ScreenSaver.Inhibit string:"tool" string:"why"`.
3. **Black scene that never resolves = stuck load.** With the card full
   (12.7 GB own + ~9.8 GB spilled) the load can sit black at ~7 fps for
   25+ minutes. Restart; a 12 GB `VICTORY_VRAM_BUDGET_MB` did not fix it.
4. **`VICTORY_NATIVE_SIZE=1920x1080` crashed the title at init** in one run
   (F). Not retried; use 1440p (profile) unless you can afford the A/B.
5. **The known rare title crash ~50 s in** (G) is real: `0xc0000005`, jump
   to 0, stack through the title's watchdog area; relaunching gets past it.
6. **Occasional whole-process stall** (H): one frame for minutes, log still
   written; kill and rerun. No watchdog here (`systemd --user` absent).
7. **No `systemd --user`** → drop `kc-run.sh --mem-max` / `--watchdog`
   (they need `systemd-run --user --scope`); watch the log yourself.
8. **Launch detached** with `setsid nohup … < /dev/null &` so the run
   survives a terminal/session end (it did not, twice).
9. **`VICTORY_KEYS_FILE` beats a locked screen** and any focus issue: append
   `<key> [hold s] [after s]` lines; keys are `Enter Esc Tab Back Up Down
   Left Right` and single letters/digits. `tools/sendkey.py` is the XTEST
   route for true keyboard state (sticks) when the screen is unlocked.
10. **Ambient share cannot lift a near-zero estimate.** Night rooms stay
    dark at any share; `constant:` flattens daylight before it helps them.
11. **Texture room 85 vs 70: clean A/B, no visible difference.** With the
    screen unlocked, run P (70 %) and run O (85 %) render the same café
    scene (mean 0.536 both) and the same corridor walk (0.136 vs 0.118–0.13);
    no black/flat textures at 70 %. The earlier "70 % is black" reading was
    the screen locker. Keep 85 % on a 16 GB card for texture headroom, or
    70 % to free ~600 MB of card memory at no visible cost in these scenes
    (one run each).

## Exact commands used

```sh
# build
cd ~/LINUX-NVIDIA-VI && git checkout kc/trustno1
. scripts/kc-env.sh
rustup target add x86_64-pc-windows-gnullvm
cargo build --locked --release -p victory --target x86_64-pc-windows-gnullvm
cp ~/.local/opt/dxc/dxcompiler.dll ~/.local/opt/dxc/dxil.dll \
   "$CARGO_TARGET_DIR/x86_64-pc-windows-gnullvm/release/"

# run (recommended lighting), detached
export PATH="$HOME/.local/share/foxhound/runtime:$PATH"      # umu-run
export DISPLAY=:0 XAUTHORITY=/tmp/xauth-1000-_0
export VICTORY_KEYS_FILE=/tmp/vkeys.txt
export VICTORY_AMBIENT=1.5 VICTORY_AMBIENT_AIR=1.0 VICTORY_AMBIENT_SPECULAR=1.5
export VICTORY_TEXTURE_ROOM_PERCENT=85 VICTORY_CARD_ROOM_FOR_TARGETS_MB=1536
: > /tmp/vkeys.txt
setsid nohup ./scripts/kc-run.sh --profile linux-foxhound \
    "$HOME/Downloads/game/game_scarlett_master.exe" \
    > "$HOME/victory-run.log" 2>&1 < /dev/null &

# press through the splash / cutscene as it wants input
printf 'Enter 0.2 1\nEnter 0.2 6\nEnter 0.2 11\n' >> /tmp/vkeys.txt

# drive (unlocked screen; holds true keyboard state)
python3 tools/sendkey.py w 0x<window> 3000     # walk
python3 tools/sendkey.py l 0x<window> 1500     # camera right
```

## Next steps if this is picked up again

- Run `victory.exe warm` (`VICTORY_SUBCOMMAND=warm … --jobs 6`) once, then
  re-measure; the cold-cache stalls are the only compile cost left.
- Clean A/B on `TEXTURE_ROOM_PERCENT` 85 vs 70 **with the screen unlocked**.
- Try `VICTORY_BVH_BUILDER=1` for the real indirect light (documented slow/
  unstable) against the ambient settings above.
- Keep a save at the corridor for repeatable visual comparisons.
