# Creating or updating a Kaito-Machine repository

Credit: KallAncrit. Follow the [active README](README.md). This template is
**Windows 11 Dockur only** (`.github/workflows/kaito-dockur.yml`, schema 10) — there
is no native Windows runner path anymore.

1. Fork this repository (or use it as a template) with a name of your choice. Upstream origin: the `xykal/Zankyo-VM` template.
2. Enable Actions, then fill `RDP_PASSWORD` in Actions secrets (plus `TAILSCALE_AUTH_KEY` for the default private access, or `NGROK_AUTH_TOKEN` if you pick `access=ngrok`; optionally `SNAPSHOT_KEY` to encrypt snapshots independently of `RDP_PASSWORD`). A preflight step fails fast if a required secret is missing.
3. Default access is Tailscale: log the phone/PC into the same tailnet and allow TCP 3389 in the tailnet ACL. `bore`/`ngrok` modes are public — anyone who learns the address can reach the RDP login screen.
4. Pick settings (`duration_minutes`, `access`, Dockur sizing, optional snapshot) and start the session. Do not print or save the password as a public artifact.
5. First boot installs Windows 11 from scratch (30–90 minutes). To avoid reinstalling every run, do one capture run with `dockur_capture_snapshot=yes` (each capture publishes a new timestamped release under the `win11-snapshot-v1` prefix; older snapshots are kept), then later runs boot the newest one via the default `dockur_snapshot=auto` (or pin a full tag with `release:<tag>`). Capture only into a **private** repository — a snapshot is a full disk image.

Old repositories need to sync workflow schema 10 and `scripts/linux/`
together and delete the old Windows-only files (`scripts/*.ps1`, `native/`,
`assets/`, the Windows validation/QA workflows). Do not let untrusted
workflows/PRs use a self-hosted runner.

GitHub login identity and GitHub App authorization (used by the external
dashboard) are two separate processes. App approval/install is only for
repositories you pick. There is no anti-suspend guarantee.
