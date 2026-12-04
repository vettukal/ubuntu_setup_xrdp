# Foxhound vkd3d-proton prebuilt (Windows x64)

These PE32+ x86-64 DLLs are the same custom vkd3d-proton build that launched Foxhound v0.8.3.5 through GE-Proton 11-16 on Linux. They are intended for a 64-bit Wine/Proton prefix; install them into that Foxhound prefix only.

- Upstream source: `HansKristian-Work/vkd3d-proton` commit `55efc5324aec1c94387540d77df352a4f0435be3`
- Local fix: `gta/rebar-budget-lock.patch` (ReBAR budget-lock double-unlock fix)
- Rebuild instructions: `gta/build-foxhound-vkd3d-proton.sh`
- Build: Ubuntu 24.04 cross build with MinGW; `PATHCCH_NONE=0`; release/stripped x86-64 DLLs
- License: LGPL-2.1; see the included `LICENSE`

SHA-256:

```text
0e57b379f1b0d345b6ab43ee5124dc882f8c73893a74c95975efa9327d6da162  d3d12.dll
0b5d83014a1276ada974b944173a511ff41245e3b47bb22d8e3184a826d22365  d3d12core.dll
```
