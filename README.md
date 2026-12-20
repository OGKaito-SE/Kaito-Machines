# Zankyo-VM

**Windows 11 Dockur only.** The workflow runs on an `ubuntu-latest` GitHub
runner and boots real Windows 11 Pro inside the
[`dockurr/windows`](https://github.com/dockur/windows) Docker container —
there are no native Windows (Server) runners left in this repo. Access is
over **private Tailscale by default**; public access is opt-in via
`access=bore` (bore.pub, no token) or `access=ngrok`
(needs the `NGROK_AUTH_TOKEN` secret). No Pinggy, Serveo, localhost.run,
Funnel, or other public relays. See [docs/WINDOWS11-DOCKUR.md](docs/WINDOWS11-DOCKUR.md)
for the full runbook.

## Getting started

1. Create a repository from this template (or fork it) with a name of your choice, and enable Actions.
2. Fill the `RDP_PASSWORD` secret (at least 8 characters). Add `TAILSCALE_AUTH_KEY` for the default private access, or `NGROK_AUTH_TOKEN` if you choose `access=ngrok`. Optionally set `SNAPSHOT_KEY` (at least 8 characters) to encrypt new snapshots independently of `RDP_PASSWORD` (legacy fallback when unset). For Tailscale mode, connect the phone/PC to the same tailnet and allow TCP 3389 in the tailnet ACL. Do not share the auth key or password. Bore/ngrok modes expose RDP on the public internet — anyone who learns the address can reach the login screen, so keep a strong `RDP_PASSWORD`.
3. Dispatch **Zankyo - Dockur** (`.github/workflows/zankyo-dockur.yml`, schema 10) with your inputs. The password is never printed, Base64-encoded, or turned into a workflow artifact.

`zankyo` is the default username. Username/password are passed to the
container through a temporary mode-600 env file that is deleted right after
start. Use a dedicated/disposable GitHub account and repository, **not a
primary work account**. Maximum job duration is 360 minutes including
setup; preparation time reduces remaining session time. A GitHub-hosted
session is not a PC gaming service and there is no suspend-free guarantee.

## Windows 11 Dockur

The `ubuntu-latest` runner boots Windows 11 Pro in Docker
(`scripts/linux/setup-win11-dockur.sh`): KVM acceleration when available,
host ports 3389 (RDP) and 8006 (web viewer), storage in `win11-storage/`.
Inputs: `win11_version` (default `11`), `dockur_ram` (`8G`),
`dockur_cores` (`4`), `dockur_disk` (`64G`), `dev_tools` (`none`; `basic` installs pinned Git/Python/Node.js plus VS Code at the exact latest stable in the guest); username/password come from
`rdp_user` / the `RDP_PASSWORD` secret. There is no `runner` input anymore —
Dockur is the only path; old clients that send `runner` or removed inputs
(`runtimes`, `fps_boost`, `xydesk`, `grafis`, `microphone`, `devtools`)
must be updated.

- First boot downloads the Windows ISO (~7.9 GB for `11`) and runs unattended Setup — expect roughly 30–90 minutes before RDP answers. The setup step then waits for a real RDP X.224 handshake before publishing the access address, so it never reports “ready” early. The job timeout is 360 minutes total, so install time reduces the usable session.
- **Custom wallpaper (pre-installed):** fresh installs mount the repo `oem/` folder into the guest; Dockur copies it to `C:\OEM` and runs `oem/install.bat` at the final Setup step, which applies `oem/wallpaper.jpg` (replace that file with your own `.jpg`/`.png`/`.bmp`) as desktop + lock-screen wallpaper for the user and the Default profile. Toggle with `custom_wallpaper=yes|no` (default `yes`). Snapshot boots keep whatever wallpaper was baked in at capture time.
- **Snapshot mode (skip the per-run install):** run once with `dockur_capture_snapshot=yes` (use a short `duration_minutes`, e.g. 120, so upload time fits the 360-min job) — at session end the disk is packed (zstd, ISO excluded), **AES-256 encrypted with the `SNAPSHOT_KEY` secret** (legacy fallback: `RDP_PASSWORD`), split into <2 GB parts, and uploaded as a new timestamped release under the `dockur_snapshot_tag` prefix (previous snapshots are kept, never overwritten). Later runs default to `dockur_snapshot=auto` — the latest snapshot release is used automatically, or a fresh install when none exists (`release:<tag>` pins one tag, a direct `https://...` archive URL also works) — and boot the restored disk directly (`scripts/linux/restore-snapshot.sh`). Guest credentials are the ones baked in at capture time. **A snapshot is a full disk image — capture only into a PRIVATE repository and never share the release assets.**
- Access (`scripts/linux/setup-access.sh`): `tailscale` (private, needs `TAILSCALE_AUTH_KEY`), `bore` (public `bore.pub:<random or public_port>`, no token), or `ngrok` (public TCP URL, needs `NGROK_AUTH_TOKEN`). `tailscale` stays the default (pinned static install, SHA256 verified). Bore mode retries 5 times (with a DNS/TCP probe of `bore.pub:7835` logged per attempt), then falls back chained: Tailscale first, and Ngrok if Tailscale fails and its token is set.
- Session state after ready: `scripts/linux/publish-status.sh` publishes `out/rdp-status.json` to the repo’s `status` branch, `scripts/linux/keepalive.sh` holds the session and restarts the container if it exits, and old runs are pruned by `scripts/linux/cleanup-actions.sh`.
- Auto-renew relay forwards the Dockur inputs (including `dockur_snapshot`, but never `dockur_capture_snapshot`), so chained sessions boot the snapshot instead of reinstalling. Validate script changes with the `Validate Dockur Linux scripts` workflow (`validate-dockur.yml`).

## Updating an old repository

The workflow is marked `# rdpfree-workflow-schema: 10`. Native Windows
runners and all PowerShell provisioning are gone. Sync
`.github/workflows/zankyo-dockur.yml`, `scripts/linux/`, `oem/`, and `docs/WINDOWS11-DOCKUR.md`
from this repository, and delete the old `scripts/*.ps1`, `native/`,
`assets/`, and Windows validation workflows from your fork. Updates are
done by the repository owner.

## Source and access

- `.github/workflows/zankyo-dockur.yml`: Dockur Windows 11 session (schema 10).
- `scripts/linux/`: preflight secret check, Dockur setup, access (Tailscale/Bore/Ngrok), keepalive, snapshot restore/capture/prune, status publishing, run cleanup.
- `docs/WINDOWS11-DOCKUR.md`: Dockur inputs, snapshot mode, and limits.
- `tools/check-tunnel.py`: from-the-internet TCP reachability check for a published tunnel endpoint.
- The archived Vercel dashboard (`deploy/vercel/`), `integrasi-xydesk/`, `qa-android-ui/`, and all native-Windows provisioning (`scripts/*.ps1`, `native/`, `assets/`) have been removed from this repository; the active dashboard lives outside this repo and drives this workflow by dispatch.
- A separate login does not prevent suspend. For a suspended tester account, review goes through GitHub Support only; the cause cannot be inferred from a 404 or login pattern alone.

## Validation

Shell scripts are checked with `bash -n` + ShellCheck by the
`Validate Dockur Linux scripts` workflow. That verifies syntax only — it
is not a Windows installation test. A weekly **Upstream pin drift check**
workflow compares the pinned Dockur/bore/ngrok/Tailscale/Git/Python/Node
versions and hashes against upstream and opens an issue on drift.
