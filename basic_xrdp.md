# Basic XRDP setup on Vast.ai

Install an XFCE desktop in a running Vast.ai Ubuntu container and connect from Windows Remote Desktop (`mstsc`) through your existing SSH connection.

## 1. Install XRDP on the container

Run this in your Vast.ai SSH session as `root`.

```bash
apt-get update && apt-get install -y --no-install-recommends \
  xfce4 xfce4-terminal xrdp xorgxrdp xauth dbus-x11 ssl-cert

id -u vince >/dev/null 2>&1 || adduser --disabled-password --gecos "" vince

cat > /home/vince/.xsession <<'EOF'
#!/bin/sh
unset DBUS_SESSION_BUS_ADDRESS XDG_RUNTIME_DIR
exec dbus-launch --exit-with-session startxfce4
EOF

chown vince:vince /home/vince/.xsession
chmod 700 /home/vince/.xsession
adduser xrdp ssl-cert

sed -i 's|^port=3389$|port=tcp://.:3389|' /etc/xrdp/xrdp.ini
/etc/init.d/xrdp restart
ss -ltn 'sport = :3389'
```

The last command should show XRDP listening on `127.0.0.1:3389` inside the container. Set the desktop password separately.

```bash
passwd vince
```

## 2. Open the SSH tunnel from Windows

Run this in Windows PowerShell and leave the window open. For a different rental, use the host and SSH port from your Vast.ai connection details. Adjust the key path if you saved your private key under another name.

```powershell
ssh -i "$env:USERPROFILE\.ssh\vastai_ed25519" -o ExitOnForwardFailure=yes -p 20383 -N -L 127.0.0.1:13389:127.0.0.1:3389 root@76.71.171.67
```

## 3. Open the desktop

Run this in a second PowerShell window.

```powershell
mstsc /v:127.0.0.1:13389
```

On the XRDP login screen, choose **Xorg**, enter **`vince`**, and use the password you set with `passwd vince`.

## 4. Install Codex CLI

Open a terminal in the XFCE desktop as `vince` so Codex is installed for your desktop account.

```bash
curl -fsSL https://chatgpt.com/codex/install.sh | sh
```

Open a new terminal and run `codex` to sign in. [OpenAI Codex CLI guide](https://learn.chatgpt.com/docs/codex/cli)

## 5. Install Google Chrome

Run this in the `root` SSH session. This downloads Google's 64-bit Intel/AMD Ubuntu package and uses APT to install its dependencies.

```bash
chrome_deb=$(mktemp --suffix=.deb) &&
  curl -fsSL -o "$chrome_deb" https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb &&
  chmod a+r "$chrome_deb" &&
  apt-get update &&
  apt-get install -y "$chrome_deb" &&
  rm -f "$chrome_deb"
```

Launch **Google Chrome** from the XFCE applications menu while signed in as `vince`. [Google Chrome installation guide](https://support.google.com/chrome/answer/95346)
