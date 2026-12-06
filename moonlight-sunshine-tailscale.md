# Stream the Ubuntu desktop with Sunshine, Moonlight, and Tailscale

Sunshine runs on the Ubuntu GPU host and streams its existing desktop session. Moonlight runs on the Mac. Tailscale connects the two devices without public port forwarding.

## Connect both devices to Tailscale

Install Tailscale on Ubuntu if it is missing. Use the [official Linux installation instructions](https://tailscale.com/download/linux). On this host it was already installed, but its service was stopped.

From an authorized root shell on Ubuntu, run these commands on separate lines:

```bash
systemctl start tailscaled
tailscale up
tailscale ip -4
```

Open the sign-in link printed by `tailscale up`. Connect Tailscale on the Mac to the same tailnet and check that both devices appear connected in the Machines page. Use the IPv4 address printed by the Ubuntu host throughout this guide.

## Configure Sunshine

This host runs Sunshine as a system service under the Ubuntu account `user`. The config is at `/home/user/.config/sunshine/sunshine.conf`. On another machine, use the account and config path for its running Sunshine instance.

Open `https://<ubuntu-tailscale-ip>:47990/` from the Mac. If Sunshine accepts the sign-in but blocks PIN submission with **CSRF Protection Error**, add the exact Tailscale web origin to the existing `csrf_allowed_origins` entry in the config, keeping the other entries. Use the scheme, address, and port without a path or trailing slash:

```ini
csrf_allowed_origins = https://localhost:47990,https://127.0.0.1:47990,https://<ubuntu-tailscale-ip>:47990
```

Replace the placeholder with the real Ubuntu address. Restart the service from the root shell and confirm it is active:

```bash
systemctl restart sunshine.service
systemctl is-active sunshine.service
```

If credentials need resetting, run the following in a Bash terminal as the account that runs Sunshine. A reset from a root login shell updates root's credentials instead of the service account's. Restart Sunshine after a successful reset.

```bash
read -rsp 'New Sunshine password: ' sunshine_password
printf '\n'
sunshine --creds '<sunshine-username>' "$sunshine_password"
unset sunshine_password
```

Use the username with the exact capitalization set by the command. On the Ubuntu desktop, `https://localhost:47990/` also works for opening Sunshine.

## Pair Moonlight and open the desktop

1. On the Mac, open Moonlight and click the monitor with a **+** in the upper right. Enter the Ubuntu Tailscale IPv4 address.
2. Click the Ubuntu host tile. Leave the pairing dialog open while you enter its current four-digit PIN and a device label on Sunshine's **PIN** page.
3. Once connected, choose **Desktop** in Moonlight to access the existing Ubuntu session and bring the running game window forward.

## Troubleshoot pairing

- **Sunshine says Success, but Moonlight is still locked.** The web confirmation means Sunshine accepted the submission. On this host, Moonlight connected automatically after the restart. Quit and reopen Moonlight and check the host tile before creating another PIN. If a lock remains, start a fresh pairing attempt and use the current PIN.
- **Moonlight shows the host as unreachable or remains stuck pairing.** Confirm Tailscale is connected on both devices. From Terminal on the Mac, check the two TCP ports used to establish the connection. These checks do not verify the UDP traffic needed during streaming.

  ```bash
  ubuntu_tailscale_ip='<ubuntu-tailscale-ip>'
  nc -vz -G 5 "$ubuntu_tailscale_ip" 47989
  nc -vz -G 5 "$ubuntu_tailscale_ip" 47984
  ```

[Moonlight setup guide](https://github.com/moonlight-stream/moonlight-docs/wiki/Setup-Guide)
