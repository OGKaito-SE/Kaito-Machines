# Windows Guide

How Kaito-Machine runs Windows 11:

- A GitHub `ubuntu-latest` runner starts Windows 11 in Docker
  ([`dockurr/windows`](https://github.com/dockur/windows)).
- Ports: `3389` for RDP, `8006` for the web viewer.
- Disk folder: `win11-storage/`.
- Workflow schema: 10. Native Windows runners are not used.

## Inputs

| Input | Default | Meaning |
|---|---|---|
| `duration_minutes` | `350` | Session length after setup |
| `hostname` | `kaitodockur` | Host name on your tailnet |
| `rdp_user` | `kaito` | Windows user name |
| `access` | `tailscale` | `tailscale`, `bore`, or `ngrok` |
| `win11_version` | Windows 11 Pro | Windows 11 Pro, Windows 11 LTSC, Windows 11 Enterprise, Windows 10 Pro, Windows 10 LTSC, Windows 10 Enterprise, Windows 2022, or Windows 2025 |
| `dockur_ram` | `8G` | RAM for Windows |
| `dockur_cores` | `4` | CPU cores for Windows |
| `dockur_disk` | `64G` | Disk size for Windows |
| `custom_wallpaper` | `yes` | Use `oem/wallpaper.*` on fresh installs |
| `dev_tools` | `none` | `basic` installs Git, Python, Node.js LTS, and VS Code |
| `public_port` | empty | Bore port. Empty means random |
| `dockur_snapshot` | `auto` | `auto`, `release:<tag>`, a file URL, or empty for fresh install |
| `dockur_snapshot_tag` | `win11-snapshot-v1` | Snapshot name start. A time stamp is added at capture |
| `dockur_capture_snapshot` | `yes` | Save a snapshot when the session ends |
| `auto_extend` | `no` | Start the next session automatically |

The user name comes from `rdp_user`. The password comes from the
`RDP_PASSWORD` secret. Both go to the container in a temp file that is
deleted right after start. The password is never printed.
The edition labels map to Dockur's documented `VERSION` identifiers internally.

## Secrets

See [Repository Secrets Setup](SECRETS.md) for GitHub setup steps and the complete cross-platform credential list. `RDP_PASSWORD` is required in every Windows access mode.

| Mode | Extra secret | Access |
|---|---|---|
| `tailscale` | `TAILSCALE_AUTH_KEY` | Private, tailnet only |
| `bore` | none | Public address |
| `ngrok` | `NGROK_AUTH_TOKEN` | Public address |

Optional in all modes:

- `SNAPSHOT_KEY` (8+ characters) — encrypts new snapshots. If it is not set,
  the `RDP_PASSWORD` from capture time is used instead.
- `WINDOWS_PRODUCT_KEY` — your own key. Needed to activate Windows 11 Pro.

If a needed secret is missing, the run stops early with a clear error.

## Snapshot mode

A fresh install downloads Windows and installs it on every run. A snapshot
skips that. It boots a disk saved from an earlier run.

### Capture (do this once)

1. Start a run with `dockur_capture_snapshot=yes` and a short session,
   for example `duration_minutes=120`.
2. At the end, the disk is packed, encrypted (AES-256), split into parts
   under 2 GB, and uploaded as a new release.
   The release name is `<tag>-YYYYMMDDHHMMSS`. Old releases are kept.
3. The three newest snapshots are kept. Older ones are deleted.

### Restore (later runs)

- `dockur_snapshot=auto` (default): use the newest snapshot, or install
  fresh if there is none.
- `dockur_snapshot=release:<tag>`: use that exact snapshot.
- A direct `https://` link to a snapshot file also works.
- Old unencrypted snapshots still restore.

### Snapshot notes

- User name and password are fixed at capture time. Changing the secret
  later does not change them in the snapshot.
- A snapshot holds the full disk: files, browser data, and saved logins.
  Capture only in a **private** repo and treat the files like a password.
- With `auto_extend=yes`, the next run boots the snapshot just captured.

## Setup notes

- **First boot:** downloads the Windows ISO (about 7.9 GB for Windows 11 Pro)
  and installs Windows. Expect 30–90 minutes. Setup waits for a real RDP
  reply before it shows the address. Max times: setup step 240 minutes,
  full job 360 minutes.
- **Wallpaper:** on fresh installs, `oem/` is copied into Windows and
  `oem/wallpaper.jpg` becomes the desktop and lock screen picture.
  Replace that file with your own `.jpg`, `.png`, or `.bmp` to change it.
  Turn it off with `custom_wallpaper=no`.
- **Dev tools:** with `dev_tools=basic` on a fresh install, Git, Python,
  Node.js, and the latest VS Code are installed in Windows. A failed tool
  does not stop Windows setup. Use it on the capture run to keep the tools.
- **Activation:** Windows 11 Pro and Windows 10 Pro may require your own
  `WINDOWS_PRODUCT_KEY`. Evaluation editions (Windows 11 LTSC, Windows 11
  Enterprise, Windows 10 LTSC, Windows 10 Enterprise, Windows 2022, and
  Windows 2025) do not need a key. Windows 11 Enterprise stops working 90 days
  after first activation, including in snapshots. Capture a new one or install fresh.
  Only use a key you own.
- **Session:** `keepalive.sh` keeps the session open and restarts Windows
  if it exits. Status is saved to the `status` branch in `out/rdp-status.json`
  and marked inactive when the session ends. Old runs are cleaned up.
- **Downloads:** Bore, Ngrok, and Tailscale files are pinned and hash-checked
  (SHA-256) before use.
- **Speed:** `/dev/kvm` is used if the runner has it. If not, setup stops
  with an error. It no longer falls back to privileged mode.

## Files

- `scripts/linux/preflight-check.sh` — checks secrets before setup starts
- `scripts/linux/setup-win11-dockur.sh` — starts Windows and waits for RDP
- `scripts/linux/setup-access.sh` — sets up Tailscale, Bore, or Ngrok
- `scripts/linux/keepalive.sh` — keeps the session open
- `scripts/linux/restore-snapshot.sh` — downloads and opens a snapshot
- `scripts/linux/capture-snapshot.sh` — saves the disk as a snapshot
- `scripts/linux/prune-snapshots.sh` — deletes old snapshots
- `scripts/linux/publish-status.sh` — saves session status to the `status` branch
- `scripts/linux/cleanup-actions.sh` — deletes old workflow runs
- `scripts/linux/check-upstream-pins.sh` — weekly check for changed downloads
- `oem/` — wallpaper and setup files used inside Windows
- `tools/check-tunnel.py` — checks if a public address answers

Check script syntax any time with the **Validate Dockur Linux scripts**
workflow (`validate-windows.yml`).
