# macOS guide

Run a remote Mac on GitHub-hosted Apple hardware. Connect over Tailscale with SSH or Screen Sharing. GitHub runners are temporary and the session lasts at most six hours.

## Start a GitHub Actions session

1. Add `MAC_PASSWORD` and `TAILSCALE_AUTH_KEY` in **Settings -> Secrets and variables -> Actions**. See [Secrets Setup](SECRETS.md).
2. `MAC_PASSWORD` must have at least 8 characters. `AUTHORIZED_KEYS` is optional. Add SSH public keys only, never a private key.
3. Open **Actions -> Kaito - macOS -> Run workflow** and start the session.
4. Connect with SSH using the details in the job output. Screen Sharing is experimental.

## Install on your own Mac

Run the help command to see the options:

```bash
sudo bash scripts/macos/install-macos.sh --help
```

The installer asks for the password on the Mac. Do not put it in the command line.

## Workflow options

| Input | Default | Meaning |
|---|---|---|
| `macos` | `macos-latest` | Runner: `macos-latest`, `macos-26`, `macos-15`, or `macos-26-intel` |
| `boost` | `max` | Storage cleanup: `off`, `safe`, `deep`, or `max` |
| `boost_max_minutes` | `20` | Maximum booster runtime. `0` means unlimited |
| `keep` | `chrome,xcode` | Apps to keep in `max` mode |
| `tune` | `off` | Performance tuning: `off`, `light`, or `max` |
| `desktop` | `true` | Enable Screen Sharing (VNC) |
| `vnc_legacy` | `false` | Use the first 8 characters of `MAC_PASSWORD` as the legacy VNC password |
| `duration` | `330` | Session length in minutes, from 5 to 345 |
| `idle_timeout` | `30` | Stop after this many idle minutes. `0` means never |
| `username` | `runner` | Login user. Other valid names are created |
| `tailscale_hostname` | empty | Tailnet name. Empty uses `kaito-mac-<run id>` |
| `packages` | empty | Extra Homebrew packages, separated by commas |
| `save_files` | `false` | Upload Desktop and Documents when the session ends |
| `language` | `en` | Log language: `en` or `id` |

## Limits and security

- All runner data is removed after the job ends.
- SSH is reliable. Screen Sharing may show a black screen on some setups.
- Screen Sharing uses the session user. The macOS firewall is left unchanged.
- Reserved system names are refused. Accounts below UID 500 are not password-reset.
- Account creation can briefly show the password in the runner's process list.
- GitHub Actions is intended for software development. Remote use can lead to account suspension.
- This is not a VPS. macOS cannot run in Docker on a normal server.

## Source files

- `.github/workflows/kaito-macos.yml` - macOS session workflow
- `.github/workflows/kaito-macos-ci.yml` - ShellCheck and Bash checks
- `scripts/macos/setup-access.sh` - user, SSH, and Screen Sharing setup
- `scripts/macos/tunnel-tailscale.sh` - private Tailscale access
- `scripts/macos/booster.sh` - storage cleanup
- `scripts/macos/tune.sh` - performance settings
- `scripts/macos/keepalive.sh` - session timers
- `scripts/macos/diagnose.sh`, `show-connection.sh`, `cleanup.sh` - status and cleanup
- `scripts/macos/install-macos.sh` - setup on a Mac you own
- `scripts/macos/install-packages.sh` - Homebrew packages
