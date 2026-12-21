# Windows guide

Windows runs in Docker on a GitHub Ubuntu runner using [`dockurr/windows`](https://github.com/dockur/windows). RDP uses port 3389. The web viewer uses port 8006. Guest files are stored in `win11-storage/` while the session runs.

## Start a session

1. Add `RDP_PASSWORD` and the access secret for your chosen mode. See [Secrets Setup](SECRETS.md).
2. Open **Actions -> Kaito - Windows -> Run workflow**. Choose a Windows edition and the settings you need.
3. Connect to the RDP address from the job output. The default user is `kaito`; the password is `RDP_PASSWORD`.

The password is written to a temporary file that is deleted after setup. It is not printed in the workflow logs. First boot usually takes 30-90 minutes.

## Choose an access mode

| Mode | Secret | Access |
|---|---|---|
| `tailscale` | `TAILSCALE_AUTH_KEY` | Private, tailnet devices only |
| `bore` | None | Public address |
| `ngrok` | `NGROK_AUTH_TOKEN` | Public address |

Bore and Ngrok are public. Use a strong RDP password. Allow TCP 3389 in your Tailscale policy when using Tailscale.

## Workflow inputs

| Input | Default | Meaning |
|---|---|---|
| `duration_minutes` | `350` | Session time after setup |
| `hostname` | `kaitodockur` | Tailnet host name |
| `rdp_user` | `kaito` | Windows user name |
| `access` | `tailscale` | `tailscale`, `bore`, or `ngrok` |
| `win11_version` | Windows 11 Pro | Windows 11 Pro, LTSC, Enterprise; Windows 10 Pro, LTSC, Enterprise; Windows Server 2022 or 2025 |
| `dockur_ram` | `8G` | RAM |
| `dockur_cores` | `4` | CPU cores |
| `dockur_disk` | `64G` | Disk size |
| `custom_wallpaper` | `yes` | Use `oem/wallpaper.*` on a fresh install |
| `dev_tools` | `none` | `basic` installs Git, Python, Node.js LTS, and VS Code |
| `public_port` | empty | Bore port. Empty chooses a random port |
| `dockur_snapshot` | `auto` | `auto`, `release:<tag>`, a file URL, or empty for a fresh install |
| `dockur_snapshot_tag` | `win11-snapshot-v1` | Snapshot release name prefix |
| `dockur_capture_snapshot` | `yes` | Save a snapshot when the session ends |
| `auto_extend` | `no` | Start another session when this one ends |

Windows edition labels map to Dockur's `VERSION` values.

## Save and restore snapshots

Snapshots save the full Windows disk. Use a private repository and treat snapshot files like passwords.

### Capture

1. Start a run with `dockur_capture_snapshot=yes` and a shorter session, such as `duration_minutes=120`.
2. When the session ends, the disk is encrypted with AES-256, split into files under 2 GB, and uploaded to a release.
3. The release uses `<tag>-YYYYMMDDHHMMSS` as its name. The three newest snapshots are kept.

### Restore

- `dockur_snapshot=auto` restores the newest snapshot. If none exists, Windows installs fresh.
- `dockur_snapshot=release:<tag>` restores that release.
- A direct `https://` link to a snapshot file also works.
- Old unencrypted snapshots can still be restored.
- `auto_extend=yes` starts the next session from the snapshot just captured.

The Windows user and password remain as they were at capture time. Changing repository secrets does not change a saved guest. If `SNAPSHOT_KEY` is not set, encryption uses the `RDP_PASSWORD` from the capture run.

## Setup notes and limits

- **First boot:** Downloads the Windows ISO. Windows 11 Pro is about 7.9 GB. Setup can take 30-90 minutes. The setup step is limited to 240 minutes and the full job to 360 minutes.
- **Wallpaper:** Fresh installs copy `oem/` into Windows. Replace `oem/wallpaper.jpg` with your own JPG, PNG, or BMP. Set `custom_wallpaper=no` to disable it.
- **Development tools:** `dev_tools=basic` installs Git, Python, Node.js, and VS Code on a fresh install. Use this option when capturing a snapshot to keep the tools.
- **Activation:** Windows 10 Pro and Windows 11 Pro may need a product key you own. LTSC, Enterprise, and Server editions listed above do not need one. Windows 11 Enterprise stops working 90 days after first activation, including in snapshots.
- **Session:** The workflow restarts Windows if it exits. Status is written to the `status` branch and marked inactive when the session ends. Old workflow runs are cleaned up.
- **Downloads:** Bore, Ngrok, and Tailscale files are pinned and checked with SHA-256.
- **Virtualization:** The runner must have `/dev/kvm`. Setup stops if KVM is missing.

## Source files

- `scripts/linux/preflight-check.sh` - checks secret and access settings
- `scripts/linux/setup-win11-dockur.sh` - starts Windows and waits for RDP
- `scripts/linux/setup-access.sh` - configures Tailscale, Bore, or Ngrok
- `scripts/linux/keepalive.sh` - keeps the session open
- `scripts/linux/restore-snapshot.sh` - downloads and restores a snapshot
- `scripts/linux/capture-snapshot.sh` - saves a snapshot
- `scripts/linux/prune-snapshots.sh` - removes older snapshots
- `scripts/linux/publish-status.sh` - writes session status
- `scripts/linux/cleanup-actions.sh` - removes old workflow runs
- `scripts/linux/check-upstream-pins.sh` - checks pinned downloads
- `oem/` - wallpaper and setup files
- `tools/check-tunnel.py` - checks public tunnel addresses
