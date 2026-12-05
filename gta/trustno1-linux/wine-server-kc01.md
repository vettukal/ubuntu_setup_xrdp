# Building kc01-8's wineserver on a box without autoconf — 2026-12-05

Goal: run on the author's own Wine (branch
`experimental_11.0-views-rbtree` of https://github.com/kc01-8/wine) rather than
GE-Proton11-16's server. The server built; no available Proton client accepted
it. This records the exact build and the protocol result so the next attempt
does not repeat it.

## Build (no autoreconf needed)

The box has no autoconf/automake and no sudo. The Wine 11.0 release tarball
ships a pre-generated `configure`, so use it only to produce `config.h`:

```sh
mkdir -p ~/.local/src && cd ~/.local/src
curl -LO https://dl.winehq.org/wine/source/11.0/wine-11.0.tar.xz
tar xf wine-11.0.tar.xz

# configure needs flex/bison; build them locally (m4 too)
#   m4-1.4.19, flex-2.6.4, bison-3.8.2 from their release tarballs:
#   ./configure --prefix=$HOME/.local/opt/buildtools && make -j7 && make install
export PATH="$HOME/.local/opt/buildtools/bin:$PATH"
cd wine-11.0 && ./configure --enable-win64 --without-x --without-freetype \
    --without-mingw --without-unwind        # ends with "Finished"; ignore warnings

# the patched tree
cd /home/user/wine && git checkout experimental_11.0-views-rbtree
cp ~/.local/src/wine-11.0/include/config.h include/config.h
: > include/wine/vulkan.h                    # Proton generates it; the server ignores it
perl tools/make_specfiles
perl tools/make_requests                     # writes include/wine/server_protocol.h etc.
gcc -O2 -D__WINESRC__ -D_GNU_SOURCE -Iinclude -Iserver \
    -DBINDIR='"/usr/bin"' -DDATADIR='"/usr/share"' \
    server/*.c -o wineserver -lm -lpthread -lrt
```

Result: an 869 KB `wineserver`, `--version` says `Wine 11.0`, compiled with no
errors, and the generated protocol is:

```
#define SERVER_PROTOCOL_VERSION 931
```

## Installing into a Proton copy

```sh
DEST=$HOME/.local/share/victory/proton-kc-views
cp -a ~/.local/share/foxhound/proton/GE-Proton11-16-x86_64 "$DEST"   # 1.6 GB
cp "$DEST/files/bin/wineserver" "$DEST/files/bin/wineserver.ge"      # keep GE's
cp /home/user/wine/wineserver "$DEST/files/bin/wineserver"
PROTONPATH="$DEST" WINEPREFIX=<prefix> umu-run cmd /c echo ok
```

## What happened

| Client | Result |
|---|---|
| GE-Proton11-16 (Wine 11.0 Staging) | **`wine client error:0: version mismatch 931/975`** — its client speaks protocol **975**; the kc server speaks 931. Refused at once. |
| UMU-Proton 11.0-2e (public download, `Open-Wine-Components/umu-proton`) | No protocol error, but `umu-run` **hangs at `Proton: … launching normally / fsync: up and running`** during prefix creation (420 s, no progress). Not usable in this session. |

The project's own note says the server must come from the same Wine commit as
the Proton: "protocol 931 for 11.0-20261123b" — i.e. **Proton Experimental
11.0-20261123b**. Neither client available here matches: GE-Proton11-16 is
newer (975), and UMU-Proton 11.0-2e is built from a different snapshot.

To use kc01-8's server you need the matching client, one of:
1. Proton Experimental **11.0-20261123b** (Steam app 1493710), copied and with
   `files/bin/wineserver` replaced — the route the project documents.
2. Build the client from the same `kc01-8/wine` branch (a full Wine build,
   then run under plain wine + vkd3d-proton/DXVK rather than Proton).

## Why it did not matter here

GE-Proton11-16 (built 2026-12-01) already contains the upstream views-rbtree
fix (server symbols `compare_view`, `find_mapped_view`, `rb_remove`), and in
play the wineserver sat at **≈12 % of one core** — the target the patch exists
for. So the kc01-8 server was, for this box, a no-op at best.

## Files left on the box (die with it)

- `/home/user/wine` — the checkout at `experimental_11.0-views-rbtree`
- `/home/user/wine/wineserver` — the build (protocol 931)
- `~/.local/share/victory/proton-kc-views` — GE-Proton copy with it installed
- `~/.local/share/victory/UMU-Proton-11.0-2e-x86_64` — UMU-Proton (server restored to its own)
