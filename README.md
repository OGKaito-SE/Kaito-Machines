<div align="center">
<img width="100%" alt="Kaito-Machine" src="https://capsule-render.vercel.app/api?type=waving&color=gradient&customColorList=12,20,35&height=220&section=header&text=Kaito-Machine&fontSize=70&fontColor=ffffff&animation=twinkling&fontAlignY=38&desc=Windows%20%7C%20macOS%20%7C%20Linux&descAlignY=58&descSize=19"/>
</div>

Run Windows 11 in Docker on a GitHub runner, then connect to it with RDP.
Access is private by default (Tailscale). Public access is optional.

Full guide: [docs/WINDOWS11-DOCKUR.md](docs/WINDOWS11-DOCKUR.md)

## Quick start

1. Copy this repo and enable **Actions**.
2. Add these secrets in **Settings → Secrets and variables → Actions**:
   - `RDP_PASSWORD` — required, at least 8 characters
   - `TAILSCALE_AUTH_KEY` — for the default private mode
   - `NGROK_AUTH_TOKEN` — only for `access=ngrok`
   - Optional: `SNAPSHOT_KEY`, `WINDOWS_PRODUCT_KEY`
3. Go to **Actions → Kaito - Dockur → Run workflow** and start it.
4. Wait for setup to finish. First boot takes about 30–90 minutes.
5. Connect with RDP. User name: `kaito`. Password: your `RDP_PASSWORD` secret.

Keep the password and keys private. Use a separate GitHub account for this,
not your main work account. One run lasts at most 360 minutes, setup included.

## Access modes

| Mode | Secret needed | Who can connect |
|---|---|---|
| `tailscale` (default) | `TAILSCALE_AUTH_KEY` | Only devices on your tailnet |
| `bore` | none | Anyone who knows the address |
| `ngrok` | `NGROK_AUTH_TOKEN` | Anyone who knows the address |

For `tailscale`, join the same tailnet on your phone/PC and allow TCP 3389
in the tailnet ACL. `bore` and `ngrok` are public — use a strong password.

## Main options

- `win11_version` — `11`, `11e`, `2022`, or `2025` (default `11`)
- `dockur_ram`, `dockur_cores`, `dockur_disk` — defaults `8G`, `4`, `64G`
- `dev_tools=basic` — installs Git, Python, Node.js, and VS Code in Windows
- `custom_wallpaper=yes` — use `oem/wallpaper.jpg` (replace it with your own image)
- `auto_extend=yes` — start the next session when this one ends

All options: see [docs/WINDOWS11-DOCKUR.md](docs/WINDOWS11-DOCKUR.md).

## Snapshot (skip the long install)

- Capture once with `dockur_capture_snapshot=yes` and a short session.
  The disk is saved as encrypted release files.
- Later runs use the newest snapshot automatically (`dockur_snapshot=auto`).
- The guest password stays the one used at capture time.
- **Warning:** a snapshot is a full Windows disk. Capture only in a
  **private** repo. Never share the snapshot files.

## macOS (optional)

Run **Kaito - macOS** for a remote Mac by SSH/VNC over Tailscale.
Secrets needed: `MAC_PASSWORD`, `AUTHORIZED_KEYS`, `TAILSCALE_AUTHKEY`.
Guide: [docs/MACOS.md](docs/MACOS.md)

## Files

- `.github/workflows/kaito-dockur.yml` — the run workflow (schema 10)
- `scripts/linux/` — setup, access, snapshot, and session scripts
- `oem/` — files installed inside Windows at setup
- `tools/check-tunnel.py` — checks if a public address answers

## Good to know

- The password is never printed or saved as a file you can download.
- If setup fails, check the log of the failed step in the Actions run.
- Script syntax is checked by the **Validate Dockur Linux scripts** workflow.
- GitHub can suspend accounts that misuse runners. Follow GitHub's rules.
