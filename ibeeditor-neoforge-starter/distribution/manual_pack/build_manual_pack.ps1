# Creates ITE-Editor-Manual.zip with the latest built mod jar.
# Run from project root or distribution/manual_pack.

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ProjectRoot = Split-Path (Split-Path $ScriptDir -Parent) -Parent
$ModsDir = Join-Path $ScriptDir "mods"
$OutZip = Join-Path $ProjectRoot "ITE-Editor-Manual.zip"

if (!(Test-Path $ModsDir)) { New-Item -ItemType Directory -Force -Path $ModsDir | Out-Null }

$Jar = Get-ChildItem -Path (Join-Path $ProjectRoot "build\libs") -Filter "*.jar" -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -notlike "*-sources.jar" -and $_.Name -notlike "*-javadoc.jar" } |
    Select-Object -First 1

if ($null -eq $Jar) {
    Write-Host "Mod jar not found. Run .\gradlew build first." -ForegroundColor Red
    exit 1
}

Get-ChildItem -Path $ModsDir -Filter "*.jar" -ErrorAction SilentlyContinue | Remove-Item -Force
Copy-Item -Force $Jar.FullName (Join-Path $ModsDir $Jar.Name)
Write-Host "Copied mod jar: $($Jar.Name)" -ForegroundColor Green

if (Test-Path $OutZip) { Remove-Item $OutZip -Force }
Compress-Archive -Path (Join-Path $ScriptDir "*") -DestinationPath $OutZip
Write-Host "Created: $OutZip" -ForegroundColor Green
