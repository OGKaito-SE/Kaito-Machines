<div align="center">
<img width="100%" alt="Kaito-Machine" src="https://capsule-render.vercel.app/api?type=waving&color=gradient&customColorList=12,20,35&height=300&section=header&text=Kaito-Machine&fontSize=88&fontColor=ffffff&animation=twinkling&fontAlignY=34&desc=Windows%20%7C%20Linux%20%7C%20macOS%20Remote%20Machines&descAlignY=62&descSize=23"/>
</div>

<div align="center">
<img src="https://img.shields.io/badge/Windows-11_Pro-0078D6?style=for-the-badge&logo=windows&logoColor=white" alt="Windows 11 Pro"/>
<img src="https://img.shields.io/badge/Linux-Ubuntu%20%7C%20Debian%20%7C%20Kali%20%7C%20Fedora-E95420?style=for-the-badge&logo=linux&logoColor=white" alt="Linux distributions with XFCE"/>
<img src="https://img.shields.io/badge/macOS-SSH_%2B_VNC-000000?style=for-the-badge&logo=apple&logoColor=white" alt="macOS SSH and VNC"/>
<img src="https://img.shields.io/badge/Docker-Dockur-2496ED?style=for-the-badge&logo=docker&logoColor=white" alt="Docker Dockur"/>
<br/>
<img src="https://img.shields.io/badge/Tailscale-Private-242424?style=for-the-badge&logo=tailscale&logoColor=white" alt="Tailscale private"/>
<a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue?style=for-the-badge" alt="License MIT"/></a>
</div>

Kaito-Machine starts temporary Windows, Linux XFCE, and macOS sessions on GitHub-hosted runners.

## Choose a machine

| Machine | Options | Connection | Guide |
|---|---|---|---|
| Windows | Windows 11 Pro, LTSC, Enterprise; Windows 10 Pro, LTSC, Enterprise; Windows Server 2022 or 2025 | RDP | [Windows guide](docs/WINDOWS.MD) |
| Linux XFCE | Ubuntu 22.04, 24.04, 26.04; Debian 13; Kali Linux; Fedora | RDP over Tailscale | [Linux guide](docs/LINUX.md) |
| macOS | GitHub-hosted Mac runner | SSH or Screen Sharing | [macOS guide](docs/MACOS.md) |

## Quick start

1. Copy or fork this repository and enable **Actions**.
2. Add the secrets for your machine. Use the [Secrets Setup guide](docs/SECRETS.md).
3. Run the matching workflow from **Actions**.

### Linux XFCE

Add `LINUX_PASSWORD` and `TAILSCALE_AUTH_KEY`. The password must have 12 or more characters, with no colon or newline. Run **Kaito - Linux**, choose a distribution and session length, then connect to the RDP address in the job summary. Use user `runner`. Allow TCP 3389 in your Tailscale policy.

### Windows

Add `RDP_PASSWORD` and the token for your access mode. Run **Kaito - Windows** and select a Windows version. Connect with user `kaito` and the password in `RDP_PASSWORD`. First setup usually takes 30-90 minutes.

### macOS

Add `MAC_PASSWORD` and `TAILSCALE_AUTH_KEY`. `AUTHORIZED_KEYS` is optional. Run **Kaito - macOS**, then connect using the details in the job output. SSH is available; Screen Sharing is experimental.

## Windows access modes

| Mode | Secret | Who can connect |
|---|---|---|
| `tailscale` | `TAILSCALE_AUTH_KEY` | Devices on your tailnet |
| `bore` | None | Anyone with the address |
| `ngrok` | `NGROK_AUTH_TOKEN` | Anyone with the address |

Bore and Ngrok provide public addresses. Use a strong RDP password. See the [Windows guide](docs/WINDOWS.MD) for all options.

## Windows options and snapshots

Choose a Windows edition, RAM, CPU cores, disk size, wallpaper, and optional development tools when starting a run. `auto_extend=yes` starts the next session when the current one ends.

To keep a Windows disk, enable snapshot capture and use a private repository. Later runs can restore the newest snapshot. The Windows user and password stay as they were when the snapshot was captured. See the [Windows guide](docs/WINDOWS.MD) for capture and restore steps.

## Limits and data

- Linux and macOS runners are temporary. Save files before the workflow ends.
- Windows snapshots keep the guest disk, including files and saved logins. Store them only in a private repository.
- Linux RDP is blocked outside Tailscale. Its container shares host networking and is not a network-isolation boundary.
- Follow GitHub's Actions rules. Misuse can lead to account suspension.

## Documentation

- [Documentation index](docs/README.md)
- [Secrets Setup](docs/SECRETS.md)
- [Windows guide](docs/WINDOWS.MD)
- [Linux XFCE guide](docs/LINUX.md)
- [macOS guide](docs/MACOS.md)
- [Architecture diagrams](docs/ARCHITECTURE.md)

## Main workflows

- `.github/workflows/kaito-windows.yml` - Windows
- `.github/workflows/kaito-linux.yml` - Linux XFCE
- `.github/workflows/kaito-macos.yml` - macOS

<div align="center">
<img width="100%" alt="Kaito-Machine" src="https://capsule-render.vercel.app/api?type=waving&color=gradient&customColorList=12,20,35&height=140&section=footer&text=Kaito-Machine&fontSize=42&fontColor=ffffff&animation=twinkling&fontAlignY=60"/>
</div>
