# Windows 11 Dockur + public access

Schema 10 is Dockur-only: the workflow runs on an `ubuntu-latest` runner
and boots real Windows 11 in Docker (project:
https://github.com/dockur/windows). There is no native Windows runner path
left in this repository.

## Inputs

| Input | Default | Meaning |
|---|---|---|
| `duration_minutes` | `350` | Session length after setup |
| `hostname` | `zankyodockur` | VM/tailnet hostname prefix |
| `rdp_user` | `zankyo` | Guest username |
| `access` | `tailscale` | `tailscale` \| `bore` \| `ngrok` |
| `win11_version` | `11` | Dockur `VERSION`: `11` (Pro), `11e` (Win11 Enterprise Evaluation, 90 days, no key), `2022`, or `2025` (Server evaluations) |
| `dockur_ram` | `8G` | Dockur `RAM_SIZE` |
| `dockur_cores` | `4` | Dockur `CPU_CORES` (ubuntu-latest has 4 vCPU) |
| `dockur_disk` | `64G` | Dockur `DISK_SIZE` |
| `custom_wallpaper` | `yes` | Apply `oem/wallpaper.*` via `C:\OEM\install.bat` on fresh installs |
| `dev_tools` | `none` | `none`, or `basic` = pinned Git + Python + Node.js LTS plus VS Code at the exact latest stable (resolved at install time) in the guest at final Setup (fresh installs only; bake into a snapshot to keep them) |
| `public_port` | *(empty)* | Optional bore.pub remote port; empty = random |
| `dockur_snapshot` | `auto` | `auto` = latest snapshot release if any, else fresh install; `release:<tag>`; direct `https://` archive URL; empty = fresh install |
| `dockur_snapshot_tag` | `win11-snapshot-v1` | Snapshot release tag **prefix** — capture appends a UTC timestamp and never overwrites older snapshots; pin a full captured tag with `release:<tag>` |
| `dockur_capture_snapshot` | `yes` | `yes` = at session end, upload the installed disk as a snapshot release |
| `auto_extend` | `no` | Relay into the next session when this one ends |

Username is `rdp_user`, password is the `RDP_PASSWORD` secret — both are
passed to the container through a temporary mode-600 env file that is
deleted after `docker run`. Nothing is printed.

## Snapshot mode

Fresh installs re-download the ISO and re-run Windows Setup on every run.
Snapshot mode boots a pre-installed disk instead:

1. **Capture (once):** dispatch with `dockur_capture_snapshot=yes` and a
   short `duration_minutes` (e.g. `120`) so packing/upload fits inside the
   360-minute job. After keepalive ends, the container stops and
   `scripts/linux/capture-snapshot.sh` packs `win11-storage/` (zstd,
   sparse-aware, ISO excluded), **encrypts it with AES-256-CBC (PBKDF2,
   200k iterations, key from the `SNAPSHOT_KEY` secret — falling back to
   the legacy `RDP_PASSWORD` derivation when `SNAPSHOT_KEY` is unset)**,
   records a SHA-256 of the encrypted archive, splits it into 1900 MiB
   parts, and uploads them as a **new timestamped release**
   (`<dockur_snapshot_tag>-YYYYMMDDHHMMSS`) in **this** repository.
   Previous snapshot releases are kept, never overwritten.
2. **Restore (every later run):** the default `dockur_snapshot=auto` picks
   the latest release carrying snapshot assets, or falls back to a fresh
   install when none exists. `dockur_snapshot=release:<tag>` pins one
   full captured tag (e.g. `release:win11-snapshot-v1-20261217120000`).
   `scripts/linux/restore-snapshot.sh` downloads the parts, verifies the
   checksum, decrypts with `SNAPSHOT_KEY` (falling back to the legacy
   capture-time `RDP_PASSWORD` for older snapshots), extracts
   them into `win11-storage/`, and `setup-win11-dockur.sh` detects the
   existing disk and boots it directly. A direct `https://` archive URL
   (`.tar.zst`/`.tar.gz`/`.7z`/`.zip`, plus optional `.enc` suffix for the
   encrypted form) works too. Legacy **plaintext** snapshots captured
   before encryption existed (`win11-storage.tar.zst.part-*`) still restore.

Caveats:

- Guest username/password are frozen at capture time (`rdp_user` /
  `RDP_PASSWORD` of the capture run). Changing the secret later does not
  change the snapshot guest.
- The auto-renew relay forwards `dockur_snapshot` but deliberately does
  **not** forward `dockur_capture_snapshot`; relayed sessions therefore
  take the workflow default (`yes`) and re-capture at their end.
  Exception: when a capture succeeds in
  the current run, the relay automatically sets `dockur_snapshot` to
  `release:<tag>` for the next session (via a `.snapshot-captured` marker),
  so the capture → boot chain needs no manual input change.
- **Retention:** after a successful capture, `scripts/linux/prune-snapshots.sh`
  keeps the newest 3 releases under the tag prefix and deletes older ones
  (the just-captured release is never pruned). Adjust via the `SNAPSHOT_KEEP`
  environment variable in that script.
- **Security:** a snapshot contains the whole Windows disk — user files,
  browser state, credentials. New captures are AES-256 encrypted at rest
  (key = `SNAPSHOT_KEY` secret; legacy captures used the capture-time
  `RDP_PASSWORD`, and restore tries `SNAPSHOT_KEY` first, then that legacy
  fallback — so rotating `RDP_PASSWORD` no longer breaks snapshots once
  `SNAPSHOT_KEY` is set). Capture only into a **private** repository anyway, clean the
  guest first, and treat release assets like a password. Legacy plaintext
  snapshots (`win11-storage.tar.zst.part-*`, captured before encryption
  existed) still restore.
- Validate the shell scripts any time with the
  `Validate Dockur Linux scripts` workflow (`validate-dockur.yml`).

## Secrets by access mode

| Mode | Extra secret | Exposure |
|---|---|---|
| `tailscale` | `TAILSCALE_AUTH_KEY` | Private tailnet only (default) |
| `bore` | none | Public `bore.pub:<port>` — anyone can reach the RDP login; retries 5×, then chained fallback Tailscale → Ngrok (when their secrets are set) |
| `ngrok` | `NGROK_AUTH_TOKEN` | Public `tcp://*.ngrok-free.app:<port>` endpoint |

Optional in all modes: `SNAPSHOT_KEY` (≥8 chars) encrypts new snapshots
independently of `RDP_PASSWORD` (legacy fallback when unset), and
`WINDOWS_PRODUCT_KEY` (a real key you own) activates `11` Pro installs.
The workflow’s preflight step fails fast — before restore/install — when
`RDP_PASSWORD` or the chosen mode’s secret is missing.

## Behaviour and limits

- Custom wallpaper: on fresh installs the repo `oem/` folder is mounted at
  `/oem`; Dockur copies it to `C:\OEM` and executes `install.bat` during the
  final Setup step, which sets `wallpaper.jpg` (replace the file in `oem/`
  with your own `.jpg`/`.png`/`.bmp`) as desktop + lock-screen wallpaper for
  the current user and the Default profile. Toggle: `custom_wallpaper`.
  Snapshot boots skip this — their wallpaper is whatever was baked in.
- Dev tools (`dev_tools=basic`, fresh installs only): the host stages the
  OEM folder with a `dev-tools.enabled` sentinel; guest
  `C:\OEM\install-dev-tools.ps1` downloads the pinned Git/Python/Node.js
  installers and VS Code at the exact latest stable build (resolved via
  Microsoft's update service at install time — never pinned — with its
  SHA256 taken from the response header and verified), installs silently, and logs versions
  to `C:\OEM\install-dev-tools.log`. Best-effort — a failed tool never
  fails Windows Setup. Snapshot boots skip the install (tools are whatever
  was baked in at capture), so enable `dev_tools=basic` on the capture run
  to keep them for later boots.
- Activation: `11` (Pro) installs with Microsoft's generic setup key and is **not activated** (`0xC004F213`) unless the `WINDOWS_PRODUCT_KEY` secret holds a real key you own. The evaluation editions (`11e`, and the Server `2022`/`2025`) need no key and are activated for the evaluation period (90 days for `11e`). The evaluation clock is baked into the disk, so a snapshot captured from an eval install expires 90 days after it first activated — re-capture or do a fresh eval install after expiry. Permanent activation without a key you own is not possible (leaked KMS keys/activators are piracy and blocked).
- First boot downloads the Windows ISO (~7.9 GB for version `11`) and runs
  unattended Setup inside the container. Budget 30–90 minutes; the setup
  step then waits for a real RDP X.224 handshake (never a bare TCP connect)
  before the access step publishes any address. Step timeout is 240
  minutes; the job timeout stays 360 minutes.
- The Windows disk is in `win11-storage/` on the ephemeral runner unless a
  snapshot is captured/restored as above.
- `scripts/linux/keepalive.sh` holds the session for `duration_minutes`
  minutes and restarts the container if it exits.
- `scripts/linux/publish-status.sh` publishes `out/rdp-status.json` to the
  repo’s `status` branch after setup, and again at session end with
  `active: false` (`STATUS_ACTIVE=false`), so dashboards don’t keep showing
  a finished session as live; `scripts/linux/cleanup-actions.sh`
  prunes old completed runs at job start.
- Access installs are pinned and verified: bore/ngrok downloads by SHA256,
  and Tailscale from a pinned static tarball (SHA256 verified, daemon run
  in userspace-networking mode) — no `curl | sh` installer.
- The weekly **Upstream pin drift check** workflow
  (`scripts/linux/check-upstream-pins.sh`, Mondays 06:00 UTC) compares the
  Dockur digest, bore/ngrok/Tailscale hashes, and Git/Python/Node versions
  against upstream and opens one `[upstream-drift]` issue when they drift
  (bump pins deliberately and close the issue).
- The auto-renew relay forwards the Dockur/public inputs (including
  `dockur_snapshot`, never `dockur_capture_snapshot`); without a snapshot
  each relayed session reinstalls Windows from scratch.
- KVM: the script uses `/dev/kvm` when present and falls back to
  `--privileged` with a warning when it is not.

## Files

- `scripts/linux/preflight-check.sh` — fail-fast secret/access-mode check before restore/install
- `scripts/linux/setup-win11-dockur.sh` — pull (digest-pinned) + run `dockurr/windows`, wait for the RDP handshake
- `scripts/linux/setup-access.sh` — Tailscale (pinned)/Bore/Ngrok on Linux, writes `out/rdp-status.json`
- `scripts/linux/prune-snapshots.sh` — keep newest N timestamped snapshot releases after capture
- `scripts/linux/check-upstream-pins.sh` — weekly drift check for pinned Dockur/bore/ngrok/Tailscale/Git/Python/Node
- `scripts/linux/keepalive.sh` — session hold + container heal
- `scripts/linux/restore-snapshot.sh` — download/verify/extract a snapshot release or URL
- `scripts/linux/capture-snapshot.sh` — pack + split + upload the installed disk as release assets
- `scripts/linux/publish-status.sh` — publish `out/rdp-status.json` to the `status` branch
- `oem/install.bat` + `oem/apply-wallpaper.ps1` + `oem/install-dev-tools.ps1` + `oem/wallpaper.jpg` — guest-side custom wallpaper, applied by Dockur at the final Setup step
- `scripts/linux/cleanup-actions.sh` — prune old completed workflow runs
