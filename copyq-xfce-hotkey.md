# CopyQ clipboard history with Ctrl+backtick

## Purpose

This setup installs CopyQ and binds `Ctrl+backtick` (the key above Tab) to show
or hide its clipboard-history window. It is intended for an Ubuntu XRDP desktop
running XFCE and X11.

The setup also installs the CopyQ plugins, starts clipboard monitoring, and
enables CopyQ at login.

## Automatic setup

Open a terminal inside the graphical XFCE session. From the root of this
repository, run:

```bash
./scripts/setup-copyq-xfce
```

Run the script as the normal desktop user. It asks for `sudo` only to install
the Ubuntu packages. It is safe to run again: the package installation and
shortcut configuration are idempotent.

The script installs:

```text
copyq
copyq-plugins
```

It creates this XFCE application shortcut:

```text
Ctrl+backtick -> copyq toggle
```

In XFCE shortcut notation, the property is:

```text
/commands/custom/<Primary>grave
```

`<Primary>` is Ctrl, and `grave` is the backtick key on a US keyboard.

## Use it

1. Copy text or an image normally.
2. Press `Ctrl+backtick` from any application.
3. Type to search the clipboard history.
4. Select an entry and press Enter.

Pressing the global shortcut again hides the CopyQ window.

## Verify the setup

Check the installed packages:

```bash
dpkg-query -W copyq copyq-plugins
```

Check the XFCE shortcut:

```bash
xfconf-query \
  -c xfce4-keyboard-shortcuts \
  -p '/commands/custom/<Primary>grave'
```

The expected output is:

```text
copyq toggle
```

Check CopyQ's autostart setting:

```bash
copyq config autostart
```

The expected output is `true`. CopyQ's generated autostart entry is stored at:

```text
~/.config/autostart/copyq.desktop
```

The shortcut can also be viewed or changed in:

**XFCE Settings -> Keyboard -> Application Shortcuts**

## Troubleshooting

### CopyQ opens from the panel but the shortcut does nothing

Confirm that the session is XFCE and the XFCE settings daemon is running:

```bash
pgrep -a xfce4-session
pgrep -a xfsettingsd
```

Then rerun the setup script from a terminal inside that graphical session.
Do not configure the shortcut with GNOME `gsettings`: XFCE does not monitor
GNOME's custom-shortcut settings.

### The key above Tab uses a different keyboard symbol

Inspect X11 keycode 49:

```bash
xmodmap -pke | awk '$1 == "keycode" && $2 == "49" { print }'
```

For the US layout, the result includes `grave`, which matches the setup script.
For another layout, add the shortcut through XFCE Settings so XFCE records the
correct symbol for that keyboard.

### CopyQ is not running

Start it without opening the history window:

```bash
copyq --start-server hide
```

## Remove the shortcut or CopyQ

Remove only the XFCE shortcut:

```bash
xfconf-query \
  -c xfce4-keyboard-shortcuts \
  -p '/commands/custom/<Primary>grave' \
  -r
```

Disable CopyQ autostart and stop it:

```bash
copyq config autostart false
copyq exit
```

To uninstall the packages as well:

```bash
sudo apt remove copyq copyq-plugins
```
