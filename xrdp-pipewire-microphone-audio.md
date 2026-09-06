# XRDP microphone and speaker redirection with PipeWire

## Purpose

This document records the working audio setup for an Ubuntu 24.04 XRDP desktop.
It redirects:

- Linux application output to the Windows computer's speakers through
  `xrdp-sink`.
- The Windows computer's microphone into Linux applications through
  `xrdp-source`.

The server-side setup is currently healthy. A live microphone signal still
depends on MSTSC being configured to redirect recording and on Windows and the
Linux application granting microphone permission.

## Known-good state on this VM

This state was rechecked from a live XRDP session on September 6, 2026:

```text
Audio server:                  PulseAudio compatibility API on PipeWire 1.0.5
Session manager:               WirePlumber 0.4.17
pipewire-module-xrdp:          0.2-2
libpipewire modules for XRDP:  0.2-2
Default output:                xrdp-sink
Default input:                 xrdp-source
XRDP sample format:            signed 16-bit, stereo, 44100 Hz
```

The relevant Ubuntu packages are installed from Noble's `universe` repository:

```text
pipewire-module-xrdp
libpipewire-0.3-modules-xrdp
pipewire
pipewire-pulse
wireplumber
pulseaudio-utils
```

The upstream [pipewire-module-xrdp project](https://github.com/neutrinolabs/pipewire-module-xrdp)
provides one PipeWire module which supports both playback and microphone
capture over XRDP.

## Windows MSTSC settings

Configure this before connecting:

1. Open **Remote Desktop Connection** (`mstsc.exe`).
2. Select **Show Options**.
3. Open **Local Resources**.
4. Under **Remote audio**, select **Settings**.
5. Set **Remote audio playback** to **Play on this computer**.
6. Set **Remote audio recording** to **Record from this computer**.
7. Connect or reconnect to the XRDP desktop.

Changing these options does not retrofit an existing RDP connection. Reconnect
after enabling microphone redirection.

The equivalent saved `.rdp` properties are:

```text
audiomode:i:0
audiocapturemode:i:1
```

Windows microphone privacy settings must also allow desktop applications to
access the selected microphone.

## Install the Ubuntu components

Ubuntu 24.04 packages this integration, so no source build is needed:

```bash
sudo add-apt-repository universe
sudo apt update
sudo apt install -y \
  pipewire-audio pipewire-pulse wireplumber \
  pipewire-module-xrdp pulseaudio-utils
```

The `pipewire-module-xrdp` package depends on and installs the architecture-
specific `libpipewire-0.3-modules-xrdp` package.

Log out of the XRDP desktop and reconnect after installation. This matters
because the module loader is started by the graphical session's XDG autostart
mechanism.

## How this machine loads XRDP audio

The package installs this desktop autostart entry:

```text
/etc/xdg/autostart/pipewire-xrdp.desktop
```

It runs:

```text
/usr/libexec/pipewire-module-xrdp/load_pw_modules.sh
```

Inside an XRDP session, `xrdp-sesman` provides environment variables similar
to:

```text
XRDP_SESSION=1488
XRDP_SOCKET_PATH=/var/run/xrdp/1000
```

The loader checks those variables and the running PipeWire server, then loads:

```text
/usr/lib/x86_64-linux-gnu/pipewire-0.3/libpipewire-module-xrdp.so
```

It creates both virtual devices, sets them as the defaults, and adjusts
PipeWire to XRDP's 44100 Hz rate:

```text
xrdp-sink    virtual playback device
xrdp-source  virtual microphone device
```

The live session currently has these channel sockets:

```text
/run/xrdp/1000/xrdp_chansrv_audio_out_socket_10
/run/xrdp/1000/xrdp_chansrv_audio_in_socket_10
```

Their presence, together with the PipeWire nodes, confirms that both sides of
the XRDP audio bridge were created. It does not by itself prove that Windows is
sending a non-silent microphone signal.

In `/etc/xrdp/xrdp.ini`, the channels needed by this setup are enabled:

```ini
[Channels]
rdpsnd=true
drdynvc=true
```

`rdpsnd` carries playback. Microphone input uses the RDP audio-input dynamic
virtual channel, for which `drdynvc` must be available.

## Verify from the XRDP desktop

Run these commands as the logged-in desktop user, not with `sudo`.

Confirm that the user audio server is PipeWire:

```bash
pactl info | grep -E 'Server Name|Server Version|Default Sink|Default Source'
```

Expected essentials:

```text
Server Name: PulseAudio (on PipeWire ...)
Default Sink: xrdp-sink
Default Source: xrdp-source
```

List the devices:

```bash
pactl list short sinks
pactl list short sources
```

Expected XRDP entries:

```text
xrdp-sink
xrdp-sink.monitor
xrdp-source
```

Check the module loader and XRDP channel server:

```bash
ps -u "$USER" -o pid,ppid,stat,comm,args |
  grep -E '[x]rdp-chansrv|[l]ibpipewire-module-xrdp'
```

Check the live sockets without hard-coding the user ID or display number:

```bash
find "$XRDP_SOCKET_PATH" -maxdepth 1 \
  \( -name 'xrdp_chansrv_audio_in_socket_*' \
  -o -name 'xrdp_chansrv_audio_out_socket_*' \) \
  -print
```

An audio device showing `SUSPENDED` while idle is normal. PipeWire activates it
when an application starts recording or playing audio.

## Test the microphone end to end

In an XRDP terminal, start a recording:

```bash
pw-record \
  --target xrdp-source \
  --rate 44100 \
  --channels 2 \
  /tmp/xrdp-mic-test.wav
```

Speak into the Windows microphone for several seconds, then press `Ctrl+C`.
Play the recording back through the redirected XRDP output:

```bash
pw-play --target xrdp-sink /tmp/xrdp-mic-test.wav
```

If the recording contains the spoken audio, Windows capture, XRDP input, and
PipeWire routing all work end to end.

For a browser microphone test, also grant microphone permission to the website
and select `xrdp-source` if the browser offers an input-device chooser.

## Troubleshooting

### `xrdp-source` or `xrdp-sink` is missing

Confirm this is an XRDP session and that the loader exists:

```bash
printf 'XRDP_SESSION=%s\nXRDP_SOCKET_PATH=%s\n' \
  "${XRDP_SESSION:-}" "${XRDP_SOCKET_PATH:-}"
ls -l /usr/libexec/pipewire-module-xrdp/load_pw_modules.sh
```

Both environment values should be non-empty. From inside the XRDP desktop,
load the module manually:

```bash
/usr/libexec/pipewire-module-xrdp/load_pw_modules.sh
```

Then repeat the `pactl` checks. If PipeWire itself is unhealthy:

```bash
systemctl --user restart pipewire pipewire-pulse wireplumber
/usr/libexec/pipewire-module-xrdp/load_pw_modules.sh
```

### Devices exist, but the microphone is silent

Check all three permission layers:

1. MSTSC has **Remote audio recording → Record from this computer**.
2. Windows allows desktop applications to use the microphone.
3. The Linux browser or application has microphone permission and uses
   `xrdp-source`.

Reconnect the RDP session after changing the MSTSC setting.

### The wrong devices are selected

Restore the XRDP defaults:

```bash
pactl set-default-sink xrdp-sink
pactl set-default-source xrdp-source
```

Applications already running may cache their device choice. Restart the
application after changing the defaults.

### PulseAudio files are present under `/etc/xrdp/pulse`

This machine has old PulseAudio configuration files, but no native PulseAudio
daemon is serving the desktop. The active server reports:

```text
PulseAudio (on PipeWire 1.0.5)
```

`pactl` works because `pipewire-pulse` provides the PulseAudio-compatible API.
The active XRDP audio implementation is `pipewire-module-xrdp`, not the old
PulseAudio XRDP modules.

## Security note

Microphone redirection makes the Windows microphone available to applications
inside the remote Linux session. Enable **Record from this computer** only for
trusted remote systems and retain normal browser/application permission
prompts.

## References

- [Microsoft RDP properties, including audio capture and playback](https://learn.microsoft.com/en-us/azure/virtual-desktop/rdp-properties#audiocapturemode)
- [XRDP audio-redirection wiki](https://github.com/neutrinolabs/xrdp/wiki/How-to-set-up-audio-redirection)
- [pipewire-module-xrdp upstream repository](https://github.com/neutrinolabs/pipewire-module-xrdp)
- [Ubuntu Noble pipewire-module-xrdp package](https://packages.ubuntu.com/noble/pipewire-module-xrdp)
