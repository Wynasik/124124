# IBE Editor / ITE GUI installer
# Pretty GUI, no console in EXE build.
# Downloads mod from GitHub and NeoForge installer from official NeoForge Maven or your mirror.
# ASCII-only for Windows PowerShell 5 compatibility.

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
[System.Windows.Forms.Application]::EnableVisualStyles()

# ===================== CONFIG =====================
$MinecraftVersion = "1.21.4"
$NeoForgeVersion = "21.4.157"
$ProfileName = "ITE-21.4.157"

# Put direct GitHub Release link to your mod jar here.
# Example: https://github.com/USER/REPO/releases/download/v0.1.0/ibeeditor-0.1.0.jar
$ModJarUrl = "PASTE_MOD_JAR_URL_HERE"

# Official NeoForge Maven URL. If official site is blocked, replace this with your GitHub Release mirror URL.
# Example mirror: https://github.com/USER/REPO/releases/download/v0.1.0/neoforge-21.4.157-installer.jar
$NeoForgeInstallerName = "neoforge-$NeoForgeVersion-installer.jar"
$NeoForgeInstallerUrl = "https://maven.neoforged.net/releases/net/neoforged/neoforge/$NeoForgeVersion/$NeoForgeInstallerName"

# Optional offline/mirror pack. If this is filled, installer downloads this zip and extracts it
# into .minecraft instead of running NeoForge installer. Zip must contain folders versions/ and libraries/.
# Example: https://github.com/USER/REPO/releases/download/v0.1.0/ITE-21.4.157-neoforge-pack.zip
$NeoForgePackUrl = ""

# If true, installer will NOT fallback to running NeoForge installer.
# Use this when users cannot access NeoForge Maven without VPN.
$RequireNeoForgePack = $true
# ==================================================

$DefaultMinecraftDir = Join-Path $env:APPDATA ".minecraft"

function Add-Log($text) {
    $time = Get-Date -Format "HH:mm:ss"
    $logBox.AppendText("[$time] $text`r`n")
    $logBox.SelectionStart = $logBox.Text.Length
    $logBox.ScrollToCaret()
    [System.Windows.Forms.Application]::DoEvents()
}

function Set-Progress($value, $text) {
    if ($value -lt 0) {
        $progress.Style = 'Marquee'
    } else {
        $progress.Style = 'Continuous'
        $progress.Value = [Math]::Max(0, [Math]::Min(100, [int]$value))
    }
    if ($null -ne $text) { $statusLabel.Text = $text }
    [System.Windows.Forms.Application]::DoEvents()
}

function Set-ControlEnabled($control, $enabled) {
    if ($null -ne $control -and $control -is [System.Windows.Forms.Control]) { $control.Enabled = $enabled }
}

function Set-Busy($busy) {
    $enabled = -not $busy
    Set-ControlEnabled $installButton $enabled
    Set-ControlEnabled $openMcButton $enabled
    Set-ControlEnabled $openModsButton $enabled
    if (-not $busy) { Set-Progress 0 "Ready" }
    [System.Windows.Forms.Application]::DoEvents()
}

function Ensure-Dir($path) {
    if (!(Test-Path $path)) { New-Item -ItemType Directory -Force -Path $path | Out-Null }
}

function Download-File($url, $outFile, $label) {
    Add-Log "Downloading $label"
    Add-Log $url

    $request = [System.Net.HttpWebRequest]::Create($url)
    $request.UserAgent = "ITEInstaller"
    $response = $request.GetResponse()
    try {
        $total = $response.ContentLength
        $input = $response.GetResponseStream()
        $output = [System.IO.File]::Open($outFile, [System.IO.FileMode]::Create)
        try {
            $buffer = New-Object byte[] 65536
            $readTotal = 0L
            while (($read = $input.Read($buffer, 0, $buffer.Length)) -gt 0) {
                $output.Write($buffer, 0, $read)
                $readTotal += $read
                if ($total -gt 0) {
                    $percent = [int](($readTotal * 100) / $total)
                    Set-Progress $percent "${label}: $percent%"
                } else {
                    Set-Progress -1 "${label}: downloading"
                }
            }
        } finally {
            $output.Close()
            $input.Close()
        }
    } finally {
        $response.Close()
    }

    Set-Progress 100 "${label}: done"
    Add-Log "$label downloaded"
}

function Create-Ite-VersionProfile($minecraftDir) {
    $versionsDir = Join-Path $minecraftDir "versions"
    $targetDir = Join-Path $versionsDir $ProfileName
    Ensure-Dir $versionsDir

    Add-Log "Creating custom version name: $ProfileName"

    $sourceDir = $null
    $dirs = Get-ChildItem -Path $versionsDir -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -ne $ProfileName -and $_.Name -notlike "_ite_*" -and ($_.Name -like "*neoforge*" -or $_.Name -like "*$NeoForgeVersion*") } |
        Sort-Object LastWriteTime -Descending

    foreach ($dir in $dirs) {
        $json = Get-ChildItem -Path $dir.FullName -Filter "*.json" -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($null -ne $json) {
            $raw = Get-Content $json.FullName -Raw -ErrorAction SilentlyContinue
            if ($raw -like "*neoforge*" -or $raw -like "*$NeoForgeVersion*") {
                $sourceDir = $dir.FullName
                break
            }
        }
    }

    if ($null -eq $sourceDir) {
        Add-Log "Could not find NeoForge version folder. TLauncher may still show original NeoForge name."
        return
    }

    if (Test-Path $targetDir) { Remove-Item -Recurse -Force $targetDir }
    Copy-Item -Recurse -Force $sourceDir $targetDir

    $jsonFile = Get-ChildItem -Path $targetDir -Filter "*.json" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -eq $jsonFile) {
        Add-Log "Copied version folder, but json was not found."
        return
    }

    $targetJson = Join-Path $targetDir "$ProfileName.json"
    if ($jsonFile.FullName -ne $targetJson) {
        Move-Item -Force $jsonFile.FullName $targetJson
    }

    $rawJson = Get-Content $targetJson -Raw
    $rawJson = [Regex]::Replace($rawJson, '"id"\s*:\s*"[^"]+"', '"id": "' + $ProfileName + '"', 1)
    Set-Content -Path $targetJson -Value $rawJson -Encoding UTF8

    # If a jar exists in the source version folder, duplicate it with the custom profile name.
    $jar = Get-ChildItem -Path $targetDir -Filter "*.jar" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -ne $jar) {
        $targetJar = Join-Path $targetDir "$ProfileName.jar"
        if ($jar.FullName -ne $targetJar) { Copy-Item -Force $jar.FullName $targetJar }
    }

    Add-Log "Custom version folder ready: $targetDir"
}

function Install-NeoForgePack($minecraftDir, $downloadDir) {
    if ([string]::IsNullOrWhiteSpace($NeoForgePackUrl)) { return $false }

    $packName = Split-Path $NeoForgePackUrl -Leaf
    if ([string]::IsNullOrWhiteSpace($packName) -or $packName -notlike "*.zip") { $packName = "$ProfileName-neoforge-pack.zip" }
    $packPath = Join-Path $downloadDir $packName
    $unpackDir = Join-Path $downloadDir "neoforge-pack-unpacked"

    if (Test-Path $unpackDir) { Remove-Item -Recurse -Force $unpackDir }
    Ensure-Dir $unpackDir

    Download-File $NeoForgePackUrl $packPath "NeoForge pack"
    Add-Log "Extracting NeoForge pack..."
    Set-Progress -1 "Extracting NeoForge pack"
    Expand-Archive -Force -Path $packPath -DestinationPath $unpackDir

    $versionsSource = Join-Path $unpackDir "versions"
    $librariesSource = Join-Path $unpackDir "libraries"

    if (!(Test-Path $versionsSource)) { throw "NeoForge pack is invalid: versions folder not found inside zip." }

    Add-Log "Copying version files..."
    Copy-Item -Recurse -Force (Join-Path $versionsSource "*") (Join-Path $minecraftDir "versions")

    if (Test-Path $librariesSource) {
        Add-Log "Copying library files..."
        Ensure-Dir (Join-Path $minecraftDir "libraries")
        Copy-Item -Recurse -Force (Join-Path $librariesSource "*") (Join-Path $minecraftDir "libraries")
    }

    Add-Log "NeoForge pack installed."
    return $true
}

function Install-Now {
    try {
        Set-Busy $true

        $minecraftDir = $minecraftDirBox.Text.Trim('"')
        if ([string]::IsNullOrWhiteSpace($minecraftDir)) { throw "Minecraft folder is empty." }
        if ($ModJarUrl -eq "PASTE_MOD_JAR_URL_HERE" -or [string]::IsNullOrWhiteSpace($ModJarUrl)) { throw "Installer is not configured. Set ModJarUrl inside IBEEditorInstaller.ps1 before building EXE." }

        $modsDir = Join-Path $minecraftDir "mods"
        $versionsDir = Join-Path $minecraftDir "versions"
        $installerCacheDir = Join-Path $versionsDir "_ite_neoforge_installer"
        $downloadDir = Join-Path $env:TEMP "ite-installer"
        $neoInstallerPath = Join-Path $installerCacheDir $NeoForgeInstallerName

        Ensure-Dir $minecraftDir
        Ensure-Dir $modsDir
        Ensure-Dir $versionsDir
        Ensure-Dir $installerCacheDir
        Ensure-Dir $downloadDir

        Add-Log "Minecraft folder: $minecraftDir"
        Add-Log "Mods folder: $modsDir"
        Add-Log "Version name: $ProfileName"

        $modFileName = Split-Path $ModJarUrl -Leaf
        if ([string]::IsNullOrWhiteSpace($modFileName) -or $modFileName -notlike "*.jar") { $modFileName = "ibeeditor-latest.jar" }
        $downloadedMod = Join-Path $downloadDir $modFileName

        Download-File $ModJarUrl $downloadedMod "Mod jar"
        Copy-Item -Force $downloadedMod (Join-Path $modsDir $modFileName)
        Add-Log "Mod installed: $(Join-Path $modsDir $modFileName)"

        $packInstalled = Install-NeoForgePack $minecraftDir $downloadDir

        if (-not $packInstalled) {
            if ($RequireNeoForgePack) {
                throw "NeoForgePackUrl is empty. Set NeoForgePackUrl to your GitHub ZIP link and rebuild the EXE. Installer will not run NeoForge installer because RequireNeoForgePack is enabled."
            }

            $java = Get-Command java -ErrorAction SilentlyContinue
            if ($null -eq $java) { throw "Java not found in PATH. Install Java 21 first." }

            if (!(Test-Path $neoInstallerPath)) {
                Download-File $NeoForgeInstallerUrl $neoInstallerPath "NeoForge installer"
            } else {
                Add-Log "NeoForge installer already exists"
            }

            Add-Log "Installing NeoForge. This can take some time."
            Set-Progress -1 "Installing NeoForge"
            $process = Start-Process -FilePath "java" -ArgumentList @("-jar", $neoInstallerPath, "--install-client", $minecraftDir) -Wait -PassThru -NoNewWindow
            if ($process.ExitCode -ne 0) { throw "NeoForge installer failed. Exit code: $($process.ExitCode)" }
            Add-Log "NeoForge installed"

            Create-Ite-VersionProfile $minecraftDir
        }

        Set-Progress 100 "Done"
        [System.Windows.Forms.MessageBox]::Show(
            "Done!`n`nOpen TLauncher and select version: $ProfileName`nThen press Play.",
            "ITE Installer",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        ) | Out-Null
    } catch {
        Add-Log "ERROR: $($_.Exception.Message)"
        [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, "Install error", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
    } finally {
        Set-Busy $false
    }
}

# UI
$form = New-Object System.Windows.Forms.Form
$form.Text = "ITE Installer"
$form.StartPosition = "CenterScreen"
$form.Size = New-Object System.Drawing.Size(680, 480)
$form.MinimumSize = New-Object System.Drawing.Size(640, 450)
$form.BackColor = [System.Drawing.Color]::FromArgb(15, 20, 28)
$form.ForeColor = [System.Drawing.Color]::White
$form.Font = New-Object System.Drawing.Font("Segoe UI", 9)

$title = New-Object System.Windows.Forms.Label
$title.Text = "ITE Installer"
$title.Font = New-Object System.Drawing.Font("Segoe UI", 18, [System.Drawing.FontStyle]::Bold)
$title.AutoSize = $true
$title.Location = New-Object System.Drawing.Point(22, 18)
$form.Controls.Add($title)

$subtitle = New-Object System.Windows.Forms.Label
$subtitle.Text = "Installs mod from GitHub and creates version: $ProfileName"
$subtitle.AutoSize = $true
$subtitle.ForeColor = [System.Drawing.Color]::FromArgb(170, 180, 195)
$subtitle.Location = New-Object System.Drawing.Point(25, 56)
$form.Controls.Add($subtitle)

$mcLabel = New-Object System.Windows.Forms.Label
$mcLabel.Text = ".minecraft folder"
$mcLabel.AutoSize = $true
$mcLabel.Location = New-Object System.Drawing.Point(25, 102)
$form.Controls.Add($mcLabel)

$minecraftDirBox = New-Object System.Windows.Forms.TextBox
$minecraftDirBox.Location = New-Object System.Drawing.Point(155, 98)
$minecraftDirBox.Size = New-Object System.Drawing.Size(395, 24)
$minecraftDirBox.Text = $DefaultMinecraftDir
$form.Controls.Add($minecraftDirBox)

$mcBrowse = New-Object System.Windows.Forms.Button
$mcBrowse.Text = "Browse"
$mcBrowse.Location = New-Object System.Drawing.Point(560, 97)
$mcBrowse.Size = New-Object System.Drawing.Size(75, 26)
$mcBrowse.Add_Click({
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description = "Choose .minecraft folder"
    $dialog.SelectedPath = $minecraftDirBox.Text
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { $minecraftDirBox.Text = $dialog.SelectedPath }
})
$form.Controls.Add($mcBrowse)

$versionBox = New-Object System.Windows.Forms.Label
$versionBox.Text = "Minecraft $MinecraftVersion | NeoForge $NeoForgeVersion | Profile $ProfileName"
$versionBox.AutoSize = $true
$versionBox.ForeColor = [System.Drawing.Color]::FromArgb(120, 220, 255)
$versionBox.Location = New-Object System.Drawing.Point(155, 130)
$form.Controls.Add($versionBox)

$installButton = New-Object System.Windows.Forms.Button
$installButton.Text = "Install"
$installButton.Font = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
$installButton.Location = New-Object System.Drawing.Point(155, 170)
$installButton.Size = New-Object System.Drawing.Size(130, 36)
$installButton.Add_Click({ Install-Now })
$form.Controls.Add($installButton)

$openMcButton = New-Object System.Windows.Forms.Button
$openMcButton.Text = "Open .minecraft"
$openMcButton.Location = New-Object System.Drawing.Point(295, 170)
$openMcButton.Size = New-Object System.Drawing.Size(140, 36)
$openMcButton.Add_Click({
    Ensure-Dir $minecraftDirBox.Text
    Start-Process explorer.exe $minecraftDirBox.Text
})
$form.Controls.Add($openMcButton)

$openModsButton = New-Object System.Windows.Forms.Button
$openModsButton.Text = "Open mods"
$openModsButton.Location = New-Object System.Drawing.Point(445, 170)
$openModsButton.Size = New-Object System.Drawing.Size(110, 36)
$openModsButton.Add_Click({
    $mods = Join-Path ($minecraftDirBox.Text.Trim('"')) "mods"
    Ensure-Dir $mods
    Start-Process explorer.exe $mods
})
$form.Controls.Add($openModsButton)

$statusLabel = New-Object System.Windows.Forms.Label
$statusLabel.Text = "Ready"
$statusLabel.AutoSize = $true
$statusLabel.ForeColor = [System.Drawing.Color]::FromArgb(170, 180, 195)
$statusLabel.Location = New-Object System.Drawing.Point(25, 230)
$form.Controls.Add($statusLabel)

$progress = New-Object System.Windows.Forms.ProgressBar
$progress.Location = New-Object System.Drawing.Point(25, 255)
$progress.Size = New-Object System.Drawing.Size(610, 18)
$progress.Style = 'Continuous'
$form.Controls.Add($progress)

$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Location = New-Object System.Drawing.Point(25, 290)
$logBox.Size = New-Object System.Drawing.Size(610, 120)
$logBox.Multiline = $true
$logBox.ScrollBars = "Vertical"
$logBox.ReadOnly = $true
$logBox.BackColor = [System.Drawing.Color]::FromArgb(8, 12, 18)
$logBox.ForeColor = [System.Drawing.Color]::FromArgb(220, 230, 240)
$form.Controls.Add($logBox)

Add-Log "Ready"
Add-Log "Edit ModJarUrl in this file before building EXE."
Add-Log "Required: set NeoForgePackUrl to your GitHub ZIP link before building EXE."
Add-Log "Profile name will be: $ProfileName"

[void]$form.ShowDialog()
