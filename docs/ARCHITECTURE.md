# Kaito-Machine Architecture

## Windows 11 (Dockur on Linux runner)

```mermaid
flowchart TD
    A["workflow_dispatch (kaito-windows.yml)"] --> B["preflight-check.sh<br/>Validate secrets & /dev/kvm"]
    B --> C{"Snapshot available?"}
    C -- Yes --> D["restore-snapshot.sh<br/>Download & decrypt AES-256 parts"]
    C -- No --> E["Fresh Windows install<br/>+ oem/ (wallpaper, dev tools)"]
    D --> F["setup-win11-dockur.sh<br/>Start dockurr/windows, wait for RDP"]
    E --> F
    F --> G["setup-access.sh<br/>Tailscale / Bore / Ngrok"]
    G --> H["publish-status.sh<br/>active: true"]
    H --> I["keepalive.sh<br/>Up to 360 min session"]
    I --> J["capture-snapshot.sh + prune-snapshots.sh<br/>Keep newest 3 releases"]
    J --> K["publish-status.sh (active: false)<br/>+ cleanup-actions.sh"]
```

## Linux XFCE distributions (GitHub Ubuntu runner)

```mermaid
flowchart TD
    A["workflow_dispatch (six distro choices + duration)"] --> B["preflight-linux-desktop.sh<br/>Validate choice, secrets, and 5-330 min duration"]
    B --> C["setup-linux-desktop.sh<br/>Add host RDP drop; pull selected distro image; install XFCE/xrdp"]
    C --> D["tailscale/github-action@v4<br/>Join private tailnet"]
    D --> E["start-linux-desktop.sh<br/>Allow loopback; retain non-Tailscale drop; start xrdp-sesman/xrdp"]
    E --> F["show-linux-connection.sh<br/>Print private RDP address"]
    F --> G["keepalive-linux.sh<br/>Check container and daemons; enforce 330 min max"]
    G --> H["cleanup-linux-desktop.sh<br/>Remove ephemeral container"]
```

The selected distro user space runs in a Docker container with host networking. This lets the host's `tailscale0` interface and IPv4/IPv6 INPUT rules govern TCP 3389, but it does not isolate the container's network from the runner.

## macOS (GitHub macOS runner)

```mermaid
flowchart TD
    A["workflow_dispatch (kaito-macos.yml)"] --> B["setup-access.sh<br/>User, SSH, Screen Sharing"]
    B --> C["install-packages.sh<br/>Optional Homebrew packages"]
    C --> D["tunnel-tailscale.sh<br/>Private Tailscale access"]
    D --> E["show-connection.sh + diagnose.sh"]
    E --> F["tune.sh & booster.sh<br/>Optional disk/perf tuning"]
    F --> G["keepalive.sh<br/>Idle & duration timers"]
    G --> H["cleanup.sh<br/>+ optional artifact upload"]
```
