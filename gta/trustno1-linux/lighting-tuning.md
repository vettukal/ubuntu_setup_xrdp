# Lighting tuning on Linux (kc/trustno1) — 2026-12-05

What the ambient stand-in knobs actually do, what we measured, and what to set.
Measured on the same box: RTX 4060 Ti 16 GB, driver 570.124.06, X11 :0,
`--profile linux-foxhound`, Series X at 1440p.

The knobs live in `crates/victory-gpu/src/ambient.rs` (module doc explains the
model). They are **not live**: they are read once at start, so each change is
a restart. The F1 menu's copies are `live: false` too.

## What each switch means

| Switch | Meaning (from `ambient.rs`) |
|---|---|
| `VICTORY_AMBIENT` | Share of the *estimate* of visible light (profile 0.8). `1` = all of it. `constant:<level>` **replaces** the diffuse light with `(1.0, 0.98, 0.94) × level × openness` in the title's light units. `0`/unset = the title's own (nothing indoors). |
| `VICTORY_AMBIENT_AIR` | **Bounds** what the room air scatters by a multiple of the light around (profile 1.5). Lower = **less haze**; `2` = more. This is the fog knob. |
| `VICTORY_AMBIENT_SPECULAR` | Stand-in for reflection rays that find nothing (profile `1`). |
| `VICTORY_AMBIENT_SHADE` | `<strength>,<radius m>`: darkens creases from the depth. |
| `VICTORY_AMBIENT_ONCE` | `1`: one bounce of the title's own light. |
| `VICTORY_PROBE_NEUTRAL` | Replaces diffuse probe light with neutral irradiance (0..2); removes stale colour, not a brightness fix. |

Why it is dark indoors: without the ray-tracing structure builder, the title's
resolve leaves the sky's light outdoors and **nothing indoors**. The stand-in
raises the diffuse light to `AMBIENT × estimate`, but the estimate is taken
from the light visible in the frame: in a night room it is ≈ 0, and any
multiple of 0 is still 0. The room then shows only the title's direct lights
(lamps, windows) — hence bright fluorescents and near-black walls.

## Measured (same scenes across restarts)

| Run | `AMBIENT` | `AIR` | What it looked like |
|---|---|---|---|
| profile | 0.8 | 1.5 | darkest; lit areas dull |
| J | 1.5 | 2.0 | lit scenes good, but the cell-block corridor is a **brown fog**; night room 0.054 mean |
| L | 2.0 | **1.0** | corridor **haze largely gone**, bunk frames and ceiling panels crisp; daylight slightly washed; night room 0.054 |
| M | `constant:0.35` | 1.0 | night room **0.037** — no lift (constant is in HDR light units; a level that does not blow out daylight is too dim indoors); outdoor café looks flat |
| O | 1.5 | **1.0** | corridor as clean as L, less outdoor wash; night room 0.036 |
| Q | 1.5 | **1.0** | recommended set again: the sunset café renders warm and detailed with no white wash; corridor as in O |

Brightness here is the mean of the game-window screenshot (0..1). The
corridor comparison is the meaningful one: J's frames show a thick brown veil;
L's and O's show the bunks, doorways and cell windows with contrast.

## Recommended settings

```sh
# in LINUX-NVIDIA-VI/local.env (or exported before kc-run.sh)
export VICTORY_AMBIENT=1.5            # 2.0 = a little more fill, slightly washed daylight
export VICTORY_AMBIENT_AIR=1          # THE fog fix (profile's 1.5, and 2 makes it worse)
export VICTORY_AMBIENT_SPECULAR=1.5
```

Keep the rest of `profiles/linux-foxhound.env` as it is, and keep
`VICTORY_TEXTURE_ROOM_PERCENT=85` on a 16 GB card. A clean A/B against 70 %
(screen unlocked) showed no visible difference in the café or the cell-block
corridor and no texture starvation at 70 %; 70 % frees ~600 MB of card memory
at no visible cost in those scenes (one run each).

## Limits / what does not work

- **Night interiors stay dark.** `constant:<level>` does not rescue them at a
  level safe for daylight (0.35 measured); a level high enough to light the
  room flattens and overexposes daylight, because the constant ignores the
  scene.
- `AIR` below 1 is not offered by the F1 menu (values 1, 1.5, 2, NONE); `1`
  is the tightest bound and the one that removed the haze here.
- The real fix is the title's ray-traced indirect light
  (`VICTORY_BVH_BUILDER=1`), which the project documents as slow and unstable
  on this base; it was not run here.
- Screenshots used for the comparison are on the test box only
  (`~/game-shots/air1-amb2/` for run L, `~/game-shots/const035-air1/` for M,
  `~/game-shots/O-*` and `~/game-shots/O-corridor-1.png` for O). They are not
  in this repository (the project's asset policy).
