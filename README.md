<div align="center">
<img width="100%" alt="Kaito-Machine" src="https://capsule-render.vercel.app/api?type=waving&color=gradient&customColorList=12,20,35&height=220&section=header&text=Kaito-Machine&fontSize=70&fontColor=ffffff&animation=twinkling&fontAlignY=38&desc=Windows%20%7C%20macOS%20%7C%20Linux%20Remote%20Machines&descAlignY=58&descSize=19"/>
</div>

<div align="center">
<img src="https://readme-typing-svg.demolab.com?font=Fira+Code&weight=600&size=24&pause=1000&color=2F80ED&center=true&vCenter=true&width=700&lines=Windows+11+Pro+-+RDP+access;macOS+-+SSH+%2B+Screen+Sharing;Private+by+default+-+Tailscale;Linux+Docker+host+for+Windows" alt="Windows 11 Pro - RDP access, macOS - SSH + Screen Sharing, Private by default - Tailscale, Linux Docker host for Windows"/>
<br/>
<img src="https://img.shields.io/badge/Windows-11_Pro-0078D6?style=for-the-badge&logo=windows&logoColor=white" alt="Windows 11 Pro"/>
<img src="https://img.shields.io/badge/macOS-SSH_%2B_VNC-000000?style=for-the-badge&logo=apple&logoColor=white" alt="macOS SSH and VNC"/>
<img src="https://img.shields.io/badge/Linux-Dockur-FCC624?style=for-the-badge&logo=linux&logoColor=black" alt="Linux Dockur"/>
<img src="https://img.shields.io/badge/Docker-Dockur-2496ED?style=for-the-badge&logo=docker&logoColor=white" alt="Docker Dockur"/>
<br/>
<img src="https://img.shields.io/badge/Tailscale-Private-242424?style=for-the-badge&logo=tailscale&logoColor=white" alt="Tailscale private"/>
<a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue?style=for-the-badge" alt="License MIT"/></a>
</div>

Remote Windows 11 and macOS machines on GitHub runners.
Windows runs in Docker and connects by RDP. macOS connects by SSH and Screen Sharing.
Access is private by default (Tailscale). Public access is optional for Windows.

## 🖥️ Windows or macOS?

| | Windows | macOS |
|---|---|---|
| Runs on | Linux runner, in Docker | macOS runner, Apple hardware |
| Connect with | RDP | SSH, Screen Sharing |
| Default user | `kaito` | `runner` |
| Guide | [Windows guide](docs/WINDOWS11-DOCKUR.md) | [macOS guide](docs/MACOS.md) |

## 🚀 Quick start (Windows)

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

## 🔐 Access modes

| Mode | Secret needed | Who can connect |
|---|---|---|
| `tailscale` (default) | `TAILSCALE_AUTH_KEY` | Only devices on your tailnet |
| `bore` | none | Anyone who knows the address |
| `ngrok` | `NGROK_AUTH_TOKEN` | Anyone who knows the address |

For `tailscale`, join the same tailnet on your phone/PC and allow TCP 3389
in the tailnet ACL. `bore` and `ngrok` are public — use a strong password.

## ⚙️ Main options

- `win11_version` — `11`, `11e`, `2022`, or `2025` (default `11`)
- `dockur_ram`, `dockur_cores`, `dockur_disk` — defaults `8G`, `4`, `64G`
- `dev_tools=basic` — installs Git, Python, Node.js, and VS Code in Windows
- `custom_wallpaper=yes` — use `oem/wallpaper.jpg` (replace it with your own image)
- `auto_extend=yes` — start the next session when this one ends

All options: see [docs/WINDOWS11-DOCKUR.md](docs/WINDOWS11-DOCKUR.md).

## ⚡ Snapshot (skip the long install)

- Capture once with `dockur_capture_snapshot=yes` and a short session.
  The disk is saved as encrypted release files.
- Later runs use the newest snapshot automatically (`dockur_snapshot=auto`).
- The guest password stays the one used at capture time.
- **Warning:** a snapshot is a full Windows disk. Capture only in a
  **private** repo. Never share the snapshot files.

## 📂 Files

- `.github/workflows/kaito-dockur.yml` — Windows run workflow (schema 10)
- `.github/workflows/kaito-macos.yml` — macOS run workflow
- `scripts/linux/` — Windows setup, access, snapshot, and session scripts
- `scripts/macos/` — macOS setup, access, and session scripts
- `oem/` — files installed inside Windows at setup
- `tools/check-tunnel.py` — checks if a public address answers
- `docs/` — Windows and macOS guides

## 💡 Good to know

- The password is never printed or saved as a file you can download.
- If setup fails, check the log of the failed step in the Actions run.
- Script syntax is checked by the **Validate Dockur Linux scripts** workflow.
- GitHub can suspend accounts that misuse runners. Follow GitHub's rules.

<div align="center">
<img width="100%" alt="Kaito-Machine" src="https://capsule-render.vercel.app/api?type=waving&color=gradient&customColorList=12,20,35&height=140&section=footer&text=Kaito-Machine&fontSize=42&fontColor=ffffff&animation=twinkling&fontAlignY=60"/>
</div>
