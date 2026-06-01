# Creates ITE-21.4.157 NeoForge pack from an already installed .minecraft.
# Use on your PC after NeoForge works. Upload resulting zip to GitHub Release.
# The zip contains versions/ITE-21.4.157 and selected NeoForge/open-source libraries.
# It intentionally does NOT copy vanilla Minecraft jar/assets/saves/accounts.

$ErrorActionPreference = "Stop"

$MinecraftVersion = "1.21.4"
$NeoForgeVersion = "21.4.157"
$ProfileName = "ITE-21.4.157"
$DefaultMinecraftDir = Join-Path $env:APPDATA ".minecraft"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$OutDir = Join-Path $ScriptDir "pack_build"
$OutZip = Join-Path $ScriptDir "$ProfileName-neoforge-pack.zip"

function Ensure-Dir($path) {
    if (!(Test-Path $path)) { New-Item -ItemType Directory -Force -Path $path | Out-Null }
}

function Ask-MinecraftDir {
    Write-Host ""
    Write-Host "Enter your .minecraft folder path or press Enter for default:" -ForegroundColor Yellow
    Write-Host $DefaultMinecraftDir -ForegroundColor Gray
    $entered = Read-Host ".minecraft path"
    if ([string]::IsNullOrWhiteSpace($entered)) { return $DefaultMinecraftDir }
    return $entered.Trim('"')
}

function Is-NeoForge-Version-Folder($folder) {
    $json = Get-ChildItem -Path $folder -Filter "*.json" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -eq $json) { return $false }
    $raw = Get-Content $json.FullName -Raw -ErrorAction SilentlyContinue
    if ([string]::IsNullOrWhiteSpace($raw)) { return $false }
    return ($raw -like "*neoforge*" -or $raw -like "*$NeoForgeVersion*")
}

function Find-NeoForge-Version($versionsDir) {
    $candidates = Get-ChildItem -Path $versionsDir -Directory -ErrorAction SilentlyContinue |
        Where-Object { Is-NeoForge-Version-Folder $_.FullName } |
        Sort-Object LastWriteTime -Descending

    if ($candidates.Count -gt 0) {
        Write-Host ""
        Write-Host "Found NeoForge-like version folders:" -ForegroundColor Green
        for ($i = 0; $i -lt $candidates.Count; $i++) {
            Write-Host "[$($i + 1)] $($candidates[$i].Name)"
        }
        Write-Host ""
        $choice = Read-Host "Choose folder number [Enter = 1]"
        if ([string]::IsNullOrWhiteSpace($choice)) { return $candidates[0] }
        $num = 0
        if ([int]::TryParse($choice, [ref]$num) -and $num -ge 1 -and $num -le $candidates.Count) {
            return $candidates[$num - 1]
        }
        return $candidates[0]
    }

    return $null
}

function Ask-VersionFolder($versionsDir) {
    Write-Host ""
    Write-Host "NeoForge version folder was not found automatically." -ForegroundColor Yellow
    Write-Host "Your versions folder is:" -ForegroundColor Yellow
    Write-Host $versionsDir -ForegroundColor Gray
    Write-Host ""
    Write-Host "Folders inside versions:" -ForegroundColor Cyan
    Get-ChildItem -Path $versionsDir -Directory -ErrorAction SilentlyContinue | Select-Object -First 80 | ForEach-Object {
        Write-Host " - $($_.Name)"
    }
    Write-Host ""
    Write-Host "Open .minecraft\versions and find the folder that starts/runs NeoForge 1.21.4." -ForegroundColor Yellow
    Write-Host "Then paste FULL path to that folder." -ForegroundColor Yellow
    Write-Host "Example: C:\Users\skadi\AppData\Roaming\.minecraft\versions\neoforge-21.4.157" -ForegroundColor Gray
    $manual = Read-Host "NeoForge version folder path"
    if ([string]::IsNullOrWhiteSpace($manual)) { return $null }
    $manual = $manual.Trim('"')
    if (!(Test-Path $manual)) { throw "Folder not found: $manual" }
    return Get-Item $manual
}

$MinecraftDir = Ask-MinecraftDir
Write-Host "Minecraft dir: $MinecraftDir" -ForegroundColor Cyan

$versionsDir = Join-Path $MinecraftDir "versions"
$librariesDir = Join-Path $MinecraftDir "libraries"

if (!(Test-Path $versionsDir)) {
    throw "versions folder not found: $versionsDir"
}

$sourceVersion = Find-NeoForge-Version $versionsDir
if ($null -eq $sourceVersion) {
    $sourceVersion = Ask-VersionFolder $versionsDir
}

if ($null -eq $sourceVersion) {
    throw "NeoForge version folder not selected. Install/run NeoForge $NeoForgeVersion first or paste folder manually."
}

Write-Host "Source NeoForge version: $($sourceVersion.FullName)" -ForegroundColor Green

if (Test-Path $OutDir) { Remove-Item -Recurse -Force $OutDir }
Ensure-Dir $OutDir

$targetVersionDir = Join-Path $OutDir ("versions\" + $ProfileName)
Ensure-Dir $targetVersionDir

# Copy version json and non-vanilla jar if present.
Copy-Item -Force (Join-Path $sourceVersion.FullName "*.json") $targetVersionDir -ErrorAction Stop
Get-ChildItem -Path $sourceVersion.FullName -Filter "*.jar" -ErrorAction SilentlyContinue | ForEach-Object {
    if ($_.Name -notlike "$MinecraftVersion.jar") {
        Copy-Item -Force $_.FullName $targetVersionDir
    }
}

# Rename json and id to ITE profile.
$jsonFile = Get-ChildItem -Path $targetVersionDir -Filter "*.json" | Select-Object -First 1
if ($null -eq $jsonFile) { throw "No json copied from source version." }
$targetJson = Join-Path $targetVersionDir "$ProfileName.json"
if ($jsonFile.FullName -ne $targetJson) { Move-Item -Force $jsonFile.FullName $targetJson }
$rawJson = Get-Content $targetJson -Raw
$rawJson = [Regex]::Replace($rawJson, '"id"\s*:\s*"[^"]+"', '"id": "' + $ProfileName + '"', 1)
Set-Content -Path $targetJson -Value $rawJson -Encoding UTF8

# Copy non-Mojang libraries from version json.
$json = Get-Content $targetJson -Raw | ConvertFrom-Json
if (!(Test-Path $librariesDir)) {
    Write-Host "libraries folder not found: $librariesDir" -ForegroundColor Yellow
    Write-Host "Pack will include only version json. User launcher may need to download libraries." -ForegroundColor Yellow
} else {
    $allowedPrefixes = @(
        "net.neoforged",
        "net.minecraftforge",
        "cpw.mods",
        "org.spongepowered",
        "io.github.llamalad7",
        "com.electronwill.night-config",
        "org.ow2.asm",
        "org.antlr",
        "org.apache.maven",
        "org.apache.commons",
        "commons-io",
        "commons-codec"
    )

    function Maven-Path($name) {
        $parts = $name.Split(':')
        if ($parts.Length -lt 3) { return $null }
        $group = $parts[0]
        $artifact = $parts[1]
        $version = $parts[2]
        $classifier = if ($parts.Length -ge 4) { "-" + $parts[3] } else { "" }
        $groupPath = $group.Replace('.', '\')
        return Join-Path $librariesDir (Join-Path $groupPath (Join-Path $artifact (Join-Path $version ("$artifact-$version$classifier.jar"))))
    }

    $copied = 0
    foreach ($lib in $json.libraries) {
        if ($null -eq $lib.name) { continue }
        $name = [string]$lib.name
        $allowed = $false
        foreach ($prefix in $allowedPrefixes) {
            if ($name.StartsWith($prefix + ":")) { $allowed = $true; break }
        }
        if (!$allowed) { continue }

        $source = Maven-Path $name
        if ($null -eq $source -or !(Test-Path $source)) { continue }

        $relative = $source.Substring($librariesDir.Length).TrimStart('\')
        $dest = Join-Path (Join-Path $OutDir "libraries") $relative
        Ensure-Dir (Split-Path -Parent $dest)
        Copy-Item -Force $source $dest
        $copied++
    }
    Write-Host "Libraries copied: $copied" -ForegroundColor Cyan
}

if (Test-Path $OutZip) { Remove-Item -Force $OutZip }
Compress-Archive -Path (Join-Path $OutDir "*") -DestinationPath $OutZip
Write-Host ""
Write-Host "Created pack: $OutZip" -ForegroundColor Green
Write-Host "Upload this zip to GitHub Release and set NeoForgePackUrl in IBEEditorInstaller.ps1" -ForegroundColor Yellow
