# Kaito-Machine Changelog

## 2026-12-19 — Kaito rebrand
- **Renamed branding from Zankyo-VM to Kaito-Machine:** README/docs titles, workflow name (**Kaito - Dockur**) and file (`.github/workflows/kaito-windows.yml`), default guest username (`kaito`), default hostname (`kaitodockur`), Docker container (`kaito-win11`), script/OEM headers, guest wallpaper folder (`C:\Windows\Web\Wallpaper\Kaito-Machine`) and Default-profile registry hive (`KaitoMachineDefault`), and the tunnel-check User-Agent. The historical entries below are kept as-is (`FORK-GUIDE.md` removed; `LICENSE` now carries the Kaito branding); the functional `rdpfree-workflow-schema` marker is also kept for client compatibility.

## 2026-12-17 — Preflight, pinning, snapshot key/versioning, dev tools, VS Code latest
- **Fail-fast preflight** (`scripts/linux/preflight-check.sh`): verifies `RDP_PASSWORD` and the chosen access mode's secret before snapshot restore/install, instead of failing after a 30–90 minute Windows install. Also validates boolean-ish inputs consistently (`auto_extend` empty no longer auto-renews; capture empty matches the documented default `yes`).
- **Inactive status at session end:** the workflow republishes `rdp-status.json` with `active: false` (`STATUS_ACTIVE=false` in `publish-status.sh`) so dashboards stop showing dead sessions as live.
- **Supply-chain pinning:** `dockurr/windows` pinned by digest; bore v0.6.0 and ngrok downloads SHA256-verified (ngrok's old channel URL had started returning 404 — moved to the current official channel, mismatch fails closed); Tailscale installed from a pinned, SHA256-verified static tarball in userspace mode instead of `curl | sh`.
- **`SNAPSHOT_KEY` secret:** new snapshots encrypt with it (legacy `RDP_PASSWORD` fallback on capture with a warning; restore tries the new key, then legacy), so rotating the RDP password no longer breaks snapshots.
- **Versioned snapshots:** each capture publishes a **new timestamped release** (`<tag-prefix>-YYYYMMDDHHMMSS`) and never overwrites the previous one; `prune-snapshots.sh` keeps the newest 3 after a successful capture. The auto-renew relay boots the exact captured tag via the marker file.
- **`dev_tools=basic`:** fresh installs optionally auto-install pinned Git/Python/Node.js (SHA256-verified) plus **VS Code at the exact latest stable** (resolved via Microsoft's update service at install time — never pinned — hash taken from the response header and verified), via the OEM sentinel mechanism; bake into a snapshot capture to keep them.
- **Bore resilience:** 5 attempts with DNS/TCP probe logging for `bore.pub:7835`, success-detection race fixed, and chained fallback bore -> Tailscale -> Ngrok (primary `access=tailscale` still fails closed).
- **`11e` evaluation option:** `win11_version=11e` installs Windows 11 Enterprise Evaluation (90 days, no key — no more `0xC004F213`); evaluation editions skip product-key application and are reported correctly in the step summary.
- **Weekly upstream drift check** (`upstream-drift-check.yml` + `check-upstream-pins.sh`): compares all pins against upstream and opens one `[upstream-drift]` issue when they drift.
- **Removed:** the built-in "Zankyo Store" app (added, redesigned Store-style, then removed — the guest already has Microsoft Store) and the RdpFree/dashboard header branding in README/FORK-GUIDE (functional `rdpfree-workflow-schema` marker kept for client compatibility).
- **Fixed latent bug:** `${#VAR:-}` bad-substitution in capture/restore length checks.
- **Added:** MIT `LICENSE`.

## 2026-11-13 (update #4) — Clean leftover games suite + remove `web-next/`
- **`web-next/` deleted** from the repository. The Next.js/OpenNext/Cloudflare dashboard is not part of the active workflow. The `deploy/` folder remains as an old Vercel archive.
- **Game inputs removed from `rdp-6h.yml`** (schema bumped to 6): `samp`, `samp_antiban`, `mumu`, `roblox`, `minecraft_java`, `minecraft_bedrock`. Old clients that still send those inputs will be rejected by GitHub (`Unexpected inputs`) until updated.
- **Leftover games code cleaned**: persist/restore for Minecraft/TLauncher/PrismLauncher/Roblox/SAMP, `Disable-DefenderForGames`, `samp`/`samp_extra` config, QA E2E for SA-MP/GTA/ETS2/Roblox/Minecraft, `C:\Games` auto-create, Wine and OpenJDK conditionals on Linux, games process priority in FPS boost, and SAMP documentation.
- **Still present:** Blender 3D + Roblox Studio (`studio_tools`), Mesa3D OpenGL 4.6 graphics, DirectX June 2010, Tailscale, XyDesk, keepalive/persist for browser & desktop.

## 2026-11-13 (update #3) — Native modules (C/C++/C#/Rust), XyMac OS Launcher, WinRAR, Studio 3D & founder SEO
- **Zankyo-VM Native modules (`native/`)**:
  - **Rust (`native/zankyo-vm-probe`)**: X.224 RDP handshake probe (`0xE0` -> `0xD0`) + Tailscale CGNAT validator (`100.64.0.0/10`) + JSON reporter.
  - **C11 (`native/zankyo-vm-booster`)**: 1ms multimedia timer locker (`NtSetTimerResolution` / `timeBeginPeriod`) for smooth DWM 60Hz frame pacing + background RAM working-set trimmer.
  - **C++17 (`native/zankyo-vm-grafis-check`)**: auditor for Direct3D 11/12, DirectX June 2010, Mesa3D OpenGL 4.6, and Studio apps.
  - **C# (`native/XyMacLauncher`)**: macOS-style desktop launcher (`XyMacLauncher.exe`) with **Frosted Pill Dock**, **Top Menu Bar** (`⌘ XyOS`, Finder, Launchpad, Downloads, Terminal, live Tailscale status, clock), **Launchpad overlay**, and a 1-click button back to the Windows Taskbar (`mac_launcher=yes` for auto-start at login).
- **WinRAR 7.23 x64** added to `scripts/setup-extras.ps1` (official SHA-256 verification + winget fallback + Desktop shortcut).
- **Studio 3D & utilities (`scripts/setup-studio-3d.ps1`, input `studio_tools=yes`)**: **Blender 3D 4.2 LTS** (with automatic Mesa3D OpenGL 4.6 `llvmpipe` injection) and **official Roblox Studio (`WindowsStudio64`)** (pure creator IDE, not Roblox Player) plus support utilities **WebView2 Runtime** and **FFmpeg CLI**.
- **Critical Auto-Renew fix (`rdp-6h.yml`)**: removed sending empty `""` strings on legacy ignored `choice` inputs so the 6-hour session relay is not rejected with HTTP 422 by the GitHub API, plus forwarding `devtools`, `studio_tools`, and `mac_launcher`.
- **Web & SEO (`web-next`)**: new **About & Native Architecture** section (**Founder: xykal / Haekal Saputra · Team XyVerse · Built in Indonesia**), Schema.org JSON-LD (`Person`, `Organization`, `WebApplication`), expanded SEO keywords, and a fully completed `en.json` language dictionary.

## 2026-11-13 (follow-up) — Developer toolchain + remove Discord
- **Developer Toolchain (new, opt-in `devtools=yes`)**: LLVM (C/C++), .NET SDK 8 (C#), Rust (rustup stable), VS Code. Not installed by default so runs stay fast. Script: `scripts/setup-devtools.ps1`.
- **Discord removed** from workflow & options (non-RDP feature, owner directive: remove anything unrelated to the RDP connection). The `discord` input is still accepted (ignored) for old APK compatibility.
- Step names cleaned up: "Application runtimes (VC++/DirectX/.NET)", "Publish ready-to-use status (after all setup is ready)".

## 2026-11-13 — Remove games suite, fast runtime, full 3D graphics (owner request)

- **Fully removed:** GTA/SA-MP (+ anti-ban), Games & Studio suite (Minecraft, Roblox, ETS 2, Blender, MEmu, FiveM), MuMu Player, XyDeskTools Gaming & Tools Hub, `/dashboard/games` page.
  Reason (owner report): frequent `unable to execute`, "sometimes won't open", and longer runtime.
- **Fast runtime (default `runtimes=fast`):** only VC++ 2015-2022 x64+x86 + **DirectX June 2010 (full 3D)**. `full` mode (manual) adds VC++ 2010-2013 + .NET 3.5 + VC++ 2005/2008 for legacy apps.
- **New `scripts/setup-directx.ps1`:** standalone idempotent DirectX June 2010 install (split from the deleted setup-samp.ps1).
- **Game workflow inputs (`samp`, `samp_antiban`, `mumu`, `roblox`, `minecraft_java`, `minecraft_bedrock`) still accepted** for old APK dispatch compatibility, but **ignored** (description tagged "(ignored)").
- Deleted workflow steps: setup-samp, setup-samp-antiban, setup-games, setup-mumu, setup-tools-hub. Graphics step (Mesa3D OpenGL 4.6/D3D12) remains = "Full 3D Graphics".
- `validate-dependencies.yml` adjusted (parse setup-directx/setup-runtimes/setup-rdp + DirectX idempotentcy test).
- Dashboard: "Games" link & route deleted; game input labels tagged "(feature removed)".

Follow-up plan in the XyDesk-Remote (APK) repo: remove the games toggle on the "Create RDP" screen,
the automatic "View RDP Status" button, anonymous online users without opt-in, and the phone↔PC file transfer feature.
