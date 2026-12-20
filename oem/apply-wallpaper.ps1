# Kaito-Machine: apply the pre-installed custom wallpaper inside the guest.
# Runs from C:\OEM\install.bat during Dockur's final Setup step.
# Best-effort: never fail the Windows installation.
$ErrorActionPreference = 'Continue'
$log = 'C:\OEM\apply-wallpaper.log'

function Log([string]$Msg) {
  $line = "[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $Msg
  Write-Host $line
  try { Add-Content -Path $log -Value $line -Encoding utf8 } catch { }
}

try {
  # Host stages wallpaper.enabled only when custom_wallpaper != no.
  if (-not (Test-Path (Join-Path $PSScriptRoot 'wallpaper.enabled'))) {
    Log 'wallpaper.enabled not present (custom_wallpaper=no); skipping wallpaper.'
    exit 0
  }

  $src = Get-ChildItem -Path $PSScriptRoot -Filter 'wallpaper.*' -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Extension -in @('.jpg', '.jpeg', '.png', '.bmp') } |
    Sort-Object -Property Name |
    Select-Object -First 1
  if (-not $src) { Log 'No wallpaper.* found in OEM folder; skipping.'; exit 0 }

  $destDir = 'C:\Windows\Web\Wallpaper\Kaito-Machine'
  New-Item -ItemType Directory -Path $destDir -Force | Out-Null
  $dest = Join-Path $destDir $src.Name
  Copy-Item $src.FullName $dest -Force
  Log "Wallpaper copied to $dest"

  # Lock-screen background (jpg only, best-effort).
  if ($src.Extension -in @('.jpg', '.jpeg')) {
    try {
      $lockDir = 'C:\Windows\System32\oobe\info\backgrounds'
      New-Item -ItemType Directory -Path $lockDir -Force | Out-Null
      Copy-Item $src.FullName (Join-Path $lockDir 'backgroundDefault.jpg') -Force
      New-Item -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Authentication\LogonUI\Backgrounds' -Force | Out-Null
      Set-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Authentication\LogonUI\Backgrounds' -Name 'OEMBackground' -Value 1 -Type DWord
      Log 'Lock-screen background set.'
    } catch { Log "Lock-screen background skipped: $($_.Exception.Message)" }
  }

  function Set-WallpaperHive([string]$Hive) {
    $p = "$Hive\Control Panel\Desktop"
    New-Item -Path $p -Force | Out-Null
    Set-ItemProperty -Path $p -Name 'Wallpaper' -Value $dest -Type String
    Set-ItemProperty -Path $p -Name 'WallpaperStyle' -Value '10' -Type String
    Set-ItemProperty -Path $p -Name 'TileWallpaper' -Value '0' -Type String
  }

  # Current user (live-apply when an interactive session exists).
  try {
    Set-WallpaperHive 'HKCU:'
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class Wallpaper {
  [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Auto)]
  private static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
  public static void Set(string path) { SystemParametersInfo(20, 0, path, 3); }
}
"@
    [Wallpaper]::Set($dest)
    Log 'Current-user wallpaper applied.'
  } catch { Log "Current-user wallpaper skipped: $($_.Exception.Message)" }

  # Default profile hive, so future users inherit it.
  $loaded = $false
  try {
    if (-not (Test-Path 'HKU:\KaitoMachineDefault')) {
      reg.exe load 'HKU\KaitoMachineDefault' 'C:\Users\Default\NTUSER.DAT' | Out-Null
      $loaded = $true
    }
    Set-WallpaperHive 'HKU:\KaitoMachineDefault'
    Log 'Default-profile wallpaper applied.'
  } catch { Log "Default-profile wallpaper skipped: $($_.Exception.Message)" }
  finally {
    if ($loaded) { [GC]::Collect(); reg.exe unload 'HKU\KaitoMachineDefault' | Out-Null }
  }
} catch {
  Log "apply-wallpaper failed (ignored): $($_.Exception.Message)"
}
exit 0
