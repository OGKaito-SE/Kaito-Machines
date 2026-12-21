# Linux XFCE guide

Run an XFCE desktop in a temporary container on a GitHub-hosted Ubuntu 24.04 runner. Connect over RDP through Tailscale. No public RDP tunnel is opened.

## Start a Linux session

1. Add `LINUX_PASSWORD` and `TAILSCALE_AUTH_KEY` in **Settings -> Secrets and variables -> Actions**. See [Secrets Setup](SECRETS.md).
2. Use a password with at least 12 characters. Do not use a colon or newline.
3. Use a reusable, ephemeral Tailscale key with a tag. Approve the tag if your tailnet requires device approval. Allow your devices to reach TCP 3389.
4. Open **Actions -> Kaito - Linux -> Run workflow**. Choose a distribution and session length from 5 to 330 minutes.
5. Connect to the RDP address in the job summary from a device on the same tailnet. Use user `runner` and your `LINUX_PASSWORD`.

The workflow does not print the password. The host firewall blocks TCP 3389 on non-Tailscale interfaces.

## Supported distributions

| Workflow choice | Container image |
|---|---|
| Ubuntu 22.04 XFCE | `ubuntu:22.04` |
| Ubuntu 24.04 XFCE | `ubuntu:24.04` |
| Ubuntu 26.04 XFCE | `ubuntu:26.04` |
| Debian 13 XFCE | `debian:13` |
| Kali Linux XFCE | `kalilinux/kali-rolling:latest` |
| Fedora XFCE | `fedora:45` |

Kali's rolling image changes as Kali publishes updates. The selected image provides the distro user space. The runner and kernel remain Ubuntu.

## Network and session limits

The container uses host networking so RDP can use the runner's Tailscale interface. The container is not isolated from the runner's network.

The session limit is 330 minutes from job start, including setup. The GitHub job limit is six hours. The runner and container are removed when the workflow ends. Copy your files off the runner before then.

GitHub Actions runners are intended for CI. Follow GitHub's rules and use an account you can afford to lose.

## Source files

- `.github/workflows/kaito-linux.yml` - distro selector and session workflow
- `scripts/linux/linux-distro-map.sh` - distro names and images
- `scripts/linux/preflight-linux-desktop.sh` - input and secret checks
- `scripts/linux/setup-linux-desktop.sh` - container and firewall setup
- `scripts/linux/start-linux-desktop.sh` - Tailscale rules and RDP startup
- `scripts/linux/show-linux-connection.sh` - connection details
- `scripts/linux/keepalive-linux.sh` - session and health checks
- `scripts/linux/cleanup-linux-desktop.sh` - container cleanup
