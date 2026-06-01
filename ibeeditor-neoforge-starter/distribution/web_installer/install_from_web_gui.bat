@echo off
cd /d "%~dp0"

echo Starting IBE Editor Web GUI Installer...
echo If the GUI closes with an error, copy the text from this window.
echo.

powershell -STA -NoProfile -ExecutionPolicy Bypass -Command "try { & '%~dp0install_web_gui.ps1' } catch { Write-Host ''; Write-Host 'INSTALLER CRASHED:' -ForegroundColor Red; Write-Host $_.Exception.Message -ForegroundColor Red; Write-Host $_.ScriptStackTrace; exit 1 }"

if errorlevel 1 (
    echo.
    echo Installer crashed. Press any key to close.
    pause >nul
)
