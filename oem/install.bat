@echo off
rem Kaito-Machine: runs at the final step of Dockur Windows Setup (C:\OEM).
powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\OEM\apply-wallpaper.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\OEM\install-dev-tools.ps1
exit /b 0
