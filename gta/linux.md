# Foxhound on Linux handoff

On December 3, 2026, upstream Foxhound v0.8.3 reached the prison yard after Enter at the account picker. I verified the scene on screen and left the game running. It was rendering at about 5 FPS, with some surfaces still incomplete. The screenshot is at `~/.local/share/foxhound/prison-scene.jpg`.

## Reproduce the run

1. Run `~/.local/share/foxhound/play.sh`. It uses the existing game files under `~/Downloads/extracted` and defaults to the Series S profile. Pass the path to a different executable as the first argument if needed.
2. Press **Enter** when **Player A** appears at the account picker. The opening can briefly appear black or display 0 FPS while Foxhound compiles remaining pipelines. In the verified run, the picture returned during the opening cutscene and the sequence advanced to the prison yard.

The verified run used the `foxhound-warmed-play.service` user unit. Its log is `~/.local/share/foxhound/run-warmed.log`.

## Working setup

- The upstream checkout is at `~/code/foxhound`. The launcher runs the checksum-verified v0.8.3 prerelease from `~/.local/share/foxhound/v0.8.3`, with the release tag's launcher defaults. [Foxhound v0.8.3](https://github.com/readmet3xt-lab/foxhound/releases/tag/v0.8.3)
- Wine 11.22 uses the dedicated prefix at `~/.local/share/foxhound/wine`, DXVK 3.2, Microsoft's native `d3dcompiler_47`, and the desktop's X11 and PipeWire session. The launcher uses the local BCPack table at `~/Downloads/bcpack-tables.bin`. A full title profile was unavailable, so profile-dependent lighting and bake features were off.
- Foxhound v0.8.2 with vkd3d-proton 3.1 exited during Vulkan pipeline creation before the first 3D scene. Upstream vkd3d-proton commit `55efc5324aec1c9` carried the run past that crash. After observing a double unlock in ReBAR memory accounting, I rebuilt it with a local lock fix. The source and patch are under `~/.local/share/foxhound/deps`. The verified launcher also disables `VK_NV_raw_access_chains` and sets `VICTORY_FAULT_UNLOCKED=0`.

## Pipeline warm-up

The full warm-up ran with the game closed, using one compiler process with 15 worker threads. It processed 88,580 recorded pipelines in 29 minutes and 31 seconds. Of those, 33 produced no host pipeline and zero ended a compiler process. The next launch still compiled some pipelines in the opening, but the picture recovered and the prison yard loaded.

The warmed cache is already in the Wine prefix. To repeat the full pass after closing the game, run `~/.local/share/foxhound/play.sh warm`. The completed run's log is `~/.local/share/foxhound/warm.log`.
user@ubuntu:~/code$ 
