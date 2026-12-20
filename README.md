<div align="center">
<img width="100%" alt="Kaito-Machine" src="https://capsule-render.vercel.app/api?type=waving&color=gradient&customColorList=12,20,35&height=300&section=header&text=Kaito-Machine&fontSize=88&fontColor=ffffff&animation=twinkling&fontAlignY=34&desc=Windows%20%7C%20Ubuntu%20%7C%20macOS%20Remote%20Machines&descAlignY=62&descSize=23"/>
</div>

<div align="center">
<img src="https://img.shields.io/badge/Windows-11_Pro-0078D6?style=for-the-badge&logo=windows&logoColor=white" alt="Windows 11 Pro"/>
<img src="https://img.shields.io/badge/Ubuntu-24.04_XFCE-E95420?style=for-the-badge&logo=ubuntu&logoColor=white" alt="Ubuntu 24.04 XFCE"/>
<img src="https://img.shields.io/badge/macOS-SSH_%2B_VNC-000000?style=for-the-badge&logo=apple&logoColor=white" alt="macOS SSH and VNC"/>
<img src="https://img.shields.io/badge/Docker-Dockur-2496ED?style=for-the-badge&logo=docker&logoColor=white" alt="Docker Dockur"/>
<br/>
<img src="https://img.shields.io/badge/Tailscale-Private-242424?style=for-the-badge&logo=tailscale&logoColor=white" alt="Tailscale private"/>
<a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue?style=for-the-badge" alt="License MIT"/></a>
</div>

Remote Windows 11, Ubuntu 24.04, and macOS machines on GitHub runners.
Windows runs in Docker and connects by RDP. Ubuntu runs XFCE and connects by RDP over Tailscale. macOS connects by SSH and Screen Sharing.

## Available machines

| | Windows | Ubuntu Linux | macOS |
|---|---|---|---|
| Runs on | Linux runner, in Docker | GitHub `ubuntu-24.04` runner | macOS runner, Apple hardware |
| Connect with | RDP | RDP over Tailscale | SSH, Screen Sharing |
| Default user | `kaito` | `runner` | `runner` |
| Guide | [Windows guide](docs/WINDOWS.MD) | [Ubuntu desktop guide](docs/UBUNTU.md) | [macOS guide](docs/MACOS.md) |

## Quick start (Ubuntu desktop)

1. Copy this repo and enable **Actions**.
2. Add these repository secrets in **Settings -> Secrets and variables -> Actions**:
   - `LINUX_PASSWORD` — strong password, at least 12 characters; no colon or newline
   - `TAILSCALE_AUTH_KEY` — a reusable, ephemeral auth key with a tag identity; existing keys work only if they meet these requirements
3. If device approval is enabled, pre-approve the key's tag. Ensure its Tailscale policy permits your devices to connect to TCP 3389 on the runner.
4. Go to **Actions -> Kaito - Linux (Ubuntu) -> Run workflow** and choose a session length.
5. Connect to the RDP address in the job summary from a device on the same tailnet. User: `runner`; password: your `LINUX_PASSWORD` secret.

RDP is blocked on non-Tailscale interfaces. The Ubuntu runner is temporary: files are deleted when the workflow ends. A session can last up to 330 minutes from job start, setup included.

## Quick start (Windows)

1. Copy this repo and enable **Actions**.
2. Add these secrets in **Settings -> Secrets and variables -> Actions**:
   - `RDP_PASSWORD` — required, at least 8 characters
   - `TAILSCALE_AUTH_KEY` — for the default private mode
   - `NGROK_AUTH_TOKEN` — only for `access=ngrok`
   - Optional: `SNAPSHOT_KEY`, `WINDOWS_PRODUCT_KEY`
3. Go to **Actions -> Kaito - Windows -> Run workflow** and start it.
4. Wait for setup to finish. First boot takes about 30–90 minutes.
5. Connect with RDP. User name: `kaito`. Password: your `RDP_PASSWORD` secret.

Keep the password and keys private. Use a separate GitHub account for this,
not your main work account. One run lasts at most 360 minutes, setup included.

## Windows access modes

| Mode | Secret needed | Who can connect |
|---|---|---|
| `tailscale` (default) | `TAILSCALE_AUTH_KEY` | Only devices on your tailnet |
| `bore` | none | Anyone who knows the address |
| `ngrok` | `NGROK_AUTH_TOKEN` | Anyone who knows the address |

For Windows `tailscale`, join the same tailnet on your phone/PC and allow TCP 3389
in the tailnet ACL. `bore` and `ngrok` are public — use a strong password.

## Windows options

- `win11_version` — Windows 11 Pro (default), Windows 11 LTSC, Windows 11 Enterprise, Windows 10 Pro, Windows 10 LTSC, Windows 10 Enterprise, Windows 2022, or Windows 2025
- `dockur_ram`, `dockur_cores`, `dockur_disk` — defaults `8G`, `4`, `64G`
- `dev_tools=basic` — installs Git, Python, Node.js, and VS Code in Windows
- `custom_wallpaper=yes` — use `oem/wallpaper.jpg` (replace it with your own image)
- `auto_extend=yes` — start the next session when it ends

All Windows options: see [docs/WINDOWS.MD](docs/WINDOWS.MD).

## Windows snapshot (skip the long install)

- Capture once with `dockur_capture_snapshot=yes` and a short session.
  The disk is saved as encrypted release files.
- Later runs use the newest snapshot automatically (`dockur_snapshot=auto`).
- The guest password stays the one used at capture time.
- **Warning:** a snapshot is a full Windows disk. Capture only in a
  **private** repo. Never share the snapshot files.

## Files

- `.github/workflows/kaito-windows.yml` — Windows run workflow (schema 10)
- `.github/workflows/kaito-linux.yml` — Ubuntu 24.04 XFCE desktop workflow
- `.github/workflows/kaito-macos.yml` — macOS run workflow
- `scripts/linux/` — Windows setup, access, snapshot, session, and Ubuntu desktop scripts
- `scripts/macos/` — macOS setup, access, and session scripts
- `oem/` — files installed inside Windows at setup
- `tools/check-tunnel.py` — checks if a public address answers
- `docs/` — Windows, Ubuntu, and macOS guides

## Good to know

- The Windows and Ubuntu passwords are never printed in workflow logs.
- Ubuntu and macOS sessions use temporary hosted runners; save files before those jobs end. Windows guest persistence is available through the snapshot feature above.
- If setup fails, check the log of the failed step in the Actions run.
- Script syntax is checked by the validation workflows.
- GitHub can suspend accounts that misuse runners. Follow GitHub's rules.

<div align="center">
<img width="100%" alt="Kaito-Machine" src="https://capsule-render.vercel.app/api?type=waving&color=gradient&customColorList=12,20,35&height=140&section=footer&text=Kaito-Machine&fontSize=42&fontColor=ffffff&animation=twinkling&fontAlignY=60"/>
</div>
