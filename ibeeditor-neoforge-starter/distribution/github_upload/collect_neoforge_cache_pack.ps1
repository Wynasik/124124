# Creates a test NeoForge cache pack from your installed .minecraft.
# Use only for testing. Do NOT include Mojang/Minecraft proprietary files.

$ErrorActionPreference = "Stop"

$MinecraftDir = Join-Path $env:APPDATA ".minecraft"
$OutDir = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "neoforge_cache_pack"
$OutZip = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "neoforge_cache_pack.zip"

Write-Host "Minecraft dir: $MinecraftDir" -ForegroundColor Cyan

$versionsDir = Join-Path $MinecraftDir "versions"
if (!(Test-Path $versionsDir)) {
    Write-Host "versions folder not found" -ForegroundColor Red
    exit 1
}

$versionFolder = Get-ChildItem -Path $versionsDir -Directory |
    Where-Object { $_.Name -like "*neoforge*" -or $_.Name -like "*21.4.157*" } |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1

if ($null -eq $versionFolder) {
    Write-Host "NeoForge version folder not found. Install NeoForge 21.4.157 first." -ForegroundColor Red
    exit 1
}

Write-Host "Found version folder: $($versionFolder.FullName)" -ForegroundColor Green

if (Test-Path $OutDir) { Remove-Item -Recurse -Force $OutDir }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

# Copy version json/folder, but remove jar if it looks like Minecraft jar.
$targetVersionDir = Join-Path $OutDir ("versions\" + $versionFolder.Name)
New-Item -ItemType Directory -Force -Path $targetVersionDir | Out-Null
Copy-Item -Force (Join-Path $versionFolder.FullName "*.json") $targetVersionDir -ErrorAction SilentlyContinue

# NeoForge version folder may contain its own jar. Copy only if it is not a vanilla 1.21.4 jar.
Get-ChildItem -Path $versionFolder.FullName -Filter "*.jar" -ErrorAction SilentlyContinue | ForEach-Object {
    if ($_.Name -notlike "1.21.4.jar") {
        Copy-Item -Force $_.FullName $targetVersionDir
    }
}

# Parse libraries from version json and copy only non-Mojang-ish libraries.
$jsonFile = Get-ChildItem -Path $versionFolder.FullName -Filter "*.json" | Select-Object -First 1
if ($null -eq $jsonFile) {
    Write-Host "No json in version folder" -ForegroundColor Red
    exit 1
}

$json = Get-Content $jsonFile.FullName -Raw | ConvertFrom-Json
$librariesRoot = Join-Path $MinecraftDir "libraries"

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
    return Join-Path $librariesRoot (Join-Path $groupPath (Join-Path $artifact (Join-Path $version ("$artifact-$version$classifier.jar"))))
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

    $relative = $source.Substring($librariesRoot.Length).TrimStart('\')
    $dest = Join-Path (Join-Path $OutDir "libraries") $relative
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest) | Out-Null
    Copy-Item -Force $source $dest
    $copied++
}

Write-Host "Copied open/NeoForge libraries: $copied" -ForegroundColor Cyan

if (Test-Path $OutZip) { Remove-Item -Force $OutZip }
Compress-Archive -Path (Join-Path $OutDir "*") -DestinationPath $OutZip
Write-Host "Created: $OutZip" -ForegroundColor Green
Write-Host "Review the zip before uploading. Do not include Mojang/Minecraft files." -ForegroundColor Yellow
