# Builds ITEEditorModInstaller.exe from UniversalModInstaller.ps1 using ps2exe.
# Run this on Windows PowerShell from this folder.

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$InputPs1 = Join-Path $ScriptDir "UniversalModInstaller.ps1"
$OutputExe = Join-Path $ScriptDir "ITEEditorModInstaller.exe"

if (!(Test-Path $InputPs1)) {
    Write-Host "Cannot find: $InputPs1" -ForegroundColor Red
    exit 1
}

Write-Host "Installing/checking ps2exe module..." -ForegroundColor Cyan

if (!(Get-Module -ListAvailable -Name ps2exe)) {
    try { Set-PSRepository -Name "PSGallery" -InstallationPolicy Trusted -ErrorAction SilentlyContinue } catch {}
    Install-Module ps2exe -Scope CurrentUser -Force
}

Import-Module ps2exe -Force

if (Test-Path $OutputExe) { Remove-Item $OutputExe -Force }

Write-Host "Building EXE..." -ForegroundColor Cyan
Invoke-ps2exe `
    -inputFile $InputPs1 `
    -outputFile $OutputExe `
    -noConsole `
    -noOutput `
    -STA `
    -title "ITE Mod Installer" `
    -description "Universal ITE/IBE Editor mod installer" `
    -company "ITE" `
    -product "ITE Mod Installer" `
    -version "1.0.0"

Write-Host "Done: $OutputExe" -ForegroundColor Green
