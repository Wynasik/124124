@echo off
cd /d "%~dp0"

echo Starting IBE Editor GUI installer...
echo If the installer closes, copy the error text from this window and send it.
echo.

powershell -STA -NoProfile -ExecutionPolicy Bypass -Command "try { & '%~dp0install_gui.ps1' } catch { Write-Host ''; Write-Host 'INSTALLER CRASHED:' -ForegroundColor Red; Write-Host $_.Exception.Message -ForegroundColor Red; Write-Host $_.ScriptStackTrace; exit 1 }"

if errorlevel 1 (
    echo.
    echo Installer crashed. Press any key to close.
    pause >nul
)
