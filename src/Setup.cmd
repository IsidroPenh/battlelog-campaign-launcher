@echo off
rem Runs the setup assistant from source. Users get "Battlelog Campaign Launcher.exe" instead.
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0app\Setup.ps1"
