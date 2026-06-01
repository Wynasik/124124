# Universal ITE / IBE Editor mod installer
# Installs only the mod jar into selected Minecraft folders.
# User must install/select NeoForge 1.21.4 in their launcher manually.
# ASCII-only for Windows PowerShell 5 compatibility.

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
[System.Windows.Forms.Application]::EnableVisualStyles()

# ===================== CONFIG =====================
$MinecraftVersion = "1.21.4"
$LoaderName = "NeoForge"

# Put direct GitHub Release link to your built mod jar here.
# Example: https://github.com/USER/REPO/releases/download/v0.1.0/ibeeditor-0.1.0.jar
$ModJarUrl = "PASTE_MOD_JAR_URL_HERE"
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

function Set-Busy($busy) {
    $enabled = -not $busy
    $installButton.Enabled = $enabled
    $openModsButton.Enabled = $enabled
    $browseButton.Enabled = $enabled
    $scanButton.Enabled = $enabled
    $selectAllButton.Enabled = $enabled
    $clearButton.Enabled = $enabled
    if (-not $busy) { Set-Progress 0 "Ready" }
    [System.Windows.Forms.Application]::DoEvents()
}

function Ensure-Dir($path) {
    if (!(Test-Path $path)) { New-Item -ItemType Directory -Force -Path $path | Out-Null }
}

function Add-FolderToList($path, $checked) {
    if ([string]::IsNullOrWhiteSpace($path)) { return }
    $full = [System.IO.Path]::GetFullPath($path.Trim('"'))

    for ($i = 0; $i -lt $folderList.Items.Count; $i++) {
        if ([string]::Equals([string]$folderList.Items[$i], $full, [System.StringComparison]::OrdinalIgnoreCase)) {
            if ($checked) { $folderList.SetItemChecked($i, $true) }
            return
        }
    }

    [void]$folderList.Items.Add($full, $checked)
}

function Looks-LikeMinecraftFolder($path) {
    if ([string]::IsNullOrWhiteSpace($path) -or !(Test-Path $path)) { return $false }
    $name = Split-Path $path -Leaf
    if ($name -eq ".minecraft") { return $true }
    if (Test-Path (Join-Path $path "versions")) { return $true }
    if (Test-Path (Join-Path $path "mods")) { return $true }
    if (Test-Path (Join-Path $path "launcher_profiles.json")) { return $true }
    return $false
}

function Scan-Root($root, $maxDepth) {
    $result = New-Object System.Collections.Generic.List[string]
    if ([string]::IsNullOrWhiteSpace($root) -or !(Test-Path $root)) { return $result }

    $queue = New-Object System.Collections.Generic.Queue[object]
    $queue.Enqueue([PSCustomObject]@{ Path = $root; Depth = 0 })

    while ($queue.Count -gt 0) {
        $item = $queue.Dequeue()
        $path = [string]$item.Path
        $depth = [int]$item.Depth

        if (Looks-LikeMinecraftFolder $path) {
            $result.Add($path)
            # Do not go deeper inside found game folders.
            continue
        }

        if ($depth -ge $maxDepth) { continue }

        try {
            Get-ChildItem -Path $path -Directory -ErrorAction SilentlyContinue | ForEach-Object {
                # Skip huge/system-ish dirs.
                if ($_.Name -in @("node_modules", ".git", "Windows", "Program Files", "Program Files (x86)")) { return }
                $queue.Enqueue([PSCustomObject]@{ Path = $_.FullName; Depth = $depth + 1 })
            }
        } catch {}
    }

    return $result
}

function Scan-Folders {
    try {
        Set-Busy $true
        Add-Log "Scanning for Minecraft folders..."
        Set-Progress -1 "Scanning folders"

        $found = New-Object System.Collections.Generic.HashSet[string]([System.StringComparer]::OrdinalIgnoreCase)

        # Always include the default .minecraft, even if it does not exist yet.
        [void]$found.Add($DefaultMinecraftDir)

        $roots = New-Object System.Collections.Generic.List[string]
        if ($env:APPDATA) { $roots.Add($env:APPDATA) }
        if ($env:LOCALAPPDATA) { $roots.Add($env:LOCALAPPDATA) }
        if ($env:USERPROFILE) {
            $roots.Add((Join-Path $env:USERPROFILE "Desktop"))
            $roots.Add((Join-Path $env:USERPROFILE "Documents"))
            $roots.Add((Join-Path $env:USERPROFILE "Downloads"))
            $roots.Add((Join-Path $env:USERPROFILE "Games"))
        }

        foreach ($root in $roots) {
            if (!(Test-Path $root)) { continue }
            Add-Log "Scan root: $root"
            $items = Scan-Root $root 4
            foreach ($item in $items) { [void]$found.Add($item) }
        }

        $folderList.Items.Clear()
        foreach ($path in ($found | Sort-Object)) {
            Add-FolderToList $path $true
        }

        Add-Log "Found folders: $($folderList.Items.Count)"
        Set-Progress 100 "Scan complete"
    } catch {
        Add-Log "Scan error: $($_.Exception.Message)"
        [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, "Scan error", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
    } finally {
        Set-Busy $false
    }
}

function Download-File($url, $outFile, $label) {
    Add-Log "Downloading $label"
    Add-Log $url

    $request = [System.Net.HttpWebRequest]::Create($url)
    $request.UserAgent = "ITEUniversalInstaller"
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

function Install-Now {
    try {
        Set-Busy $true

        if ($ModJarUrl -eq "PASTE_MOD_JAR_URL_HERE" -or [string]::IsNullOrWhiteSpace($ModJarUrl)) {
            throw "Installer is not configured. Set ModJarUrl inside UniversalModInstaller.ps1 before building EXE."
        }

        if ($folderList.CheckedItems.Count -eq 0) {
            throw "No Minecraft folders selected. Click Scan or Add folder and select at least one folder."
        }

        $downloadDir = Join-Path $env:TEMP "ite-universal-mod-installer"
        Ensure-Dir $downloadDir

        $modFileName = Split-Path $ModJarUrl -Leaf
        if ([string]::IsNullOrWhiteSpace($modFileName) -or $modFileName -notlike "*.jar") {
            $modFileName = "ite-editor-latest.jar"
        }

        $downloadedMod = Join-Path $downloadDir $modFileName
        Download-File $ModJarUrl $downloadedMod "Mod jar"

        $total = $folderList.CheckedItems.Count
        $done = 0

        foreach ($folder in $folderList.CheckedItems) {
            $minecraftDir = [string]$folder
            $modsDir = Join-Path $minecraftDir "mods"
            Ensure-Dir $minecraftDir
            Ensure-Dir $modsDir

            $done++
            Set-Progress ([int](($done * 100) / $total)) "Installing to folder $done of $total"
            Add-Log "Installing to: $minecraftDir"

            # Remove older IBE/ITE jars to avoid duplicate mod ids.
            Get-ChildItem -Path $modsDir -Filter "*.jar" -ErrorAction SilentlyContinue |
                Where-Object { $_.Name.ToLower().Contains("ibe") -or $_.Name.ToLower().Contains("ite") } |
                Remove-Item -Force -ErrorAction SilentlyContinue

            Copy-Item -Force $downloadedMod (Join-Path $modsDir $modFileName)
            Add-Log "Installed: $(Join-Path $modsDir $modFileName)"
        }

        Set-Progress 100 "Done"
        [System.Windows.Forms.MessageBox]::Show(
            "Done!`n`nInstalled to $total folder(s).`nOpen your launcher and select $LoaderName $MinecraftVersion.",
            "ITE Mod Installer",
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
$form.Text = "ITE Mod Installer"
$form.StartPosition = "CenterScreen"
$form.Size = New-Object System.Drawing.Size(760, 590)
$form.MinimumSize = New-Object System.Drawing.Size(720, 550)
$form.BackColor = [System.Drawing.Color]::FromArgb(15, 20, 28)
$form.ForeColor = [System.Drawing.Color]::White
$form.Font = New-Object System.Drawing.Font("Segoe UI", 9)

$title = New-Object System.Windows.Forms.Label
$title.Text = "ITE / IBE Editor Mod Installer"
$title.Font = New-Object System.Drawing.Font("Segoe UI", 17, [System.Drawing.FontStyle]::Bold)
$title.AutoSize = $true
$title.Location = New-Object System.Drawing.Point(22, 18)
$form.Controls.Add($title)

$subtitle = New-Object System.Windows.Forms.Label
$subtitle.Text = "Scans Minecraft folders and installs the mod to selected mods folders."
$subtitle.AutoSize = $true
$subtitle.ForeColor = [System.Drawing.Color]::FromArgb(170, 180, 195)
$subtitle.Location = New-Object System.Drawing.Point(25, 54)
$form.Controls.Add($subtitle)

$info = New-Object System.Windows.Forms.Label
$info.Text = "Install/select NeoForge 1.21.4 in your launcher manually. This installer only copies the mod."
$info.AutoSize = $true
$info.ForeColor = [System.Drawing.Color]::FromArgb(255, 220, 130)
$info.Location = New-Object System.Drawing.Point(25, 82)
$form.Controls.Add($info)

$listLabel = New-Object System.Windows.Forms.Label
$listLabel.Text = "Minecraft folders"
$listLabel.AutoSize = $true
$listLabel.Location = New-Object System.Drawing.Point(25, 118)
$form.Controls.Add($listLabel)

$folderList = New-Object System.Windows.Forms.CheckedListBox
$folderList.Location = New-Object System.Drawing.Point(25, 142)
$folderList.Size = New-Object System.Drawing.Size(705, 125)
$folderList.CheckOnClick = $true
$folderList.BackColor = [System.Drawing.Color]::FromArgb(8, 12, 18)
$folderList.ForeColor = [System.Drawing.Color]::FromArgb(220, 230, 240)
$form.Controls.Add($folderList)

$scanButton = New-Object System.Windows.Forms.Button
$scanButton.Text = "Scan folders"
$scanButton.Location = New-Object System.Drawing.Point(25, 276)
$scanButton.Size = New-Object System.Drawing.Size(110, 30)
$scanButton.Add_Click({ Scan-Folders })
$form.Controls.Add($scanButton)

$browseButton = New-Object System.Windows.Forms.Button
$browseButton.Text = "Add folder"
$browseButton.Location = New-Object System.Drawing.Point(145, 276)
$browseButton.Size = New-Object System.Drawing.Size(100, 30)
$browseButton.Add_Click({
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description = "Choose Minecraft game folder"
    $dialog.SelectedPath = $DefaultMinecraftDir
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { Add-FolderToList $dialog.SelectedPath $true }
})
$form.Controls.Add($browseButton)

$selectAllButton = New-Object System.Windows.Forms.Button
$selectAllButton.Text = "Select all"
$selectAllButton.Location = New-Object System.Drawing.Point(255, 276)
$selectAllButton.Size = New-Object System.Drawing.Size(90, 30)
$selectAllButton.Add_Click({ for ($i = 0; $i -lt $folderList.Items.Count; $i++) { $folderList.SetItemChecked($i, $true) } })
$form.Controls.Add($selectAllButton)

$clearButton = New-Object System.Windows.Forms.Button
$clearButton.Text = "Clear"
$clearButton.Location = New-Object System.Drawing.Point(355, 276)
$clearButton.Size = New-Object System.Drawing.Size(80, 30)
$clearButton.Add_Click({ $folderList.Items.Clear() })
$form.Controls.Add($clearButton)

$installButton = New-Object System.Windows.Forms.Button
$installButton.Text = "Install mod"
$installButton.Font = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
$installButton.Location = New-Object System.Drawing.Point(455, 273)
$installButton.Size = New-Object System.Drawing.Size(130, 36)
$installButton.Add_Click({ Install-Now })
$form.Controls.Add($installButton)

$openModsButton = New-Object System.Windows.Forms.Button
$openModsButton.Text = "Open selected mods"
$openModsButton.Location = New-Object System.Drawing.Point(595, 273)
$openModsButton.Size = New-Object System.Drawing.Size(135, 36)
$openModsButton.Add_Click({
    if ($folderList.CheckedItems.Count -gt 0) {
        $mods = Join-Path ([string]$folderList.CheckedItems[0]) "mods"
        Ensure-Dir $mods
        Start-Process explorer.exe $mods
    } else {
        [System.Windows.Forms.MessageBox]::Show("Select a folder first.", "Open mods", "OK", "Warning") | Out-Null
    }
})
$form.Controls.Add($openModsButton)

$statusLabel = New-Object System.Windows.Forms.Label
$statusLabel.Text = "Ready"
$statusLabel.AutoSize = $true
$statusLabel.ForeColor = [System.Drawing.Color]::FromArgb(170, 180, 195)
$statusLabel.Location = New-Object System.Drawing.Point(25, 326)
$form.Controls.Add($statusLabel)

$progress = New-Object System.Windows.Forms.ProgressBar
$progress.Location = New-Object System.Drawing.Point(25, 350)
$progress.Size = New-Object System.Drawing.Size(705, 18)
$progress.Style = 'Continuous'
$form.Controls.Add($progress)

$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Location = New-Object System.Drawing.Point(25, 380)
$logBox.Size = New-Object System.Drawing.Size(705, 130)
$logBox.Multiline = $true
$logBox.ScrollBars = "Vertical"
$logBox.ReadOnly = $true
$logBox.BackColor = [System.Drawing.Color]::FromArgb(8, 12, 18)
$logBox.ForeColor = [System.Drawing.Color]::FromArgb(220, 230, 240)
$form.Controls.Add($logBox)

Add-Log "Ready"
Add-Log "Configure ModJarUrl before building EXE."
Add-Log "User must run NeoForge $MinecraftVersion in their launcher."
Add-FolderToList $DefaultMinecraftDir $true

[void]$form.ShowDialog()
