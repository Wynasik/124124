# IBE Editor installer for Windows
# Installs NeoForge 1.21.4, copies the mod jar, and creates a desktop shortcut.

$ErrorActionPreference = "Stop"

$MinecraftVersion = "1.21.4"
$NeoForgeVersion = "21.4.156"
$ModName = "IBE Editor"
$MinecraftDir = Join-Path $env:APPDATA ".minecraft"
$ModsDir = Join-Path $MinecraftDir "mods"
$InstallDir = Join-Path $MinecraftDir "ibeeditor-launcher"
$TempDir = Join-Path $env:TEMP "ibeeditor-install"
$InstallerJar = Join-Path $TempDir "neoforge-$NeoForgeVersion-installer.jar"
$InstallerUrl = "https://maven.neoforged.net/releases/net/neoforged/neoforge/$NeoForgeVersion/neoforge-$NeoForgeVersion-installer.jar"

function Info($text) {
    Write-Host "[IBE Installer] $text" -ForegroundColor Cyan
}

function Fail($text) {
    Write-Host "[IBE Installer] ERROR: $text" -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit 1
}

Info "Minecraft dir: $MinecraftDir"

if (!(Test-Path $MinecraftDir)) {
    New-Item -ItemType Directory -Force -Path $MinecraftDir | Out-Null
}
if (!(Test-Path $ModsDir)) {
    New-Item -ItemType Directory -Force -Path $ModsDir | Out-Null
}
if (!(Test-Path $TempDir)) {
    New-Item -ItemType Directory -Force -Path $TempDir | Out-Null
}
if (!(Test-Path $InstallDir)) {
    New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
}

# Find Java
$java = Get-Command java -ErrorAction SilentlyContinue
if ($null -eq $java) {
    Fail "Java not found. Install Java 21 first, then run this installer again."
}

# Find mod jar near this installer
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$PossibleModsDir = Join-Path $ScriptDir "mods"
$ModJar = Get-ChildItem -Path $PossibleModsDir -Filter "*.jar" -ErrorAction SilentlyContinue | Select-Object -First 1

if ($null -eq $ModJar) {
    $ModJar = Get-ChildItem -Path $ScriptDir -Filter "*.jar" -ErrorAction SilentlyContinue | Where-Object { $_.Name -notlike "neoforge-*-installer.jar" } | Select-Object -First 1
}

if ($null -eq $ModJar) {
    Fail "Mod jar not found. Put your built mod jar into this folder: $PossibleModsDir"
}

Info "Found mod jar: $($ModJar.FullName)"

# Download NeoForge installer
if (!(Test-Path $InstallerJar)) {
    Info "Downloading NeoForge $NeoForgeVersion..."
    Invoke-WebRequest -Uri $InstallerUrl -OutFile $InstallerJar
} else {
    Info "NeoForge installer already downloaded."
}

# Install NeoForge client profile
Info "Installing NeoForge client profile..."
& java -jar $InstallerJar --install-client $MinecraftDir
if ($LASTEXITCODE -ne 0) {
    Fail "NeoForge installer failed."
}

# Copy mod
Info "Copying mod to mods folder..."
Copy-Item -Force $ModJar.FullName (Join-Path $ModsDir $ModJar.Name)

# Write launcher helper script
$LauncherScript = Join-Path $InstallDir "launch_ibeeditor.ps1"
@'
$ErrorActionPreference = "SilentlyContinue"

# Opens the official Minecraft Launcher. Select the NeoForge 1.21.4 profile and press Play.
$possible = @(
    "$env:ProgramFiles(x86)\Minecraft Launcher\MinecraftLauncher.exe",
    "$env:ProgramFiles\Minecraft Launcher\MinecraftLauncher.exe",
    "$env:LOCALAPPDATA\Programs\Minecraft Launcher\MinecraftLauncher.exe"
)

foreach ($path in $possible) {
    if (Test-Path $path) {
        Start-Process $path
        exit
    }
}

# Microsoft Store launcher fallback.
Start-Process "shell:AppsFolder\Microsoft.4297127D64EC_8wekyb3d8bbwe!Minecraft"
'@ | Set-Content -Path $LauncherScript -Encoding UTF8

# Create desktop shortcut
Info "Creating desktop shortcut..."
$Desktop = [Environment]::GetFolderPath("Desktop")
$ShortcutPath = Join-Path $Desktop "IBE Editor Minecraft.lnk"
$WshShell = New-Object -ComObject WScript.Shell
$Shortcut = $WshShell.CreateShortcut($ShortcutPath)
$Shortcut.TargetPath = "powershell.exe"
$Shortcut.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$LauncherScript`""
$Shortcut.WorkingDirectory = $InstallDir
$Shortcut.IconLocation = "shell32.dll,13"
$Shortcut.Save()

Info "Done. Desktop shortcut created: $ShortcutPath"
Write-Host ""
Write-Host "IMPORTANT:" -ForegroundColor Yellow
Write-Host "1. Open the desktop shortcut."
Write-Host "2. In Minecraft Launcher select the NeoForge $MinecraftVersion profile."
Write-Host "3. Press Play."
Write-Host ""
Read-Host "Press Enter to exit"
