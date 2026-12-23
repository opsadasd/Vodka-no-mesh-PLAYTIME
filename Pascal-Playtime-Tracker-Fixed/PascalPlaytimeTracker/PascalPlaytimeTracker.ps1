# Pascal Playtime Tracker - standalone Windows tracker
# Monitors Run-Pascal.cmd, its vodka.exe runner, and the game executable.
# It does not edit or wrap the game launcher.

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$script:TargetProcessName = 'game_scarlett_master'
$script:StatePath = Join-Path $PSScriptRoot 'playtime.json'
$script:TotalSeconds = 0.0
$script:LastSessionSeconds = 0.0
$script:LastPlayed = ''
$script:SessionStarted = $null
$script:IsRunning = $false
$script:AllowExit = $false
$script:HideNoticeShown = $false
$script:DetectionSource = ''
$script:DetectionError = ''

function Load-State {
    if (Test-Path -LiteralPath $script:StatePath) {
        try {
            $state = Get-Content -LiteralPath $script:StatePath -Raw | ConvertFrom-Json
            if ($null -ne $state.totalSeconds) { $script:TotalSeconds = [double]$state.totalSeconds }
            if ($null -ne $state.lastSessionSeconds) { $script:LastSessionSeconds = [double]$state.lastSessionSeconds }
            if ($null -ne $state.lastPlayed) { $script:LastPlayed = [string]$state.lastPlayed }
        } catch {
            [System.Windows.Forms.MessageBox]::Show(
                "The playtime data file could not be read. A new total will be started.`n`n$($_.Exception.Message)",
                'Playtime data warning', 'OK', 'Warning'
            ) | Out-Null
        }
    }
}

function Save-State {
    $state = [ordered]@{
        gameProcess = 'Run-Pascal.cmd / vodka.exe / game_scarlett_master.exe'
        totalSeconds = [math]::Round($script:TotalSeconds, 2)
        lastSessionSeconds = [math]::Round($script:LastSessionSeconds, 2)
        lastPlayed = $script:LastPlayed
    }
    $tempPath = $script:StatePath + '.tmp'
    $state | ConvertTo-Json | Set-Content -LiteralPath $tempPath -Encoding UTF8
    Move-Item -LiteralPath $tempPath -Destination $script:StatePath -Force
}

function Format-LongTime([double]$Seconds) {
    $safe = [math]::Max(0, [math]::Floor($Seconds))
    $hours = [math]::Floor($safe / 3600)
    $minutes = [math]::Floor(($safe % 3600) / 60)
    if ($hours -gt 0) { return ("{0} hr {1} min" -f $hours, $minutes) }
    return ("{0} min" -f $minutes)
}

function Format-TotalHours([double]$Seconds) {
    return ('{0:N1}' -f ([math]::Max(0, $Seconds) / 3600))
}

function Get-GameRunning {
    # Run-Pascal.cmd invokes:
    #   vodka.exe run "...\game_scarlett_master.exe" --execute --console series-s
    # Some wrappers keep the target exe as its own process; others keep the
    # game attached to vodka.exe. The cmd.exe parent may also remain alive
    # until the launched program exits. Check all three possibilities.
    $script:DetectionSource = ''
    $script:DetectionError = ''

    try {
        $candidates = @(Get-CimInstance -ClassName Win32_Process `
            -Filter "Name='game_scarlett_master.exe' OR Name='vodka.exe' OR Name='cmd.exe'" `
            -ErrorAction Stop)

        foreach ($process in $candidates) {
            $processName = [string]$process.Name
            $commandLine = [string]$process.CommandLine

            if ($processName -ieq 'game_scarlett_master.exe') {
                $script:DetectionSource = 'game executable'
                return $true
            }

            if (($processName -ieq 'vodka.exe') -and
                ($commandLine -match '(?i)game_scarlett_master\.exe')) {
                $script:DetectionSource = 'vodka.exe launcher'
                return $true
            }

            if (($processName -ieq 'cmd.exe') -and
                ($commandLine -match '(?i)Run-Pascal\.cmd')) {
                $script:DetectionSource = 'Run-Pascal.cmd'
                return $true
            }
        }
    } catch {
        $script:DetectionError = $_.Exception.Message
    }

    # Fallback for systems where CIM process-command-line lookup is blocked.
    try {
        $directGame = @(Get-Process -Name $script:TargetProcessName -ErrorAction SilentlyContinue)
        if ($directGame.Count -gt 0) {
            $script:DetectionSource = 'game executable'
            return $true
        }
    } catch { }

    return $false
}

function Add-UiLabel {
    param(
        [System.Windows.Forms.Control]$Parent,
        [string]$Text,
        [int]$X, [int]$Y, [int]$Width, [int]$Height,
        [float]$FontSize = 10,
        [string]$Color = '#E8ECF4',
        [bool]$Bold = $false
    )
    $style = [System.Drawing.FontStyle]::Regular
    if ($Bold) { $style = [System.Drawing.FontStyle]::Bold }
    $label = New-Object System.Windows.Forms.Label
    $label.Text = $Text
    $label.Location = New-Object System.Drawing.Point($X, $Y)
    $label.Size = New-Object System.Drawing.Size($Width, $Height)
    $label.Font = New-Object System.Drawing.Font('Segoe UI', $FontSize, $style)
    $label.ForeColor = [System.Drawing.ColorTranslator]::FromHtml($Color)
    $label.BackColor = [System.Drawing.Color]::Transparent
    $label.AutoEllipsis = $true
    $Parent.Controls.Add($label)
    return $label
}

Load-State

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Pascal Playtime Tracker'
$form.StartPosition = 'CenterScreen'
$form.ClientSize = New-Object System.Drawing.Size(760, 485)
$form.MinimumSize = New-Object System.Drawing.Size(776, 524)
$form.BackColor = [System.Drawing.Color]::FromArgb(16, 19, 27)
$form.ForeColor = [System.Drawing.Color]::FromArgb(232, 236, 244)
$form.Font = New-Object System.Drawing.Font('Segoe UI', 10)

$topBar = New-Object System.Windows.Forms.Panel
$topBar.Location = New-Object System.Drawing.Point(0, 0)
$topBar.Size = New-Object System.Drawing.Size(760, 66)
$topBar.BackColor = [System.Drawing.Color]::FromArgb(23, 28, 39)
$form.Controls.Add($topBar)
[void](Add-UiLabel $topBar 'LIBRARY' 28 22 180 25 10 '#99A4B8' $true)
[void](Add-UiLabel $topBar 'PLAYTIME TRACKER' 545 22 185 25 9 '#99A4B8' $true)

[void](Add-UiLabel $form 'Pascal' 30 91 400 44 27 '#F4F6FA' $true)
[void](Add-UiLabel $form 'GAME TIME' 32 140 180 22 9 '#95A1B6' $true)

$gameCard = New-Object System.Windows.Forms.Panel
$gameCard.Location = New-Object System.Drawing.Point(28, 178)
$gameCard.Size = New-Object System.Drawing.Size(704, 245)
$gameCard.BackColor = [System.Drawing.Color]::FromArgb(27, 33, 46)
$form.Controls.Add($gameCard)

$cover = New-Object System.Windows.Forms.Panel
$cover.Location = New-Object System.Drawing.Point(22, 22)
$cover.Size = New-Object System.Drawing.Size(150, 190)
$cover.BackColor = [System.Drawing.Color]::FromArgb(39, 53, 76)
$gameCard.Controls.Add($cover)
[void](Add-UiLabel $cover 'P' 0 38 150 85 54 '#DCE8FA' $true)
[void](Add-UiLabel $cover 'PASCAL' 0 127 150 28 11 '#B5C9E8' $true)

[void](Add-UiLabel $gameCard 'Pascal' 199 23 360 38 21 '#F4F6FA' $true)
[void](Add-UiLabel $gameCard 'Run-Pascal.cmd' 201 62 430 22 9 '#95A1B6' $false)

$statusDot = New-Object System.Windows.Forms.Label
$statusDot.Location = New-Object System.Drawing.Point(202, 103)
$statusDot.Size = New-Object System.Drawing.Size(10, 10)
$statusDot.BackColor = [System.Drawing.Color]::FromArgb(112, 122, 140)
$gameCard.Controls.Add($statusDot)
$statusLabel = Add-UiLabel $gameCard 'NOT RUNNING' 220 98 260 22 9 '#AAB4C5' $true

[void](Add-UiLabel $gameCard 'TOTAL PLAYTIME' 200 137 220 18 8 '#95A1B6' $true)
$totalValue = Add-UiLabel $gameCard '0.0' 198 153 200 53 33 '#F4F6FA' $true
[void](Add-UiLabel $gameCard 'HOURS' 201 202 90 18 8 '#95A1B6' $true)

$sessionValue = Add-UiLabel $gameCard 'Last session: —' 430 150 245 25 10 '#D7DDE8' $true
$lastPlayedValue = Add-UiLabel $gameCard 'Last played: Never' 430 181 245 25 9 '#95A1B6' $false

[void](Add-UiLabel $form 'Detects the game executable, vodka.exe running the game, or Run-Pascal.cmd.' 30 438 700 20 9 '#8995A9' $false)
[void](Add-UiLabel $form 'Closing this window sends it to the system tray. Use the tray menu to fully exit.' 30 457 700 18 8 '#69768C' $false)

$trayMenu = New-Object System.Windows.Forms.ContextMenuStrip
$openItem = New-Object System.Windows.Forms.ToolStripMenuItem('Open tracker')
$exitItem = New-Object System.Windows.Forms.ToolStripMenuItem('Exit tracker')
[void]$trayMenu.Items.Add($openItem)
[void]$trayMenu.Items.Add($exitItem)
$tray = New-Object System.Windows.Forms.NotifyIcon
$tray.Icon = [System.Drawing.SystemIcons]::Application
$tray.Text = 'Pascal Playtime Tracker'
$tray.ContextMenuStrip = $trayMenu
$tray.Visible = $true

$openItem.add_Click({
    $form.Show()
    $form.WindowState = [System.Windows.Forms.FormWindowState]::Normal
    $form.Activate()
})

$exitItem.add_Click({
    $script:AllowExit = $true
    $form.Close()
})

function Update-Tracker {
    $now = [DateTimeOffset]::Now
    $runningNow = Get-GameRunning

    if ($runningNow -and -not $script:IsRunning) {
        $script:IsRunning = $true
        $script:SessionStarted = $now
    }
    elseif (-not $runningNow -and $script:IsRunning) {
        $sessionSeconds = ($now - $script:SessionStarted).TotalSeconds
        $script:LastSessionSeconds = [math]::Max(0, $sessionSeconds)
        $script:TotalSeconds += $script:LastSessionSeconds
        $script:LastPlayed = $now.ToLocalTime().ToString('MMM d, yyyy h:mm tt')
        $script:IsRunning = $false
        $script:SessionStarted = $null
        Save-State
    }

    $displayTotal = $script:TotalSeconds
    if ($script:IsRunning -and $null -ne $script:SessionStarted) {
        $currentSession = [math]::Max(0, ($now - $script:SessionStarted).TotalSeconds)
        $displayTotal += $currentSession
        $sessionValue.Text = 'Current session: ' + (Format-LongTime $currentSession)
        $statusLabel.Text = 'RUNNING NOW (' + $script:DetectionSource + ')'
        $statusLabel.ForeColor = [System.Drawing.Color]::FromArgb(105, 220, 151)
        $statusDot.BackColor = [System.Drawing.Color]::FromArgb(74, 204, 130)
        $tray.Text = 'Pascal is running - ' + (Format-LongTime $displayTotal)
    }
    else {
        $sessionValue.Text = 'Last session: ' + (Format-LongTime $script:LastSessionSeconds)
        $statusLabel.Text = 'NOT RUNNING'
        $statusLabel.ForeColor = [System.Drawing.Color]::FromArgb(170, 180, 197)
        $statusDot.BackColor = [System.Drawing.Color]::FromArgb(112, 122, 140)
        $tray.Text = 'Pascal Playtime Tracker'
    }

    $totalValue.Text = Format-TotalHours $displayTotal
    if ([string]::IsNullOrWhiteSpace($script:LastPlayed)) {
        $lastPlayedValue.Text = 'Last played: Never'
    } else {
        $lastPlayedValue.Text = 'Last played: ' + $script:LastPlayed
    }
}

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 1000
$timer.add_Tick({ Update-Tracker })
$timer.Start()
Update-Tracker

$form.add_Resize({
    if ($form.WindowState -eq [System.Windows.Forms.FormWindowState]::Minimized) {
        $form.Hide()
    }
})

$form.add_FormClosing({
    param($sender, $eventArgs)
    if (-not $script:AllowExit) {
        $eventArgs.Cancel = $true
        $form.Hide()
        if (-not $script:HideNoticeShown) {
            $tray.ShowBalloonTip(2500, 'Still tracking', 'Pascal Playtime Tracker is still running in the system tray.', [System.Windows.Forms.ToolTipIcon]::Info)
            $script:HideNoticeShown = $true
        }
    }
    else {
        if ($script:IsRunning -and $null -ne $script:SessionStarted) {
            $now = [DateTimeOffset]::Now
            $script:LastSessionSeconds = [math]::Max(0, ($now - $script:SessionStarted).TotalSeconds)
            $script:TotalSeconds += $script:LastSessionSeconds
            $script:LastPlayed = $now.ToLocalTime().ToString('MMM d, yyyy h:mm tt')
            $script:IsRunning = $false
            $script:SessionStarted = $null
        }
        Save-State
        $timer.Stop()
        $tray.Visible = $false
        $tray.Dispose()
    }
})

[void]$form.ShowDialog()
