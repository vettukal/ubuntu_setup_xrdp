# Fix large text clipboard failures in XRDP

## Problem

Copying text from Windows through `mstsc.exe` into an Ubuntu XRDP desktop
worked initially, but stopped after repeated pastes or one large block of text.
Once the clipboard channel failed, ordinary paste operations no longer
transferred Windows clipboard content into the Linux session.

The affected machine originally had:

- Ubuntu 24.04
- The Ubuntu Noble `xrdp 0.9.24` package
- Windows Remote Desktop Connection (`mstsc.exe`)
- An XFCE/X11 XRDP session

The browser was not the cause. The failure also affected other applications in
the remote desktop.

## Why the upgrade was selected

XRDP's upstream [large clipboard issue](https://github.com/neutrinolabs/xrdp/issues/1839)
documents failures involving large clipboard transfers. The
[xrdp 0.10.0 release notes](https://github.com/neutrinolabs/xrdp/releases/tag/v0.10.0)
state that pasting more than 32K characters succeeds in the 0.10 branch and
also list Unicode clipboard fixes.

There was also a plausible `xrdp-chansrv` failure mode: after reconnecting, the
process was healthy, but it had not been inspected at the instant the clipboard
failed. Therefore, a dead or zombie channel process was suspected but not
proven on this VM.

The durable fix was to replace the old distro XRDP with a compatible 0.10 pair:

- `xrdp 0.10.6.1`
- `xorgxrdp 0.10.5`

XRDP 0.10 no longer supports the old x11rdp server and is intended to run with
xorgxrdp. The [xorgxrdp project](https://github.com/neutrinolabs/xorgxrdp)
provides the Xorg configuration and modules required to start the graphical RDP
session.

## Known-good state on this VM

This state was rechecked on September 6, 2026:

```text
Ubuntu:                   24.04
xrdp:                     0.10.6.1
xrdp install prefix:      /usr/local
xorgxrdp:                 0.10.5
xorgxrdp install prefix:  /usr
X11 session:              Xorg through xorgxrdp
```

The systemd services run:

```text
/usr/local/sbin/xrdp
/usr/local/sbin/xrdp-sesman
```

Compatibility links also exist at:

```text
/usr/sbin/xrdp -> /usr/local/sbin/xrdp
/usr/sbin/xrdp-sesman -> /usr/local/sbin/xrdp-sesman
```

The Ubuntu `xrdp` package is not installed. This is a source installation, so
normal `apt upgrade` operations do not update XRDP itself.

The installed [xrdp 0.10.6.1 release](https://github.com/neutrinolabs/xrdp/releases/tag/v0.10.6.1)
contains security fixes. Before reproducing this setup later, check upstream
for a newer compatible 0.10.x release rather than assuming these pinned
versions remain current.

## Diagnose before changing the installation

Check the XRDP version:

```bash
xrdp --version
```

Before reconnecting when the clipboard fails, inspect the channel server:

```bash
ps -o pid,ppid,stat,cmd -C xrdp-chansrv
```

A normal process has a state such as `S` or `Sl`. `Z` means the process is a
zombie. No output means no channel server is running for the user.

Check the session display and channel logs:

```bash
printf 'DISPLAY=%s\n' "$DISPLAY"
find "$HOME" -type f -name 'xrdp-chansrv*.log' -print 2>/dev/null
```

These checks are most valuable before logging out or reconnecting, because a
new session starts a fresh `xrdp-chansrv` process.

## Reproduce the successful source installation

Run this work from SSH. Restarting XRDP disconnects active graphical sessions,
so do not depend on the RDP window as the only way to administer the VM.

### 1. Back up configuration

```bash
backup_dir="/var/backups/xrdp-before-source-$(date +%Y%m%d-%H%M%S)"
sudo mkdir -p "$backup_dir"
sudo cp -a /etc/xrdp "$backup_dir/"
```

If the old Ubuntu packages are installed, record their versions and remove
them without purging the saved configuration:

```bash
apt policy xrdp xorgxrdp
sudo apt remove xrdp xorgxrdp
```

### 2. Install XRDP build dependencies

The known-good build enabled the common codec and integration features shown by
`xrdp --version`. Install the corresponding build tools and headers:

```bash
sudo apt update
sudo apt install -y \
  build-essential autoconf automake libtool pkg-config nasm \
  check libcmocka-dev systemd-dev \
  libpam0g-dev libssl-dev libx11-dev libxrandr-dev libxfixes-dev \
  libfreetype-dev libfuse3-dev libjpeg-dev libmp3lame-dev \
  libfdk-aac-dev libimlib2-dev libopus-dev libpixman-1-dev \
  libx264-dev libopenh264-dev
```

Some codec development packages may require Ubuntu's `universe` or
`multiverse` components to be enabled.

### 3. Build and install XRDP

These commands reproduce the version and feature set currently installed on
this VM:

```bash
mkdir -p "$HOME/src"
cd "$HOME/src"

XRDP_VERSION=0.10.6.1
wget -c \
  "https://github.com/neutrinolabs/xrdp/releases/download/v${XRDP_VERSION}/xrdp-${XRDP_VERSION}.tar.gz"
tar xzf "xrdp-${XRDP_VERSION}.tar.gz"
mv "xrdp-${XRDP_VERSION}" xrdp
cd xrdp

./bootstrap
./configure \
  --with-systemdsystemunitdir=/usr/lib/systemd/system \
  --enable-ibus \
  --enable-ipv6 \
  --enable-jpeg \
  --enable-fuse \
  --enable-mp3lame \
  --enable-fdkaac \
  --enable-opus \
  --enable-rfxcodec \
  --enable-painter \
  --enable-pixman \
  --enable-utmp \
  --with-imlib2 \
  --with-freetype2 \
  --enable-x264 \
  --enable-openh264 \
  --enable-vsock

make -j"$(nproc)"
sudo make install
sudo ldconfig
```

Create the compatibility links found on this machine:

```bash
sudo ln -sfn /usr/local/sbin/xrdp /usr/sbin/xrdp
sudo ln -sfn /usr/local/sbin/xrdp-sesman /usr/sbin/xrdp-sesman
```

### 4. Build and install xorgxrdp

Install the Xorg module build dependencies:

```bash
sudo apt install -y \
  build-essential autoconf automake libtool pkg-config nasm \
  xserver-xorg-dev xserver-xorg-core libepoxy-dev
```

Download and extract the matching 0.10 release:

```bash
cd "$HOME/src"

XORGXRDP_VERSION=0.10.5
wget -c \
  "https://github.com/neutrinolabs/xorgxrdp/releases/download/v${XORGXRDP_VERSION}/xorgxrdp-${XORGXRDP_VERSION}.tar.gz"
tar xzf "xorgxrdp-${XORGXRDP_VERSION}.tar.gz"
mv "xorgxrdp-${XORGXRDP_VERSION}" xorgxrdp
cd xorgxrdp

./bootstrap
./configure --prefix=/usr
make -j"$(nproc)"
sudo make install
sudo ldconfig
```

The important correction was using:

```bash
./configure --prefix=/usr
```

An earlier attempt added `--enable-glamor` and stopped with:

```text
configure: error: please install libgbm-dev or mesa-libgbm-devel
```

Glamor was not needed for this headless Azure XRDP desktop. Reconfiguring
without that option allowed the build to complete. If reconfiguring an existing
source tree, clean it first:

```bash
make distclean 2>/dev/null || true
./configure --prefix=/usr
```

Using `--prefix=/usr` places the modules where Ubuntu's Xorg searches for them.
It also installs the XRDP-specific Xorg configuration under `/etc/X11/xrdp`.

### 5. Verify the Xorg integration

```bash
ls -l /etc/X11/xrdp/xorg.conf

find /usr/lib/xorg/modules \
  \( -name 'libxorgxrdp.so' \
  -o -name 'xrdpdev_drv.so' \
  -o -name 'xrdpkeyb_drv.so' \
  -o -name 'xrdpmouse_drv.so' \) \
  -print
```

The known-good machine has all five required paths:

```text
/etc/X11/xrdp/xorg.conf
/usr/lib/xorg/modules/libxorgxrdp.so
/usr/lib/xorg/modules/drivers/xrdpdev_drv.so
/usr/lib/xorg/modules/input/xrdpkeyb_drv.so
/usr/lib/xorg/modules/input/xrdpmouse_drv.so
```

Missing `/etc/X11/xrdp/xorg.conf` or missing xorgxrdp modules causes XRDP to
authenticate and then fail to start the desktop. This was the reason for the
temporary post-upgrade login failure.

### 6. Restart and test

```bash
sudo systemctl daemon-reload
sudo systemctl enable xrdp
sudo systemctl restart xrdp-sesman xrdp
sudo systemctl status xrdp xrdp-sesman --no-pager
```

Reconnect with MSTSC, select the **Xorg** session if XRDP presents a session
choice, and test repeated text transfers larger than 32K characters.

## Final verification commands

```bash
xrdp --version | sed -n '1,8p'
systemctl show xrdp xrdp-sesman -p FragmentPath -p ExecStart
ps -o pid,ppid,stat,cmd -C xrdp-chansrv
```

Expected essentials:

- XRDP reports `0.10.6.1`.
- Both services are active and run binaries under `/usr/local/sbin`.
- The logged-in XRDP user has a non-zombie `xrdp-chansrv` process.
- Large and repeated Windows-to-Linux text pastes remain operational.

## Maintenance note

Because XRDP and xorgxrdp were installed with `make install`, APT does not own
or upgrade their files. Track both upstream projects, upgrade them as a
compatible pair, and retain the `/etc/xrdp` backup until the installation has
been stable for several days.
