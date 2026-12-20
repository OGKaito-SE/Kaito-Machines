# Kaito-Machine: install dev tools (Git, Python, Node.js LTS, VS Code) in the guest.
# Git/Python/Node are pinned below; VS Code is intentionally NOT pinned -
# it resolves to the exact latest stable build at install time (see below).
# Runs from C:\OEM\install.bat during Dockur's final Setup step, but only
# when the host staged-check sentinel dev-tools.enabled exists in C:\OEM
# (workflow input dev_tools=basic, fresh installs only).
# Best-effort: per-tool failures are logged and skipped; never fail the
# Windows installation. Versions+SHA256 are pinned - bump deliberately.
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }
$log = 'C:\OEM\install-dev-tools.log'

function Log([string]$Msg) {
  $line = "[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $Msg
  Write-Host $line
  try { Add-Content -Path $log -Value $line -Encoding utf8 } catch { }
}

function Refresh-Path {
  try {
    $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:PATH = "$machinePath;$userPath"
  } catch { }
}

try {
  $sentinel = Join-Path $PSScriptRoot 'dev-tools.enabled'
  if (-not (Test-Path $sentinel)) {
    Log 'dev-tools.enabled not present (dev_tools != basic); skipping dev tools install.'
    exit 0
  }
  Log 'dev-tools.enabled present; installing dev tools (Git, Python, Node.js, VS Code latest)...'

  $tools = @(
    @{
      Name = 'Git'; Kind = 'exe'
      File = 'Git-2.56.1.2-64-bit.exe'
      Url = 'https://github.com/git-for-windows/git/releases/download/v2.56.1.windows.2/Git-2.56.1.2-64-bit.exe'
      Sha256 = '4666c08263a3d9e2b2631cc27a4b4b4fac67ce9815470b8fe10219dc09bd8b1f'
      Args = @('/VERYSILENT', '/NORESTART', '/SP-', '/SUPPRESSMSGBOXES')
    },
    @{
      Name = 'Python'; Kind = 'exe'
      File = 'python-3.15.3-amd64.exe'
      Url = 'https://www.python.org/ftp/python/3.15.3/python-3.15.3-amd64.exe'
      Sha256 = 'fe13ff24929b14629d05df373260205465162c847e940ecd00afe7a30b182403'
      Args = @('/quiet', 'InstallAllUsers=1', 'PrependPath=1', 'Include_test=0')
    },
    @{
      Name = 'Node.js'; Kind = 'msi'
      File = 'node-v26.15.1-x64.msi'
      Url = 'https://nodejs.org/dist/v26.15.1/node-v26.15.1-x64.msi'
      Sha256 = '23756b66f3818ec4a8eeb205eb7088c9559b126444cb1f63351bbe9dce78ff82'
      Args = @()
    }
  )

  $downloadDir = Join-Path $PSScriptRoot 'downloads'
  New-Item -ItemType Directory -Path $downloadDir -Force | Out-Null

  foreach ($tool in $tools) {
    try {
      $dest = Join-Path $downloadDir $tool.File
      Log "Downloading $($tool.Name) from $($tool.Url)"
      Invoke-WebRequest -Uri $tool.Url -OutFile $dest -UseBasicParsing
      $hash = (Get-FileHash $dest -Algorithm SHA256).Hash.ToLowerInvariant()
      if ($hash -ne $tool.Sha256.ToLowerInvariant()) {
        Log "ERROR $($tool.Name): SHA256 mismatch (got $hash, expected $($tool.Sha256)); skipping this tool."
        Remove-Item $dest -Force -ErrorAction SilentlyContinue
        continue
      }
      Log "$($tool.Name) SHA256 OK; installing silently..."
      if ($tool.Kind -eq 'msi') {
        $proc = Start-Process -FilePath 'msiexec.exe' -ArgumentList @('/i', $dest, '/quiet', '/norestart') -Wait -PassThru
      } else {
        $proc = Start-Process -FilePath $dest -ArgumentList $tool.Args -Wait -PassThru
      }
      if ($proc.ExitCode -eq 0) {
        Log "$($tool.Name) installed OK."
      } else {
        Log "WARN $($tool.Name) installer exit code $($proc.ExitCode)."
      }
      Remove-Item $dest -Force -ErrorAction SilentlyContinue
    } catch {
      Log "WARN $($tool.Name) skipped: $($_.Exception.Message)"
    }
  }

  # VS Code: exact latest stable, resolved at install time (never pinned).
  # Microsoft's update service 302-redirects win32-x64-user/stable to the
  # versioned installer and sends its SHA256 in the X-SHA256 header; parse
  # both with curl.exe (built into Windows 11), then verify the download.
  try {
    $vsHeaders = & curl.exe -sI 'https://update.code.visualstudio.com/latest/win32-x64-user/stable' 2>$null
    $vsLocation = (($vsHeaders | Where-Object { $_ -match '^Location:\s*(.+)$' } | Select-Object -First 1) -replace '^Location:\s*', '').Trim()
    $vsSha = ((($vsHeaders | Where-Object { $_ -match '^X-SHA256:\s*(.+)$' } | Select-Object -First 1) -replace '^X-SHA256:\s*', '').Trim()).ToLowerInvariant()
    $vsVersion = 'unknown'
    if ($vsLocation -match 'VSCodeUserSetup-x64-([0-9.]+)\.exe') { $vsVersion = $Matches[1] }
    if (-not $vsLocation) {
      Log 'WARN VS Code skipped: latest-version lookup returned no download URL.'
    } else {
      $vsDest = Join-Path $downloadDir 'VSCodeUserSetup-x64.exe'
      Log "Downloading VS Code $vsVersion (latest stable) from $vsLocation"
      Invoke-WebRequest -Uri $vsLocation -OutFile $vsDest -UseBasicParsing
      $vsHashOk = $true
      if ($vsSha) {
        $vsHash = (Get-FileHash $vsDest -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($vsHash -ne $vsSha) {
          $vsHashOk = $false
          Log "ERROR VS Code: SHA256 mismatch (got $vsHash, expected $vsSha); skipping."
        } else {
          Log "VS Code $vsVersion SHA256 OK."
        }
      } else {
        Log 'WARN VS Code: no X-SHA256 header returned; proceeding with the official Microsoft download URL only.'
      }
      if ($vsHashOk) {
        $vsProc = Start-Process -FilePath $vsDest -ArgumentList @('/VERYSILENT', '/NORESTART') -Wait -PassThru
        if ($vsProc.ExitCode -eq 0) {
          Log "VS Code $vsVersion installed OK."
        } else {
          Log "WARN VS Code installer exit code $($vsProc.ExitCode)."
        }
      }
      Remove-Item $vsDest -Force -ErrorAction SilentlyContinue
    }
  } catch {
    Log "WARN VS Code skipped: $($_.Exception.Message)"
  }

  Refresh-Path
  foreach ($cmdName in @('git', 'python', 'node', 'code')) {
    try {
      $versionLine = & $cmdName --version 2>&1 | Select-Object -First 1
      Log "${cmdName}: $versionLine"
    } catch {
      Log "${cmdName}: version check failed ($($_.Exception.Message))"
    }
  }
  Log 'Dev tools install finished (best-effort).'
} catch {
  Log "install-dev-tools failed (ignored): $($_.Exception.Message)"
}
exit 0
