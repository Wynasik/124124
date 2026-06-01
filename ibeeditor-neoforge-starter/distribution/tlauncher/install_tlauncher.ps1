# IBE Editor installer for TLauncher-like launchers on Windows
# Copies the mod jar, optionally installs NeoForge client files, and creates a desktop shortcut to TLauncher.

$ErrorActionPreference = "Stop"

$MinecraftVersion = "1.21.4"
$NeoForgeVersion = "21.4.156"
$DefaultMinecraftDir = Join-Path $env:APPDATA ".minecraft"
$TempDir = Join-Path $env:TEMP "ibeeditor-tlauncher-install"
$InstallerJar = Join-Path $TempDir "neoforge-$NeoForgeVersion-installer.jar"
$InstallerUrl = "https://maven.neoforged.net/releases/net/neoforged/neoforge/$NeoForgeVersion/neoforge-$NeoForgeVersion-installer.jar"

function Info($text) { Write-Host "[IBE/TLauncher Installer] $text" -ForegroundColor Cyan }
function Warn($text) { Write-Host "[IBE/TLauncher Installer] WARNING: $text" -ForegroundColor Yellow }
function Fail($text) { Write-Host "[IBE/TLauncher Installer] ERROR: $text" -ForegroundColor Red; Read-Host "Press Enter to exit"; exit 1 }

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$PossibleModsDir = Join-Path $ScriptDir "mods"

Write-Host ""
Write-Host "IBE Editor installer for TLauncher / custom launchers" -ForegroundColor Green
Write-Host "Minecraft version: $MinecraftVersion, NeoForge: $NeoForgeVersion"
Write-Host ""

$MinecraftDirInput = Read-Host "Minecraft folder path [Enter = $DefaultMinecraftDir]"
if ([string]::IsNullOrWhiteSpace($MinecraftDirInput)) { $MinecraftDir = $DefaultMinecraftDir } else { $MinecraftDir = $MinecraftDirInput.Trim('"') }

$ModsDir = Join-Path $MinecraftDir "mods"
Info "Minecraft dir: $MinecraftDir"
Info "Mods dir: $ModsDir"

if (!(Test-Path $MinecraftDir)) { New-Item -ItemType Directory -Force -Path $MinecraftDir | Out-Null }
if (!(Test-Path $ModsDir)) { New-Item -ItemType Directory -Force -Path $ModsDir | Out-Null }
if (!(Test-Path $TempDir)) { New-Item -ItemType Directory -Force -Path $TempDir | Out-Null }

# Find mod jar near installer
$ModJar = Get-ChildItem -Path $PossibleModsDir -Filter "*.jar" -ErrorAction SilentlyContinue | Select-Object -First 1
if ($null -eq $ModJar) {
    $ModJar = Get-ChildItem -Path $ScriptDir -Filter "*.jar" -ErrorAction SilentlyContinue | Where-Object { $_.Name -notlike "neoforge-*-installer.jar" } | Select-Object -First 1
}
if ($null -eq $ModJar) {
    Fail "Mod jar not found. Put your built mod jar into: $PossibleModsDir"
}
Info "Found mod jar: $($ModJar.Name)"

# Copy mod jar
Info "Copying mod jar to mods folder..."
Copy-Item -Force $ModJar.FullName (Join-Path $ModsDir $ModJar.Name)

# Optional NeoForge install
$installNeo = Read-Host "Install NeoForge client files into this .minecraft? [Y/n]"
if ([string]::IsNullOrWhiteSpace($installNeo) -or $installNeo.ToLower().StartsWith("y") -or $installNeo.ToLower().StartsWith("д")) {
    $java = Get-Command java -ErrorAction SilentlyContinue
    if ($null -eq $java) {
        Warn "Java not found in PATH. Skipping NeoForge installer. Install Java 21 or install NeoForge through TLauncher manually."
    } else {
        if (!(Test-Path $InstallerJar)) {
            Info "Downloading NeoForge $NeoForgeVersion..."
            Invoke-WebRequest -Uri $InstallerUrl -OutFile $InstallerJar
        }
        Info "Running NeoForge installer..."
        & java -jar $InstallerJar --install-client $MinecraftDir
        if ($LASTEXITCODE -ne 0) {
            Warn "NeoForge installer returned an error. If TLauncher has its own NeoForge install button, use it there."
        } else {
            Info "NeoForge client files installed."
        }
    }
} else {
    Warn "Skipped NeoForge install. In TLauncher select/install NeoForge $MinecraftVersion manually."
}

# Find TLauncher executable
$Candidates = @(
    (Join-Path $MinecraftDir "TLauncher.exe"),
    (Join-Path $env:APPDATA ".tlauncher\TLauncher.exe"),
    (Join-Path $env:LOCALAPPDATA "Programs\TLauncher\TLauncher.exe"),
    (Join-Path $env:ProgramFiles "TLauncher\TLauncher.exe"),
    (Join-Path ${env:ProgramFiles(x86)} "TLauncher\TLauncher.exe")
)

$TLauncherPath = $null
foreach ($candidate in $Candidates) {
    if ($candidate -and (Test-Path $candidate)) { $TLauncherPath = $candidate; break }
}

if ($null -eq $TLauncherPath) {
    $manual = Read-Host "TLauncher.exe not found. Enter full path to TLauncher.exe or press Enter to skip shortcut"
    if (![string]::IsNullOrWhiteSpace($manual)) {
        $manual = $manual.Trim('"')
        if (Test-Path $manual) { $TLauncherPath = $manual }
        else { Warn "Path not found: $manual" }
    }
}

if ($null -ne $TLauncherPath) {
    Info "Creating desktop shortcut to TLauncher..."
    $Desktop = [Environment]::GetFolderPath("Desktop")
    $ShortcutPath = Join-Path $Desktop "IBE Editor TLauncher.lnk"
    $WshShell = New-Object -ComObject WScript.Shell
    $Shortcut = $WshShell.CreateShortcut($ShortcutPath)
    $Shortcut.TargetPath = $TLauncherPath
    $Shortcut.WorkingDirectory = Split-Path -Parent $TLauncherPath
    $Shortcut.IconLocation = $TLauncherPath
    $Shortcut.Save()
    Info "Shortcut created: $ShortcutPath"
} else {
    Warn "Desktop shortcut was not created. You can launch TLauncher manually."
}

Write-Host ""
Write-Host "DONE" -ForegroundColor Green
Write-Host "1. Open TLauncher."
Write-Host "2. Select/install NeoForge $MinecraftVersion."
Write-Host "3. Make sure the mod is in: $ModsDir"
Write-Host "4. Start the game."
Write-Host ""
Read-Host "Press Enter to exit"
