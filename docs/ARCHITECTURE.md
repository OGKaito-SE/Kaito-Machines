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

## Ubuntu 24.04 XFCE (GitHub Ubuntu runner)

```mermaid
flowchart TD
    A["workflow_dispatch (kaito-linux.yml)"] --> B["setup-ubuntu-desktop.sh<br/>Install XFCE/xrdp, set temporary password"]
    B --> C["tailscale/github-action@v4<br/>Join private tailnet"]
    C --> D["start-ubuntu-desktop.sh<br/>Filter RDP to tailscale0, start xrdp"]
    D --> E["show-ubuntu-connection.sh<br/>Print private RDP address"]
    E --> F["keepalive-ubuntu.sh<br/>Up to 330 min from job start"]
    F --> G["cleanup-ubuntu-desktop.sh<br/>Stop xrdp, lock login"]
```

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
