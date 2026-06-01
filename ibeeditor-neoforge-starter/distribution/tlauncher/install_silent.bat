@echo off
cd /d "%~dp0"
start "IBE Editor Installer" powershell -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0install_gui.ps1"
