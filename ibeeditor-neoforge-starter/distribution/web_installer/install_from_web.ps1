# IBE Editor web installer
# Downloads mod jar from GitHub Releases and NeoForge installer from official NeoForge Maven.
# ASCII-only for Windows PowerShell 5 compatibility.

$ErrorActionPreference = "Stop"

# ===================== EDIT THIS =====================
# Put your GitHub repository here: owner/repository
# Example: $GitHubRepo = "wynasik/IBEEditor-NeoForge"
$GitHubRepo = "YOUR_GITHUB_NAME/YOUR_REPO_NAME"

# If you want direct jar URL instead of GitHub latest release, put it here.
# Example: $ModDirectUrl = "https://github.com/USER/REPO/releases/download/v0.1.0/ibeeditor-0.1.0.jar"
$ModDirectUrl = ""

# Asset name filter for GitHub Release. Usually leave as .jar.
$AssetContains = ".jar"

$MinecraftVersion = "1.21.4"
$NeoForgeVersion = "21.4.156"
# =====================================================

$MinecraftDir = Join-Path $env:APPDATA ".minecraft"
$ModsDir = Join-Path $MinecraftDir "mods"
$VersionsDir = Join-Path $MinecraftDir "versions"
$InstallerCacheDir = Join-Path $VersionsDir "_ibeeditor_neoforge_installer"
$DownloadDir = Join-Path $env:TEMP "ibeeditor-web-installer"

$NeoForgeInstallerName = "neoforge-$NeoForgeVersion-installer.jar"
$NeoForgeInstallerPath = Join-Path $InstallerCacheDir $NeoForgeInstallerName
$NeoForgeInstallerUrl = "https://maven.neoforged.net/releases/net/neoforged/neoforge/$NeoForgeVersion/$NeoForgeInstallerName"

function Info($text) {
    Write-Host "[IBE Web Installer] $text" -ForegroundColor Cyan
}

function Warn($text) {
    Write-Host "[IBE Web Installer] WARNING: $text" -ForegroundColor Yellow
}

function Fail($text) {
    Write-Host "[IBE Web Installer] ERROR: $text" -ForegroundColor Red
    Write-Host ""
    Read-Host "Press Enter to exit"
    exit 1
}

function Ensure-Dir($path) {
    if (!(Test-Path $path)) { New-Item -ItemType Directory -Force -Path $path | Out-Null }
}

function Get-ModUrlFromGithubLatestRelease {
    if ($GitHubRepo -eq "YOUR_GITHUB_NAME/YOUR_REPO_NAME" -or [string]::IsNullOrWhiteSpace($GitHubRepo)) {
        Write-Host ""
        Write-Host "GitHub repository is not configured." -ForegroundColor Yellow
        Write-Host "Enter it in format: USERNAME/REPOSITORY"
        Write-Host "Example: skadi/ibeeditor-neoforge"
        $enteredRepo = Read-Host "GitHub repo"
        if ([string]::IsNullOrWhiteSpace($enteredRepo)) {
            Fail "GitHub repo was not provided."
        }
        $script:GitHubRepo = $enteredRepo.Trim()
    }

    $api = "https://api.github.com/repos/$GitHubRepo/releases/latest"
    Info "Reading GitHub latest release: $api"

    try {
        $release = Invoke-RestMethod -Uri $api -Headers @{ "User-Agent" = "IBEEditorInstaller" }
    } catch {
        Fail "Cannot read GitHub latest release. Make sure repo is public and has Releases. Repo: $GitHubRepo"
    }

    if ($null -eq $release.assets -or $release.assets.Count -eq 0) {
        Fail "Latest GitHub release has no assets. Upload your mod jar to the release assets."
    }

    $asset = $release.assets |
        Where-Object {
            $_.name -like "*$AssetContains*" -and
            $_.name -notlike "*-sources.jar" -and
            $_.name -notlike "*-javadoc.jar"
        } |
        Select-Object -First 1

    if ($null -eq $asset) {
        Fail "No mod jar asset found in latest release. Need a .jar asset, not sources/javadoc."
    }

    Info "GitHub asset found: $($asset.name)"
    return $asset.browser_download_url
}

function Download-File($url, $outFile) {
    Info "Downloading: $url"
    Invoke-WebRequest -Uri $url -OutFile $outFile -Headers @{ "User-Agent" = "IBEEditorInstaller" }
    if (!(Test-Path $outFile)) { Fail "Download failed: $url" }
}

function Install-NeoForge {
    $java = Get-Command java -ErrorAction SilentlyContinue
    if ($null -eq $java) {
        Fail "Java not found in PATH. Install Java 21, then run installer again."
    }

    Ensure-Dir $VersionsDir
    Ensure-Dir $InstallerCacheDir

    if (!(Test-Path $NeoForgeInstallerPath)) {
        Download-File $NeoForgeInstallerUrl $NeoForgeInstallerPath
    } else {
        Info "NeoForge installer already exists: $NeoForgeInstallerPath"
    }

    Info "Installing NeoForge into .minecraft versions..."
    $process = Start-Process -FilePath "java" -ArgumentList @("-jar", $NeoForgeInstallerPath, "--install-client", $MinecraftDir) -Wait -PassThru -NoNewWindow

    if ($process.ExitCode -ne 0) {
        Fail "NeoForge installer failed with exit code $($process.ExitCode)."
    }

    $foundVersion = Get-ChildItem -Path $VersionsDir -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -like "*neoforge*" -or $_.Name -like "*$NeoForgeVersion*" } |
        Select-Object -First 1

    if ($null -ne $foundVersion) {
        Info "NeoForge version folder found: $($foundVersion.FullName)"
    } else {
        Warn "NeoForge installer finished, but version folder was not detected. Check .minecraft\versions."
    }
}

function Download-And-Copy-Mod {
    Ensure-Dir $ModsDir
    Ensure-Dir $DownloadDir

    if (![string]::IsNullOrWhiteSpace($ModDirectUrl)) {
        $modUrl = $ModDirectUrl
    } else {
        $modUrl = Get-ModUrlFromGithubLatestRelease
    }

    $fileName = Split-Path $modUrl -Leaf
    if ([string]::IsNullOrWhiteSpace($fileName) -or $fileName -notlike "*.jar") {
        $fileName = "ibeeditor-latest.jar"
    }

    $downloadedMod = Join-Path $DownloadDir $fileName
    Download-File $modUrl $downloadedMod

    Info "Copying mod to: $ModsDir"
    Copy-Item -Force $downloadedMod (Join-Path $ModsDir $fileName)
    Info "Mod installed: $(Join-Path $ModsDir $fileName)"
}

Write-Host ""
Write-Host "IBE Editor Web Installer" -ForegroundColor Green
Write-Host "Minecraft: $MinecraftVersion | NeoForge: $NeoForgeVersion"
Write-Host "Minecraft dir: $MinecraftDir"
Write-Host ""

Ensure-Dir $MinecraftDir
Ensure-Dir $ModsDir
Ensure-Dir $VersionsDir

Download-And-Copy-Mod
Install-NeoForge

Write-Host ""
Write-Host "DONE" -ForegroundColor Green
Write-Host "Next steps:"
Write-Host "1. Open TLauncher."
Write-Host "2. Select NeoForge $MinecraftVersion."
Write-Host "3. Press Play."
Write-Host ""
Read-Host "Press Enter to exit"
