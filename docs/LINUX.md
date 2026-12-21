# Linux XFCE Desktop Guide

Run an ephemeral XFCE desktop in a distro-specific container on a GitHub-hosted `ubuntu-24.04` runner. Choose Ubuntu 22.04, Ubuntu 24.04, Ubuntu 26.04, Debian 13, Kali Linux rolling, or Fedora 45. Connect over RDP through Tailscale; no public RDP tunnel is opened.

## Setup

See [Repository Secrets Setup](SECRETS.md) for how to add these credentials and for the complete cross-platform secret list.

1. In the repository, open **Settings -> Secrets and variables -> Actions** and add:
   - `LINUX_PASSWORD` — a strong password of at least 12 characters. It must not contain a colon or newline.
   - `TAILSCALE_AUTH_KEY` — a reusable, ephemeral Tailscale auth key with a tag identity. An existing key can be reused only if it meets these requirements.
2. If device approval is enabled, pre-approve the key's tag. Ensure the tag's access policy permits your devices to connect to TCP port 3389 on the runner.
3. In **Actions**, choose **Kaito - Linux** -> **Run workflow**. Select a distribution and a session length from 5 to 330 minutes.
4. Once setup completes, copy the RDP address from the job log or summary. Connect from a device on the same tailnet.

Use username `runner` and the password stored in `LINUX_PASSWORD`. The workflow does not print the password. The runner's IPv4 and IPv6 firewall rules block TCP 3389 on non-Tailscale interfaces.

## Distribution images

| Workflow choice | Container image |
|---|---|
| Ubuntu 22.04 (XFCE) | `ubuntu:22.04` |
| Ubuntu 24.04 (XFCE) | `ubuntu:24.04` |
| Ubuntu 26.04 (XFCE) | `ubuntu:26.04` |
| Debian 13 (XFCE) | `debian:13` |
| Kali Linux (XFCE) | `kalilinux/kali-rolling:latest` |
| Fedora (XFCE) | `fedora:45` |

Kali's `latest` rolling image changes as Kali publishes updates. The selected container supplies the distro user space; the underlying GitHub runner and kernel remain Ubuntu. The desktop container uses host networking so RDP shares the runner's Tailscale interface and firewall. It is not a network-isolation boundary; do not treat this workflow as a persistent or hardened VPS.

## Limits and data

- The workflow runs on a GitHub-hosted `ubuntu-24.04` runner and has a six-hour job limit. The requested session duration is counted from job start, including package installation and setup.
- The desktop and runner are ephemeral. The container is removed when the workflow ends, and files are not retained. Copy needed files off the runner before the session ends; never store sensitive data on a runner you do not control.
- Kali and XFCE package sizes vary, so startup time and disk use depend on the selected distribution and upstream repositories.
- GitHub Actions runners are intended for CI. Follow GitHub's terms and use a repository/account you can afford to lose.

## Implementation files

- `.github/workflows/kaito-linux.yml` — manual distro selector and session workflow
- `scripts/linux/linux-distro-map.sh` — supported labels, image tags, and package families
- `scripts/linux/preflight-linux-desktop.sh` — distro, secret, user, and duration checks
- `scripts/linux/setup-linux-desktop.sh` — host firewall and selected distro container provisioning
- `scripts/linux/start-linux-desktop.sh` — Tailscale firewall rules, xrdp startup, and readiness check
- `scripts/linux/show-linux-connection.sh` — private RDP connection details
- `scripts/linux/keepalive-linux.sh` — duration limit and container health checks
- `scripts/linux/cleanup-linux-desktop.sh` — removal of the temporary container
