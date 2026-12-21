# Secrets Setup

In your GitHub repository, open **Settings -> Secrets and variables -> Actions -> Repository secrets -> New repository secret**. Use the exact names below. Add only what your workflow needs. Never commit secret values or store passwords and tokens as ordinary variables.

## Secrets

| Secret | Used for | Setup |
|---|---|---|
| `LINUX_PASSWORD` | Linux | Required. At least 12 characters; no colon or newline. |
| `RDP_PASSWORD` | Windows | Required for every access mode. At least 8 characters. |
| `MAC_PASSWORD` | macOS | Required. At least 8 characters. |
| `TAILSCALE_AUTH_KEY` | Linux, macOS, Windows | Required for Linux and macOS. Required for Windows when `access=tailscale`. Use a reusable, ephemeral key with a tag. |
| `NGROK_AUTH_TOKEN` | Windows | Required only when `access=ngrok`. Ngrok access is public. |
| `SNAPSHOT_KEY` | Windows snapshots | Optional. At least 8 characters. Keep it unchanged to restore snapshots encrypted with it. Without it, encryption uses the capture-time `RDP_PASSWORD`. |
| `WINDOWS_PRODUCT_KEY` | Windows | Optional. Use only a key you own. |
| `AUTHORIZED_KEYS` | macOS | Optional. Add SSH public keys, one per line. Never add a private key. |

## Tailscale key

Create a reusable, ephemeral key with a tag in [Tailscale Keys](https://login.tailscale.com/admin/settings/keys), then save it as `TAILSCALE_AUTH_KEY`. Approve the tag if device approval is enabled. Allow TCP 3389 for Linux and Windows, and TCP 22 for macOS. Screen Sharing also uses TCP 5900.

## GitHub token

GitHub creates `GITHUB_TOKEN` for each Actions run. Do not add it yourself. Windows uses it for releases and cleanup (`contents: write`, `actions: write`). The drift check reads files and opens issues (`contents: read`, `issues: write`).

## macOS variables

The macOS workflow can fall back to repository variables for `MAC_PASSWORD` and `TAILSCALE_AUTH_KEY`, but it warns when it does. Variables are not encrypted, so store credentials as secrets. `AUTHORIZED_KEYS` must be a secret.
