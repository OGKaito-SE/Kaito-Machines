# Repository Secrets Setup

This guide lists the credentials used by the Windows, Linux, and macOS workflows and explains where to add them. Add secrets to the selected repository unless you intentionally manage access through an organization or GitHub environment.

## Add a repository secret

1. Open the repository on GitHub and go to **Settings -> Secrets and variables -> Actions**.
2. Under **Repository secrets**, select **New repository secret**.
3. Enter the exact secret name from the table below, paste its value, and select **Add secret**.
4. Repeat for the secrets required by the workflow and access mode you plan to run.

The workflows use repository-level secrets and do not select a GitHub Environment. Do not commit secret values, put passwords or access tokens in ordinary repository variables, or paste them into workflow files. GitHub masks configured secrets in logs, but avoid printing credentials or sharing run logs containing sensitive data.

## Secrets used by the workflows

| Name | Used by | When to add it and value requirements |
|---|---|---|
| `LINUX_PASSWORD` | Linux XFCE | Required for every Linux desktop run. Use at least 12 characters; do not include a colon or newline. This is the RDP password for user `runner`. |
| `RDP_PASSWORD` | Windows | Required for every Windows run, regardless of access mode. Use at least 8 characters. This is the guest RDP password. |
| `MAC_PASSWORD` | macOS | Required for every macOS run. Use at least 8 characters; it sets the password for the selected macOS user. |
| `TAILSCALE_AUTH_KEY` | Linux, macOS, Windows | Required for Linux and macOS. Required for Windows when `access=tailscale`; not required for `access=bore` or `access=ngrok`. Use a reusable, ephemeral key with a tag identity. |
| `NGROK_AUTH_TOKEN` | Windows | Required only when the Windows workflow uses `access=ngrok`. The Ngrok address is public to anyone who obtains it. |
| `SNAPSHOT_KEY` | Windows snapshots | Optional. Use a stable value of at least 8 characters to encrypt captured snapshots independently of the RDP password. If omitted, snapshot encryption falls back to the `RDP_PASSWORD` used when the snapshot is captured. Keep the key unchanged while you need to restore snapshots encrypted with it. |
| `WINDOWS_PRODUCT_KEY` | Windows | Optional. Add only a Windows product key you own when you want to provide an activation key to the Windows setup. |
| `AUTHORIZED_KEYS` | macOS | Optional. Paste one or more SSH **public** key lines (for example, lines beginning with `ssh-ed25519` or `ssh-rsa`). Never paste a private key. The workflow installs these keys for the selected macOS user. |

## What each workflow needs

- **Linux XFCE:** `LINUX_PASSWORD` and `TAILSCALE_AUTH_KEY`.
- **Windows:** `RDP_PASSWORD`, plus `TAILSCALE_AUTH_KEY` for Tailscale access or `NGROK_AUTH_TOKEN` for Ngrok access. Bore access needs no access-provider token. `SNAPSHOT_KEY` and `WINDOWS_PRODUCT_KEY` are optional.
- **macOS:** `MAC_PASSWORD` and `TAILSCALE_AUTH_KEY`. `AUTHORIZED_KEYS` is optional; password login remains configured even if SSH public keys are added.

For Windows snapshots, use `SNAPSHOT_KEY` if you want encryption to remain independent of the RDP login password. If the key is missing, an old snapshot may still require the original `RDP_PASSWORD` from the capture run.

## Create a Tailscale auth key

1. Open [Tailscale Keys](https://login.tailscale.com/admin/settings/keys) in the Tailscale admin console.
2. Create a reusable, ephemeral auth key and assign the tag identity used by your tailnet policy.
3. Add the key value to the repository as `TAILSCALE_AUTH_KEY`.
4. If device approval is enabled, approve the tag's devices. Ensure your ACL/grants permit the desired device to reach the workflow's service ports: RDP TCP 3389 for Linux/Windows, and SSH TCP 22 for macOS (plus Screen Sharing TCP 5900 if you enable it).

Do not put a Tailscale auth key in a public workflow input or commit it to the repository.

## GitHub's automatic token

`GITHUB_TOKEN` is created by GitHub for each Actions run. **Do not add it as a repository secret and do not create a personal access token for this purpose.** The Windows workflow declares the permissions it needs for releases, status updates, and workflow-run cleanup. The scheduled upstream-drift check separately requests `contents: read` and `issues: write` so it can inspect pins and open an issue. GitHub controls each token's lifetime and scopes through that workflow's permissions.

## macOS variable fallback

The macOS workflow has a compatibility fallback that can read `MAC_PASSWORD` or `TAILSCALE_AUTH_KEY` from repository variables if the corresponding secret is absent. It emits a warning when it does so. Variables are not encrypted like Actions secrets; move credentials to **Repository secrets** instead. `AUTHORIZED_KEYS` is read from a secret.
