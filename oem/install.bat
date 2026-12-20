@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\OEM\apply-wallpaper.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\OEM\install-dev-tools.ps1
exit /b 0
