# Ubuntu Desktop Guide

Run an ephemeral Ubuntu 24.04 desktop with XFCE on a GitHub-hosted runner. Connect over RDP through Tailscale; no public RDP tunnel is opened.

## Setup

1. In the repository, open **Settings -> Secrets and variables -> Actions** and add:
   - `LINUX_PASSWORD` — a strong password of at least 12 characters. It must not contain a colon or a newline.
   - `TAILSCALE_AUTH_KEY` — a reusable, ephemeral Tailscale auth key with a tag identity. An existing key can be reused only if it meets these requirements.
2. If device approval is enabled, pre-approve the key's tag. Ensure the tag's access policy permits your devices to connect to TCP port 3389 on the runner.
3. In **Actions**, choose **Kaito - Linux (Ubuntu)** -> **Run workflow**. Select a session length from 5 to 330 minutes.
4. Once setup completes, copy the RDP address from the job log or summary. Connect from a device on the same tailnet.

Use username `runner` and the password stored in `LINUX_PASSWORD`. The workflow does not print the password. The runner firewall blocks TCP 3389 on non-Tailscale interfaces.

## Limits and data

- The session runs on a GitHub-hosted `ubuntu-24.04` runner, with a six-hour job limit. The requested duration is counted from job start, including setup.
- This is an ephemeral desktop, not a VPS. The runner is destroyed when the job ends, and files on it are not retained. Copy needed files off the runner before the session ends; never store sensitive data on a runner you do not control.
- GitHub Actions runners are intended for CI. Follow GitHub's terms and use a repository/account you can afford to lose.

## Files

- `.github/workflows/kaito-linux.yml` — the manual Ubuntu desktop workflow
- `scripts/linux/setup-ubuntu-desktop.sh` — installs XFCE/xrdp and configures the login
- `scripts/linux/start-ubuntu-desktop.sh` — restricts RDP to Tailscale and checks readiness
- `scripts/linux/keepalive-ubuntu.sh` — holds the session open for the chosen duration
- `scripts/linux/cleanup-ubuntu-desktop.sh` — stops xrdp and locks the temporary password login
