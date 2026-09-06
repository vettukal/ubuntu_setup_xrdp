# XRDP image clipboard paste with Ctrl+Shift+V

## Purpose

When an image is copied from a local computer into an XRDP Linux session, the
remote clipboard may expose it only as `image/bmp`. Chrome and Chromium web
editors do not always accept that clipboard format as a pasted image.

This setup binds `Ctrl+Shift+V` globally in XFCE. Pressing the shortcut:

1. Reads the BMP image from the XRDP clipboard.
2. Converts it to PNG with ImageMagick.
3. Publishes the PNG back to the X11 clipboard.
4. Sends an ordinary `Ctrl+V` to the currently focused window.

## Environment

This solution was implemented and tested with:

- An XRDP desktop session
- XFCE
- X11
- Chrome/Chromium

It uses XFCE's built-in application shortcuts, so it does not require a
separate hotkey daemon.

## Dependencies

Install the required commands:

```bash
sudo apt update
sudo apt install xclip imagemagick xdotool
```

`notify-send` is optional. On Debian and Ubuntu it is provided by
`libnotify-bin`:

```bash
sudo apt install libnotify-bin
```

## Install the scripts

From the root of this repository, run:

```bash
mkdir -p "$HOME/bin"
install -m 755 scripts/fix-image-clipboard "$HOME/bin/fix-image-clipboard"
install -m 755 scripts/fix-image-clipboard-and-paste \
  "$HOME/bin/fix-image-clipboard-and-paste"
```

Adding `$HOME/bin` to `PATH` is useful when running the converter manually,
but the keyboard shortcut uses an absolute path and does not depend on it:

```bash
printf '%s\n' 'export PATH="$HOME/bin:$PATH"' >> "$HOME/.bashrc"
source "$HOME/.bashrc"
```

## Create the XFCE shortcut

Run this command from inside the graphical XFCE session:

```bash
xfconf-query \
  -c xfce4-keyboard-shortcuts \
  -p '/commands/custom/<Primary><Shift>v' \
  -n -t string \
  -s "$HOME/bin/fix-image-clipboard-and-paste"
```

In XFCE shortcut notation, `<Primary>` means the Ctrl key. The binding takes
effect immediately and persists across XFCE logins.

The same binding can be viewed or changed in:

**XFCE Settings → Keyboard → Application Shortcuts**

XFCE stores the setting on disk in:

```text
~/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-keyboard-shortcuts.xml
```

Its XML entry is equivalent to:

```xml
<property name="&lt;Primary&gt;&lt;Shift&gt;v"
          type="string"
          value="/home/USERNAME/bin/fix-image-clipboard-and-paste"/>
```

Do not edit the XML while XFCE is running. Use `xfconf-query` or the Keyboard
settings panel so the live XFCE configuration stays synchronized.

## Use it

1. Copy an image on the computer connecting to XRDP.
2. Focus an image-capable input in Chrome or Chromium.
3. Press `Ctrl+Shift+V` once.

The wrapper converts the clipboard and pastes the converted image into the
focused field. If the clipboard does not contain `image/bmp`, it exits without
sending a paste and displays a desktop notification when `notify-send` is
available.

## Verify the setup

See which image formats the clipboard currently exposes:

```bash
xclip -selection clipboard -t TARGETS -o
```

An image arriving through XRDP should include:

```text
image/bmp
```

After conversion, the targets should include:

```text
image/png
```

Check the active shortcut command:

```bash
xfconf-query \
  -c xfce4-keyboard-shortcuts \
  -p '/commands/custom/<Primary><Shift>v'
```

The expected output is the absolute path to
`fix-image-clipboard-and-paste` in the current user's `bin` directory.

## How the automatic paste works

XFCE starts the wrapper while Ctrl and Shift may still be logically pressed.
After conversion, the wrapper releases those modifiers with `xdotool`, waits
briefly, and synthesizes `Ctrl+V`. The window that was focused when the
shortcut was pressed remains focused and receives the paste.

Conversion output and errors are written to:

```text
/tmp/fix-image-clipboard.log
```

The temporary converted images are:

```text
/tmp/xrdp-clipboard.bmp
/tmp/xrdp-clipboard.png
```

## Troubleshooting

### The command reports that `image/bmp` is missing

Inspect the clipboard targets:

```bash
xclip -selection clipboard -t TARGETS -o
```

Copy the source image again and rerun the check. Clipboard contents can change
when another application copies text or other data.

### The image converts but does not paste

Confirm that `xdotool` exists and that the session is X11:

```bash
command -v xdotool
printf '%s\n' "$XDG_SESSION_TYPE"
```

This implementation is for X11. `xdotool` cannot synthesize keystrokes in a
native Wayland session.

Also inspect the conversion log:

```bash
sed -n '1,120p' /tmp/fix-image-clipboard.log
```

### The shortcut does nothing

Check that XFCE has the binding and that both scripts are executable:

```bash
xfconf-query \
  -c xfce4-keyboard-shortcuts \
  -p '/commands/custom/<Primary><Shift>v'
ls -l "$HOME/bin/fix-image-clipboard" \
      "$HOME/bin/fix-image-clipboard-and-paste"
```

## Remove the shortcut

Remove only this XFCE keybinding with:

```bash
xfconf-query \
  -c xfce4-keyboard-shortcuts \
  -p '/commands/custom/<Primary><Shift>v' \
  -r
```

The scripts can then be removed separately if they are no longer needed.
