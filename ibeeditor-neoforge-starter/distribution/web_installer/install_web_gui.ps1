# IBE Editor Web GUI Installer
# Downloads mod from GitHub and NeoForge from official NeoForge Maven.
# ASCII-only for Windows PowerShell 5 compatibility.

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
[System.Windows.Forms.Application]::EnableVisualStyles()

$MinecraftVersion = "1.21.4"
$NeoForgeVersion = "21.4.156"
$DefaultMinecraftDir = Join-Path $env:APPDATA ".minecraft"
$DefaultGitHubRepo = "YOUR_GITHUB_NAME/YOUR_REPO_NAME"
$DefaultDirectUrl = ""
$AssetContains = ".jar"

$NeoForgeInstallerName = "neoforge-$NeoForgeVersion-installer.jar"
$NeoForgeInstallerUrl = "https://maven.neoforged.net/releases/net/neoforged/neoforge/$NeoForgeVersion/$NeoForgeInstallerName"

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
    if ($text -ne $null) { $statusLabel.Text = $text }
    [System.Windows.Forms.Application]::DoEvents()
}

function Set-ControlEnabled($control, $enabled) {
    if ($null -ne $control -and $control -is [System.Windows.Forms.Control]) {
        $control.Enabled = $enabled
    }
}

function Set-Busy($busy) {
    $enabled = -not $busy
    Set-ControlEnabled $installButton $enabled
    Set-ControlEnabled $openModsButton $enabled
    if (-not $busy) { Set-Progress 0 "Ready" }
    [System.Windows.Forms.Application]::DoEvents()
}

function Ensure-Dir($path) {
    if (!(Test-Path $path)) { New-Item -ItemType Directory -Force -Path $path | Out-Null }
}

function Download-File($url, $outFile, $label) {
    Add-Log "Downloading $label..."
    Add-Log $url

    $request = [System.Net.HttpWebRequest]::Create($url)
    $request.UserAgent = "IBEEditorInstaller"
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
                    Set-Progress -1 "${label}: downloading..."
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
    Add-Log "$label downloaded: $outFile"
}

function Get-GitHub-Mod-Url($repo) {
    if ([string]::IsNullOrWhiteSpace($repo) -or $repo -eq "YOUR_GITHUB_NAME/YOUR_REPO_NAME") {
        throw "GitHub repo is empty. Enter it like USERNAME/REPOSITORY or use Direct mod URL."
    }

    $api = "https://api.github.com/repos/$repo/releases/latest"
    Add-Log "Reading GitHub latest release..."
    Add-Log $api

    $release = Invoke-RestMethod -Uri $api -Headers @{ "User-Agent" = "IBEEditorInstaller" }
    if ($null -eq $release.assets -or $release.assets.Count -eq 0) {
        throw "Latest release has no assets. Upload your mod jar to GitHub Release assets."
    }

    $asset = $release.assets |
        Where-Object { $_.name -like "*$AssetContains*" -and $_.name -notlike "*-sources.jar" -and $_.name -notlike "*-javadoc.jar" } |
        Select-Object -First 1

    if ($null -eq $asset) {
        throw "No jar asset found in latest GitHub release."
    }

    Add-Log "GitHub asset: $($asset.name)"
    return $asset.browser_download_url
}

function Install-Now {
    try {
        Set-Busy $true

        $minecraftDir = $minecraftDirBox.Text.Trim('"')
        $modsDir = Join-Path $minecraftDir "mods"
        $versionsDir = Join-Path $minecraftDir "versions"
        $downloadDir = Join-Path $env:TEMP "ibeeditor-web-gui-installer"
        $installerCacheDir = Join-Path $versionsDir "_ibeeditor_neoforge_installer"
        $neoInstallerPath = Join-Path $installerCacheDir $NeoForgeInstallerName

        if ([string]::IsNullOrWhiteSpace($minecraftDir)) { throw "Minecraft folder is empty." }
        Ensure-Dir $minecraftDir
        Ensure-Dir $modsDir
        Ensure-Dir $versionsDir
        Ensure-Dir $downloadDir
        Ensure-Dir $installerCacheDir

        $direct = $directUrlBox.Text.Trim()
        $repo = $repoBox.Text.Trim()

        if (![string]::IsNullOrWhiteSpace($direct)) {
            $modUrl = $direct
        } else {
            $modUrl = Get-GitHub-Mod-Url $repo
        }

        $modFileName = Split-Path $modUrl -Leaf
        if ([string]::IsNullOrWhiteSpace($modFileName) -or $modFileName -notlike "*.jar") { $modFileName = "ibeeditor-latest.jar" }
        $downloadedMod = Join-Path $downloadDir $modFileName

        Download-File $modUrl $downloadedMod "Mod jar"
        Add-Log "Copying mod to mods folder..."
        Copy-Item -Force $downloadedMod (Join-Path $modsDir $modFileName)
        Add-Log "Mod installed: $(Join-Path $modsDir $modFileName)"

        if ($installNeoCheck.Checked) {
            $java = Get-Command java -ErrorAction SilentlyContinue
            if ($null -eq $java) {
                Add-Log "Java not found. NeoForge install skipped. Install Java 21 or install NeoForge manually."
            } else {
                if (!(Test-Path $neoInstallerPath)) {
                    Download-File $NeoForgeInstallerUrl $neoInstallerPath "NeoForge installer"
                } else {
                    Add-Log "NeoForge installer already exists: $neoInstallerPath"
                }

                Add-Log "Running NeoForge installer. This can take some time..."
                Set-Progress -1 "Installing NeoForge..."
                $process = Start-Process -FilePath "java" -ArgumentList @("-jar", $neoInstallerPath, "--install-client", $minecraftDir) -Wait -PassThru -NoNewWindow
                if ($process.ExitCode -eq 0) {
                    Add-Log "NeoForge installer finished."
                } else {
                    Add-Log "NeoForge installer exit code: $($process.ExitCode)."
                }
            }
        } else {
            Add-Log "NeoForge install skipped."
        }

        Set-Progress 100 "Done"
        [System.Windows.Forms.MessageBox]::Show(
            "Done!`n`nOpen TLauncher, select NeoForge $MinecraftVersion and press Play.",
            "IBE Editor Web Installer",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        ) | Out-Null
    } catch {
        Add-Log "ERROR: $($_.Exception.Message)"
        [System.Windows.Forms.MessageBox]::Show(
            $_.Exception.Message,
            "Install error",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error
        ) | Out-Null
    } finally {
        Set-Busy $false
    }
}

# UI
$form = New-Object System.Windows.Forms.Form
$form.Text = "IBE Editor Web Installer"
$form.StartPosition = "CenterScreen"
$form.Size = New-Object System.Drawing.Size(760, 560)
$form.MinimumSize = New-Object System.Drawing.Size(720, 530)
$form.BackColor = [System.Drawing.Color]::FromArgb(18, 24, 34)
$form.ForeColor = [System.Drawing.Color]::White
$form.Font = New-Object System.Drawing.Font("Segoe UI", 9)

$title = New-Object System.Windows.Forms.Label
$title.Text = "IBE Editor Web Installer"
$title.Font = New-Object System.Drawing.Font("Segoe UI", 15, [System.Drawing.FontStyle]::Bold)
$title.AutoSize = $true
$title.Location = New-Object System.Drawing.Point(18, 16)
$form.Controls.Add($title)

$subtitle = New-Object System.Windows.Forms.Label
$subtitle.Text = "Downloads mod from GitHub and NeoForge from official NeoForge Maven."
$subtitle.AutoSize = $true
$subtitle.ForeColor = [System.Drawing.Color]::FromArgb(170, 180, 195)
$subtitle.Location = New-Object System.Drawing.Point(20, 50)
$form.Controls.Add($subtitle)

$mcLabel = New-Object System.Windows.Forms.Label
$mcLabel.Text = ".minecraft folder:"
$mcLabel.AutoSize = $true
$mcLabel.Location = New-Object System.Drawing.Point(20, 86)
$form.Controls.Add($mcLabel)

$minecraftDirBox = New-Object System.Windows.Forms.TextBox
$minecraftDirBox.Location = New-Object System.Drawing.Point(170, 82)
$minecraftDirBox.Size = New-Object System.Drawing.Size(470, 24)
$minecraftDirBox.Text = Join-Path $env:APPDATA ".minecraft"
$form.Controls.Add($minecraftDirBox)

$mcBrowse = New-Object System.Windows.Forms.Button
$mcBrowse.Text = "Browse"
$mcBrowse.Location = New-Object System.Drawing.Point(650, 81)
$mcBrowse.Size = New-Object System.Drawing.Size(75, 26)
$mcBrowse.Add_Click({
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description = "Choose .minecraft folder"
    $dialog.SelectedPath = $minecraftDirBox.Text
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { $minecraftDirBox.Text = $dialog.SelectedPath }
})
$form.Controls.Add($mcBrowse)

$repoLabel = New-Object System.Windows.Forms.Label
$repoLabel.Text = "GitHub repo:"
$repoLabel.AutoSize = $true
$repoLabel.Location = New-Object System.Drawing.Point(20, 122)
$form.Controls.Add($repoLabel)

$repoBox = New-Object System.Windows.Forms.TextBox
$repoBox.Location = New-Object System.Drawing.Point(170, 118)
$repoBox.Size = New-Object System.Drawing.Size(470, 24)
$repoBox.Text = $DefaultGitHubRepo
$form.Controls.Add($repoBox)

$repoHint = New-Object System.Windows.Forms.Label
$repoHint.Text = "Format: USERNAME/REPOSITORY. Latest Release asset must contain mod jar."
$repoHint.AutoSize = $true
$repoHint.ForeColor = [System.Drawing.Color]::FromArgb(150, 160, 175)
$repoHint.Location = New-Object System.Drawing.Point(170, 144)
$form.Controls.Add($repoHint)

$urlLabel = New-Object System.Windows.Forms.Label
$urlLabel.Text = "Direct mod URL:"
$urlLabel.AutoSize = $true
$urlLabel.Location = New-Object System.Drawing.Point(20, 176)
$form.Controls.Add($urlLabel)

$directUrlBox = New-Object System.Windows.Forms.TextBox
$directUrlBox.Location = New-Object System.Drawing.Point(170, 172)
$directUrlBox.Size = New-Object System.Drawing.Size(555, 24)
$directUrlBox.Text = $DefaultDirectUrl
$form.Controls.Add($directUrlBox)

$urlHint = New-Object System.Windows.Forms.Label
$urlHint.Text = "Optional. If filled, GitHub repo field is ignored."
$urlHint.AutoSize = $true
$urlHint.ForeColor = [System.Drawing.Color]::FromArgb(150, 160, 175)
$urlHint.Location = New-Object System.Drawing.Point(170, 198)
$form.Controls.Add($urlHint)

$installNeoCheck = New-Object System.Windows.Forms.CheckBox
$installNeoCheck.Text = "Install NeoForge $MinecraftVersion ($NeoForgeVersion)"
$installNeoCheck.Checked = $true
$installNeoCheck.AutoSize = $true
$installNeoCheck.Location = New-Object System.Drawing.Point(170, 226)
$installNeoCheck.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($installNeoCheck)

$installButton = New-Object System.Windows.Forms.Button
$installButton.Text = "Install"
$installButton.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$installButton.Location = New-Object System.Drawing.Point(170, 260)
$installButton.Size = New-Object System.Drawing.Size(140, 34)
$installButton.Add_Click({ Install-Now })
$form.Controls.Add($installButton)

$openModsButton = New-Object System.Windows.Forms.Button
$openModsButton.Text = "Open mods"
$openModsButton.Location = New-Object System.Drawing.Point(320, 260)
$openModsButton.Size = New-Object System.Drawing.Size(120, 34)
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
$statusLabel.Location = New-Object System.Drawing.Point(20, 312)
$form.Controls.Add($statusLabel)

$progress = New-Object System.Windows.Forms.ProgressBar
$progress.Location = New-Object System.Drawing.Point(20, 335)
$progress.Size = New-Object System.Drawing.Size(705, 18)
$progress.Style = 'Continuous'
$form.Controls.Add($progress)

$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Location = New-Object System.Drawing.Point(20, 365)
$logBox.Size = New-Object System.Drawing.Size(705, 135)
$logBox.Multiline = $true
$logBox.ScrollBars = "Vertical"
$logBox.ReadOnly = $true
$logBox.BackColor = [System.Drawing.Color]::FromArgb(8, 12, 18)
$logBox.ForeColor = [System.Drawing.Color]::FromArgb(220, 230, 240)
$form.Controls.Add($logBox)

Add-Log "Ready."
Add-Log "NeoForge download source: $NeoForgeInstallerUrl"

[void]$form.ShowDialog()
