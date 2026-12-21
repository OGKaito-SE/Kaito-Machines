# macOS Guide

Run a remote Mac by SSH and Screen Sharing (VNC) over Tailscale.
Two ways: a GitHub macOS runner (max 6 hours, wiped after), or a Mac you own.

License: MIT. See [LICENSE](../LICENSE).

## GitHub Actions way

1. Add the required repository secrets: `MAC_PASSWORD` (at least 8 characters) and `TAILSCALE_AUTH_KEY`.
   `AUTHORIZED_KEYS` is optional; if set, use one or more SSH public-key lines, never a private key.
   See [Repository Secrets Setup](SECRETS.md) for instructions and details about all workflows' secrets.
2. Run **Kaito - macOS** from the Actions tab.
3. Connect with SSH (always works) or Screen Sharing (experimental).

## Own Mac way

```bash
sudo bash scripts/macos/install-macos.sh --help
```

The help text shows all options. The password is asked on the Mac,
never put it in the command line.

## Options

| Input | Default | Meaning |
|---|---|---|
| `macos` | `macos-latest` | Runner: `macos-latest`, `macos-26`, `macos-15`, `macos-26-intel` |
| `boost` | `max` | Storage Booster: `off`, `safe`, `deep`, `max` |
| `boost_max_minutes` | `20` | Booster time limit. `0` means no limit |
| `keep` | `chrome,xcode` | Apps the Booster must keep in `max` mode |
| `tune` | `off` | Performance tuning: `off`, `light`, `max` |
| `desktop` | `true` | Turn on Screen Sharing (VNC) |
| `vnc_legacy` | `false` | Set a short VNC password for other VNC apps |
| `duration` | `330` | Session length in minutes (5–345) |
| `idle_timeout` | `30` | Stop after this many idle minutes. `0` means never |
| `username` | `runner` | Login user. Other names are created |
| `tailscale_hostname` | empty | Tailnet name. Empty means `kaito-mac-<run id>` |
| `packages` | empty | Extra Homebrew packages, comma separated |
| `save_files` | `false` | Upload Desktop and Documents at session end |
| `language` | `en` | Log language: `en` or `id` |

## Limits

- A GitHub run lasts at most 6 hours. All data is wiped after.
- SSH is reliable. Screen Sharing can show a black screen on some setups.
- Screen Sharing is opened only for the session user, and the macOS
  firewall is left as-is. Reserved/system user names are refused, and
  existing accounts below uid 500 are never password-reset.
- Account creation can briefly show the password in the runner's process
  list. Some macOS tools only accept it as an argument.
- GitHub's rules are for building software. Remote use can get an account
  suspended. Use a private repo you can afford to lose, or install on
  a Mac you own.
- This is not a VPS and macOS cannot run in Docker on a normal server.

## Files

- `.github/workflows/kaito-macos.yml` — the macOS run workflow
- `.github/workflows/kaito-macos-ci.yml` — script checks (ShellCheck, bash 3.2)
- `scripts/macos/setup-access.sh` — user, SSH, Screen Sharing
- `scripts/macos/tunnel-tailscale.sh` — private Tailscale access
- `scripts/macos/booster.sh` — frees disk space
- `scripts/macos/tune.sh` — performance settings
- `scripts/macos/keepalive.sh` — keeps the session open
- `scripts/macos/diagnose.sh`, `show-connection.sh`, `cleanup.sh` — checks and finish
- `scripts/macos/install-macos.sh` — install on a Mac you own
- `scripts/macos/install-packages.sh` — extra Homebrew packages
