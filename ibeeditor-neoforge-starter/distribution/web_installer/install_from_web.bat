@echo off
cd /d "%~dp0"

echo Starting IBE Editor Web Installer...
echo.

powershell -NoProfile -ExecutionPolicy Bypass -Command "try { & '%~dp0install_from_web.ps1' } catch { Write-Host ''; Write-Host 'INSTALLER CRASHED:' -ForegroundColor Red; Write-Host $_.Exception.Message -ForegroundColor Red; Write-Host $_.ScriptStackTrace; exit 1 }"

if errorlevel 1 (
    echo.
    echo Installer crashed. Press any key to close.
    pause >nul
)
