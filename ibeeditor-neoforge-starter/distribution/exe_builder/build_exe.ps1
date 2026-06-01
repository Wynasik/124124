# Builds IBEEditorInstaller.exe from IBEEditorInstaller.ps1 using ps2exe.
# Run this on Windows PowerShell from this folder.

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$InputPs1 = Join-Path $ScriptDir "IBEEditorInstaller.ps1"
$OutputExe = Join-Path $ScriptDir "IBEEditorInstaller.exe"

if (!(Test-Path $InputPs1)) {
    Write-Host "Cannot find: $InputPs1" -ForegroundColor Red
    exit 1
}

Write-Host "Installing/checking ps2exe module..." -ForegroundColor Cyan

if (!(Get-Module -ListAvailable -Name ps2exe)) {
    try {
        Set-PSRepository -Name "PSGallery" -InstallationPolicy Trusted -ErrorAction SilentlyContinue
    } catch {}
    Install-Module ps2exe -Scope CurrentUser -Force
}

Import-Module ps2exe -Force

if (Test-Path $OutputExe) {
    Remove-Item $OutputExe -Force
}

Write-Host "Building exe..." -ForegroundColor Cyan

# -noConsole = no black console window.
# -noOutput = suppress stdout/stderr windows.
# -STA = needed for WinForms.
Invoke-ps2exe `
    -inputFile $InputPs1 `
    -outputFile $OutputExe `
    -noConsole `
    -noOutput `
    -STA `
    -title "IBE Editor Installer" `
    -description "IBE Editor Web Installer for NeoForge" `
    -company "IBE Editor" `
    -product "IBE Editor Installer" `
    -version "1.0.0"

Write-Host "Done: $OutputExe" -ForegroundColor Green
Write-Host "You can now send IBEEditorInstaller.exe to users." -ForegroundColor Green
