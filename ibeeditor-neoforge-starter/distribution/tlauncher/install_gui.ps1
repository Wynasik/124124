# IBE Editor GUI installer for Windows / TLauncher
# ASCII-only script for Windows PowerShell 5 compatibility.

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = "Stop"
[System.Windows.Forms.Application]::EnableVisualStyles()

$MinecraftVersion = "1.21.4"
$NeoForgeVersion = "21.4.156"
$DefaultMinecraftDir = Join-Path $env:APPDATA ".minecraft"
$InstallerCacheDirName = "_ibeeditor_neoforge_installer"
$InstallerJarName = "neoforge-$NeoForgeVersion-installer.jar"
$InstallerUrl = "https://maven.neoforged.net/releases/net/neoforged/neoforge/$NeoForgeVersion/neoforge-$NeoForgeVersion-installer.jar"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$BundledModsDir = Join-Path $ScriptDir "mods"

function Find-ModJar {
    $jar = Get-ChildItem -Path $BundledModsDir -Filter "*.jar" -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notlike "*-sources.jar" -and $_.Name -notlike "*-javadoc.jar" -and $_.Name -notlike "neoforge-*-installer.jar" } |
        Select-Object -First 1
    if ($null -ne $jar) { return $jar.FullName }

    $jar = Get-ChildItem -Path $ScriptDir -Filter "*.jar" -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notlike "*-sources.jar" -and $_.Name -notlike "*-javadoc.jar" -and $_.Name -notlike "neoforge-*-installer.jar" } |
        Select-Object -First 1
    if ($null -ne $jar) { return $jar.FullName }

    return ""
}

function Find-TLauncher {
    $candidates = New-Object System.Collections.Generic.List[string]

    if ($DefaultMinecraftDir) { $candidates.Add((Join-Path $DefaultMinecraftDir "TLauncher.exe")) }
    if ($env:APPDATA) { $candidates.Add((Join-Path $env:APPDATA ".tlauncher\TLauncher.exe")) }
    if ($env:LOCALAPPDATA) { $candidates.Add((Join-Path $env:LOCALAPPDATA "Programs\TLauncher\TLauncher.exe")) }
    if ($env:ProgramFiles) { $candidates.Add((Join-Path $env:ProgramFiles "TLauncher\TLauncher.exe")) }
    if (${env:ProgramFiles(x86)}) { $candidates.Add((Join-Path ${env:ProgramFiles(x86)} "TLauncher\TLauncher.exe")) }
    if ($env:USERPROFILE) { $candidates.Add((Join-Path $env:USERPROFILE "Desktop\TLauncher.exe")) }

    foreach ($candidate in $candidates) {
        if (![string]::IsNullOrWhiteSpace($candidate) -and (Test-Path $candidate)) { return $candidate }
    }
    return ""
}

function Add-Log($text) {
    $time = Get-Date -Format "HH:mm:ss"
    $logBox.AppendText("[$time] $text`r`n")
    $logBox.SelectionStart = $logBox.Text.Length
    $logBox.ScrollToCaret()
    [System.Windows.Forms.Application]::DoEvents()
}

function Set-Busy($busy) {
    $installButton.Enabled = -not $busy
    $openModsButton.Enabled = -not $busy
    $launchButton.Enabled = -not $busy
    if ($busy) {
        $progress.Style = 'Marquee'
    } else {
        $progress.Style = 'Blocks'
        $progress.Value = 0
    }
    [System.Windows.Forms.Application]::DoEvents()
}

function Create-Shortcut($targetPath) {
    if ([string]::IsNullOrWhiteSpace($targetPath) -or !(Test-Path $targetPath)) {
        Add-Log "TLauncher.exe not found. Shortcut skipped."
        return
    }

    $desktop = [Environment]::GetFolderPath("Desktop")
    $shortcutPath = Join-Path $desktop "IBE Editor TLauncher.lnk"
    $wsh = New-Object -ComObject WScript.Shell
    $shortcut = $wsh.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = $targetPath
    $shortcut.WorkingDirectory = Split-Path -Parent $targetPath
    $shortcut.IconLocation = $targetPath
    $shortcut.Save()
    Add-Log "Shortcut created: $shortcutPath"
}

function Install-Now {
    try {
        Set-Busy $true

        $minecraftDir = $minecraftDirBox.Text.Trim('"')
        $modJar = $modJarBox.Text.Trim('"')
        $tlauncher = $tlauncherBox.Text.Trim('"')
        $modsDir = Join-Path $minecraftDir "mods"

        if ([string]::IsNullOrWhiteSpace($minecraftDir)) { throw "Minecraft folder is empty." }
        if (!(Test-Path $minecraftDir)) { New-Item -ItemType Directory -Force -Path $minecraftDir | Out-Null }
        if (!(Test-Path $modsDir)) { New-Item -ItemType Directory -Force -Path $modsDir | Out-Null }

        if ([string]::IsNullOrWhiteSpace($modJar) -or !(Test-Path $modJar)) {
            throw "Mod jar not found. Use Browse near Mod jar or put your jar into the mods folder next to installer."
        }

        Add-Log "Minecraft folder: $minecraftDir"
        Add-Log "Mods folder: $modsDir"
        Add-Log "Mod jar: $modJar"

        Add-Log "Copying mod jar..."
        Copy-Item -Force $modJar (Join-Path $modsDir (Split-Path -Leaf $modJar))
        Add-Log "Mod copied."

        if ($installNeoCheck.Checked) {
            $java = Get-Command java -ErrorAction SilentlyContinue
            if ($null -eq $java) {
                Add-Log "Java not found in PATH. NeoForge install skipped. Install Java 21 or install NeoForge in TLauncher manually."
            } else {
                $versionsDir = Join-Path $minecraftDir "versions"
                if (!(Test-Path $versionsDir)) { New-Item -ItemType Directory -Force -Path $versionsDir | Out-Null }

                # Keep the NeoForge installer inside .minecraft\versions, because TLauncher users expect
                # version-related files to be there. The installer itself will create the real NeoForge
                # version folder/json in .minecraft\versions and libraries in .minecraft\libraries.
                $installerCacheDir = Join-Path $versionsDir $InstallerCacheDirName
                $installerJar = Join-Path $installerCacheDir $InstallerJarName
                if (!(Test-Path $installerCacheDir)) { New-Item -ItemType Directory -Force -Path $installerCacheDir | Out-Null }

                if (!(Test-Path $installerJar)) {
                    Add-Log "Downloading NeoForge $NeoForgeVersion to versions folder..."
                    Invoke-WebRequest -Uri $InstallerUrl -OutFile $installerJar
                } else {
                    Add-Log "NeoForge installer already exists in versions folder."
                }

                Add-Log "Installing NeoForge into .minecraft\versions..."
                $process = Start-Process -FilePath "java" -ArgumentList @("-jar", $installerJar, "--install-client", $minecraftDir) -Wait -PassThru -NoNewWindow
                if ($process.ExitCode -eq 0) {
                    Add-Log "NeoForge installer finished. Checking versions folder..."
                    $foundVersion = Get-ChildItem -Path $versionsDir -Directory -ErrorAction SilentlyContinue |
                        Where-Object { $_.Name -like "*neoforge*" -or $_.Name -like "*$NeoForgeVersion*" } |
                        Select-Object -First 1
                    if ($null -ne $foundVersion) {
                        Add-Log "NeoForge version folder found: $($foundVersion.FullName)"
                    } else {
                        Add-Log "Installer finished, but NeoForge folder was not detected. Check .minecraft\versions manually or install NeoForge in TLauncher."
                    }
                } else {
                    Add-Log "NeoForge installer exit code: $($process.ExitCode). You can install NeoForge $MinecraftVersion manually in TLauncher."
                }
            }
        } else {
            Add-Log "NeoForge install skipped. Select/install NeoForge $MinecraftVersion in TLauncher manually."
        }

        if ($shortcutCheck.Checked) {
            Create-Shortcut $tlauncher
        }

        [System.Windows.Forms.MessageBox]::Show(
            "Done!`n`nOpen TLauncher, select NeoForge $MinecraftVersion and press Play.",
            "IBE Editor installer",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        ) | Out-Null
        Add-Log "Done."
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

# Form
$form = New-Object System.Windows.Forms.Form
$form.Text = "IBE Editor Installer"
$form.StartPosition = "CenterScreen"
$form.Size = New-Object System.Drawing.Size(720, 520)
$form.MinimumSize = New-Object System.Drawing.Size(680, 500)
$form.BackColor = [System.Drawing.Color]::FromArgb(18, 24, 34)
$form.ForeColor = [System.Drawing.Color]::White
$form.Font = New-Object System.Drawing.Font("Segoe UI", 9)

$title = New-Object System.Windows.Forms.Label
$title.Text = "IBE Editor installer for TLauncher / NeoForge $MinecraftVersion"
$title.Font = New-Object System.Drawing.Font("Segoe UI", 13, [System.Drawing.FontStyle]::Bold)
$title.AutoSize = $true
$title.Location = New-Object System.Drawing.Point(18, 16)
$form.Controls.Add($title)

$subtitle = New-Object System.Windows.Forms.Label
$subtitle.Text = "Choose paths and click Install. No Y/N questions."
$subtitle.AutoSize = $true
$subtitle.ForeColor = [System.Drawing.Color]::FromArgb(170, 180, 195)
$subtitle.Location = New-Object System.Drawing.Point(20, 46)
$form.Controls.Add($subtitle)

# Minecraft dir
$mcLabel = New-Object System.Windows.Forms.Label
$mcLabel.Text = ".minecraft folder:"
$mcLabel.AutoSize = $true
$mcLabel.Location = New-Object System.Drawing.Point(20, 82)
$form.Controls.Add($mcLabel)

$minecraftDirBox = New-Object System.Windows.Forms.TextBox
$minecraftDirBox.Location = New-Object System.Drawing.Point(150, 78)
$minecraftDirBox.Size = New-Object System.Drawing.Size(450, 24)
$minecraftDirBox.Text = $DefaultMinecraftDir
$form.Controls.Add($minecraftDirBox)

$mcBrowse = New-Object System.Windows.Forms.Button
$mcBrowse.Text = "Browse"
$mcBrowse.Location = New-Object System.Drawing.Point(610, 77)
$mcBrowse.Size = New-Object System.Drawing.Size(75, 26)
$mcBrowse.Add_Click({
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description = "Choose .minecraft folder"
    $dialog.SelectedPath = $minecraftDirBox.Text
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { $minecraftDirBox.Text = $dialog.SelectedPath }
})
$form.Controls.Add($mcBrowse)

# Mod jar
$jarLabel = New-Object System.Windows.Forms.Label
$jarLabel.Text = "Mod jar:"
$jarLabel.AutoSize = $true
$jarLabel.Location = New-Object System.Drawing.Point(20, 118)
$form.Controls.Add($jarLabel)

$modJarBox = New-Object System.Windows.Forms.TextBox
$modJarBox.Location = New-Object System.Drawing.Point(150, 114)
$modJarBox.Size = New-Object System.Drawing.Size(450, 24)
$modJarBox.Text = Find-ModJar
$form.Controls.Add($modJarBox)

$jarBrowse = New-Object System.Windows.Forms.Button
$jarBrowse.Text = "Browse"
$jarBrowse.Location = New-Object System.Drawing.Point(610, 113)
$jarBrowse.Size = New-Object System.Drawing.Size(75, 26)
$jarBrowse.Add_Click({
    $dialog = New-Object System.Windows.Forms.OpenFileDialog
    $dialog.Title = "Choose mod jar"
    $dialog.Filter = "Jar files (*.jar)|*.jar|All files (*.*)|*.*"
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { $modJarBox.Text = $dialog.FileName }
})
$form.Controls.Add($jarBrowse)

# TLauncher path
$tlLabel = New-Object System.Windows.Forms.Label
$tlLabel.Text = "TLauncher.exe:"
$tlLabel.AutoSize = $true
$tlLabel.Location = New-Object System.Drawing.Point(20, 154)
$form.Controls.Add($tlLabel)

$tlauncherBox = New-Object System.Windows.Forms.TextBox
$tlauncherBox.Location = New-Object System.Drawing.Point(150, 150)
$tlauncherBox.Size = New-Object System.Drawing.Size(450, 24)
$tlauncherBox.Text = Find-TLauncher
$form.Controls.Add($tlauncherBox)

$tlBrowse = New-Object System.Windows.Forms.Button
$tlBrowse.Text = "Browse"
$tlBrowse.Location = New-Object System.Drawing.Point(610, 149)
$tlBrowse.Size = New-Object System.Drawing.Size(75, 26)
$tlBrowse.Add_Click({
    $dialog = New-Object System.Windows.Forms.OpenFileDialog
    $dialog.Title = "Choose TLauncher.exe"
    $dialog.Filter = "Executable (*.exe)|*.exe|All files (*.*)|*.*"
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { $tlauncherBox.Text = $dialog.FileName }
})
$form.Controls.Add($tlBrowse)

$installNeoCheck = New-Object System.Windows.Forms.CheckBox
$installNeoCheck.Text = "Install NeoForge $MinecraftVersion ($NeoForgeVersion)"
$installNeoCheck.Checked = $true
$installNeoCheck.AutoSize = $true
$installNeoCheck.Location = New-Object System.Drawing.Point(150, 188)
$installNeoCheck.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($installNeoCheck)

$shortcutCheck = New-Object System.Windows.Forms.CheckBox
$shortcutCheck.Text = "Create desktop shortcut"
$shortcutCheck.Checked = $true
$shortcutCheck.AutoSize = $true
$shortcutCheck.Location = New-Object System.Drawing.Point(150, 214)
$shortcutCheck.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($shortcutCheck)

$installButton = New-Object System.Windows.Forms.Button
$installButton.Text = "Install"
$installButton.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$installButton.Location = New-Object System.Drawing.Point(150, 250)
$installButton.Size = New-Object System.Drawing.Size(140, 34)
$installButton.Add_Click({ Install-Now })
$form.Controls.Add($installButton)

$openModsButton = New-Object System.Windows.Forms.Button
$openModsButton.Text = "Open mods"
$openModsButton.Location = New-Object System.Drawing.Point(300, 250)
$openModsButton.Size = New-Object System.Drawing.Size(120, 34)
$openModsButton.Add_Click({
    $mods = Join-Path ($minecraftDirBox.Text.Trim('"')) "mods"
    if (!(Test-Path $mods)) { New-Item -ItemType Directory -Force -Path $mods | Out-Null }
    Start-Process explorer.exe $mods
})
$form.Controls.Add($openModsButton)

$launchButton = New-Object System.Windows.Forms.Button
$launchButton.Text = "Open TLauncher"
$launchButton.Location = New-Object System.Drawing.Point(430, 250)
$launchButton.Size = New-Object System.Drawing.Size(150, 34)
$launchButton.Add_Click({
    $tl = $tlauncherBox.Text.Trim('"')
    if (![string]::IsNullOrWhiteSpace($tl) -and (Test-Path $tl)) { Start-Process $tl }
    else { [System.Windows.Forms.MessageBox]::Show("Select TLauncher.exe path first.", "TLauncher", "OK", "Warning") | Out-Null }
})
$form.Controls.Add($launchButton)

$progress = New-Object System.Windows.Forms.ProgressBar
$progress.Location = New-Object System.Drawing.Point(20, 300)
$progress.Size = New-Object System.Drawing.Size(665, 18)
$progress.Style = 'Blocks'
$form.Controls.Add($progress)

$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Location = New-Object System.Drawing.Point(20, 330)
$logBox.Size = New-Object System.Drawing.Size(665, 130)
$logBox.Multiline = $true
$logBox.ScrollBars = "Vertical"
$logBox.ReadOnly = $true
$logBox.BackColor = [System.Drawing.Color]::FromArgb(8, 12, 18)
$logBox.ForeColor = [System.Drawing.Color]::FromArgb(220, 230, 240)
$form.Controls.Add($logBox)

Add-Log "Ready."
if ([string]::IsNullOrWhiteSpace($modJarBox.Text)) { Add-Log "Mod jar was not found automatically. Click Browse near Mod jar." }
if ([string]::IsNullOrWhiteSpace($tlauncherBox.Text)) { Add-Log "TLauncher.exe was not found automatically. You can choose it manually or skip shortcut." }

[void]$form.ShowDialog()
