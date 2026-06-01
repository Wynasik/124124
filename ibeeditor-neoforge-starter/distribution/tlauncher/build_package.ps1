# Run from project root or distribution/tlauncher.
$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ProjectRoot = Split-Path (Split-Path $ScriptDir -Parent) -Parent
$ModsDir = Join-Path $ScriptDir "mods"

if (!(Test-Path $ModsDir)) { New-Item -ItemType Directory -Force -Path $ModsDir | Out-Null }

$Jar = Get-ChildItem -Path (Join-Path $ProjectRoot "build\libs") -Filter "*.jar" -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -notlike "*-sources.jar" -and $_.Name -notlike "*-javadoc.jar" } |
    Select-Object -First 1

if ($null -eq $Jar) {
    Write-Host "Mod jar not found. Run: .\gradlew build" -ForegroundColor Red
    exit 1
}

Copy-Item -Force $Jar.FullName (Join-Path $ModsDir $Jar.Name)
Write-Host "Copied mod jar to $ModsDir" -ForegroundColor Green

$Zip = Join-Path $ProjectRoot "IBEEditor-TLauncher-Installer.zip"
if (Test-Path $Zip) { Remove-Item $Zip -Force }
Compress-Archive -Path (Join-Path $ScriptDir "*") -DestinationPath $Zip
Write-Host "Package created: $Zip" -ForegroundColor Green
