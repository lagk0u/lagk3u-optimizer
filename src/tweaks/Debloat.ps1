# lagk3u optimizer - DEBLOAT
# Pre-installed apps that most people never open. Only the ones found on this PC are listed.
# Never listed: Microsoft Store, Xbox app + Xbox sign-in (Game Pass needs them), Photos, Calculator,
# Notepad, Paint, Terminal, Media Player, Snipping Tool.
# Copilot, OneDrive and Edge have their own block (bottom of this file). WebView2 is never touched: many apps need it.

$script:L3Bloat = @(
    @('Microsoft.BingNews', 'News'), @('Microsoft.BingWeather', 'Weather'), @('Microsoft.BingSearch', 'Bing Search'),
    @('Microsoft.GetHelp', 'Get Help'), @('Microsoft.Getstarted', 'Tips'), @('Microsoft.MicrosoftSolitaireCollection', 'Solitaire Collection'),
    @('Microsoft.People', 'People'), @('Microsoft.ZuneVideo', 'Movies & TV'), @('Microsoft.WindowsFeedbackHub', 'Feedback Hub'),
    @('Microsoft.MicrosoftOfficeHub', 'Microsoft 365 (Office) hub'), @('Clipchamp.Clipchamp', 'Clipchamp'),
    @('MicrosoftTeams', 'Teams (personal)'), @('MSTeams', 'Teams (personal)'), @('Microsoft.Todos', 'To Do'),
    @('Microsoft.PowerAutomateDesktop', 'Power Automate'), @('Microsoft.549981C3F5F10', 'Cortana'), @('Microsoft.WindowsMaps', 'Maps'),
    @('Microsoft.OutlookForWindows', 'Outlook (new)'), @('Microsoft.MixedReality.Portal', 'Mixed Reality Portal'),
    @('Microsoft.SkypeApp', 'Skype'), @('Microsoft.Microsoft3DViewer', '3D Viewer'), @('Microsoft.Windows.DevHome', 'Dev Home'),
    @('MicrosoftCorporationII.MicrosoftFamily', 'Family Safety'), @('Microsoft.WindowsSoundRecorder', 'Sound Recorder'),
    @('Microsoft.WindowsAlarms', 'Clock / Alarms'), @('Microsoft.YourPhone', 'Phone Link'),
    @('Microsoft.XboxGamingOverlay', 'Xbox Game Bar app (overlay; Xbox app games keep working)'),
    @('*CandyCrush*', 'Candy Crush'), @('Disney.*', 'Disney+'), @('BytedancePte.Ltd.TikTok', 'TikTok'), @('Facebook.*', 'Facebook'),
    @('*Instagram*', 'Instagram'), @('AmazonVideo.PrimeVideo', 'Prime Video'), @('SpotifyAB.SpotifyMusic', 'Spotify (pre-installed)')
)
$script:L3DebloatLog = Join-Path $script:L3Data 'debloat.json'

function Get-L3BloatInstalled {
    $all = @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue)
    foreach ($b in $script:L3Bloat) {
        $p = $all | Where-Object { $_.Name -like $b[0] } | Select-Object -First 1
        if ($p) { [pscustomobject]@{ Pattern = $b[0]; Label = $b[1]; Name = $p.Name; Family = $p.PackageFamilyName } }
    }
}

function Get-L3Removed {
    if (Test-Path $script:L3DebloatLog) { Get-Content $script:L3DebloatLog -Raw | ConvertFrom-Json | ForEach-Object { $_ } }
}

# Removes the app for every user and its provisioned copy (so a feature update does not bring it back).
# Undo = reinstall from the Microsoft Store (link kept in debloat.json).
function Remove-L3Bloat($item) {
    Write-L3Log "> remove $($item.Label) ($($item.Name))"
    try {
        Get-AppxPackage -AllUsers -Name $item.Name -ErrorAction SilentlyContinue | Remove-AppxPackage -AllUsers -ErrorAction Stop
        Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object DisplayName -eq $item.Name |
            ForEach-Object { Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction SilentlyContinue | Out-Null }
        $ok = -not (Get-AppxPackage -AllUsers -Name $item.Name -ErrorAction SilentlyContinue)
    } catch { $ok = $false; Write-L3Log "  FAIL: $($_.Exception.Message)" }
    if ($ok) {
        $list = New-Object System.Collections.ArrayList
        foreach ($r in (Get-L3Removed)) { [void]$list.Add($r) }
        [void]$list.Add([pscustomobject]@{ Label = $item.Label; Name = $item.Name; Family = $item.Family; Date = (Get-Date).ToString('yyyy-MM-dd') })
        ConvertTo-Json @($list) | Set-Content $script:L3DebloatLog -Encoding UTF8
        Write-L3Log '  removed (verified).'
    }
    $ok
}

# ---------------------------------------------------------------- Copilot, OneDrive, Edge
# One REMOVE button each. Every remove checks afterwards that the app is really gone.
$script:L3CopilotApps = 'Microsoft.Copilot', 'Microsoft.Windows.Copilot', 'Microsoft.Windows.Ai.Copilot.Provider'

function Get-L3CopilotPackages {
    Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue | Where-Object { $script:L3CopilotApps -contains $_.Name }
}

# uninstall entry of the OneDrive client: per user (HKCU) or for the whole PC (HKLM)
function Get-L3OneDriveEntry {
    foreach ($k in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe',
                   'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe',
                   'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe') {
        $u = Get-L3RegValue $k 'UninstallString'
        if ($u) { return [string]$u }
    }
    $null
}

function Get-L3EdgeDir { Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application' }

function Test-L3OtherBrowser {
    foreach ($root in 'HKLM:\SOFTWARE\Clients\StartMenuInternet', 'HKLM:\SOFTWARE\WOW6432Node\Clients\StartMenuInternet', 'HKCU:\Software\Clients\StartMenuInternet') {
        if (Get-ChildItem $root -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -notmatch 'Edge|IEXPLORE' }) { return $true }
    }
    $false
}

# Desktop / Documents / Pictures live inside the OneDrive folder ("OneDrive backup" is on)
function Test-L3OneDriveFolders {
    $k = Get-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
    foreach ($n in 'Desktop', 'Personal', 'My Pictures') { if ("$($k.GetValue($n))" -match '\\OneDrive') { return $true } }
    $false
}

function Get-L3MsApps {
    [pscustomobject]@{ Id = 'copilot'; Label = 'Copilot'; Installed = [bool]@(Get-L3CopilotPackages).Count
        Desc = 'The Copilot app, removed for every user. The switch in PRIVACY also blocks Copilot and Recall.'
        Family = 'Microsoft.Copilot_8wekyb3d8bbwe' }
    [pscustomobject]@{ Id = 'onedrive'; Label = 'OneDrive'; Installed = [bool](Get-L3OneDriveEntry)
        Desc = 'Uninstalls the OneDrive program. Your files are not deleted, but files that are only in the cloud open from onedrive.com.'
        Family = 'https://www.microsoft.com/microsoft-365/onedrive/download' }
    [pscustomobject]@{ Id = 'edge'; Label = 'Microsoft Edge'; Installed = (Test-Path (Join-Path (Get-L3EdgeDir) 'msedge.exe'))
        Desc = 'Uninstalls the Edge browser. WebView2 stays, because many apps need it. Windows Update may bring Edge back.'
        Family = 'https://www.microsoft.com/edge/download' }
}

# starts an uninstaller and waits up to 3 minutes; returns its exit code ($null = still running)
function Invoke-L3Uninstaller([string]$Exe, [string]$Arguments) {
    Write-L3Log "  run  $Exe $Arguments"
    $p = Start-Process -FilePath $Exe -ArgumentList $Arguments -PassThru -WindowStyle Hidden
    $null = $p.Handle     # keeps the exit code readable
    if ($p.WaitForExit(180000)) { $p.ExitCode } else { $null }
}

function Uninstall-L3Copilot {
    Get-L3CopilotPackages | Remove-AppxPackage -AllUsers -ErrorAction Stop
    Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $script:L3CopilotApps -contains $_.DisplayName } |
        ForEach-Object { Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction SilentlyContinue | Out-Null }
}

function Uninstall-L3OneDrive {
    if (Test-L3OneDriveFolders) { throw 'Desktop, Documents or Pictures are inside OneDrive. Turn off OneDrive backup first (OneDrive > Settings > Sync and backup).' }
    if ((Get-L3OneDriveEntry) -notmatch '^\s*"?(.+?\.exe)"?\s*(.*)$') { throw 'OneDrive uninstaller not found' }
    $exe = $Matches[1]; $arguments = $Matches[2]
    Get-Process OneDrive -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    $code = Invoke-L3Uninstaller $exe $arguments
    Write-L3Log "  exit code $code"
}

function Uninstall-L3Edge {
    if (-not (Test-L3OtherBrowser)) { throw 'Edge is the only browser on this PC. Install another one first.' }
    $setup = Get-ChildItem (Join-Path (Get-L3EdgeDir) '*\Installer\setup.exe') -ErrorAction SilentlyContinue |
        Sort-Object { try { [version]$_.Directory.Parent.Name } catch { [version]'0.0' } } -Descending | Select-Object -First 1
    if (-not $setup) { throw 'Edge uninstaller not found' }
    Get-Process msedge -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    # Outside the EU, Edge's own uninstaller only agrees when it finds the old Edge app file: an empty one is enough.
    $old = Join-Path $env:SystemRoot 'SystemApps\Microsoft.MicrosoftEdge_8wekyb3d8bbwe'
    $stub = Join-Path $old 'MicrosoftEdge.exe'
    $newDir = -not (Test-Path $old); $newStub = -not (Test-Path $stub)
    try {
        if ($newDir) { New-Item -ItemType Directory -Path $old | Out-Null }
        if ($newStub) { New-Item -ItemType File -Path $stub | Out-Null }
        $code = Invoke-L3Uninstaller $setup.FullName '--uninstall --msedge --channel=stable --system-level --force-uninstall --verbose-logging'
        Write-L3Log "  exit code $code"
    } finally {
        if ($newStub) { Remove-Item $stub -Force -ErrorAction SilentlyContinue }
        if ($newDir) { Remove-Item $old -Force -ErrorAction SilentlyContinue }
    }
}

# -> '' when the app is gone, else the reason
function Remove-L3MsApp($item) {
    Write-L3Log "> remove $($item.Label)"
    try {
        switch ($item.Id) {
            'copilot'  { Uninstall-L3Copilot }
            'onedrive' { Uninstall-L3OneDrive }
            'edge'     { Uninstall-L3Edge }
        }
    } catch { Write-L3Log "  FAIL: $($_.Exception.Message)"; return $_.Exception.Message }
    # the uninstallers can finish a few seconds after their first process ends
    for ($i = 0; $i -lt 15; $i++) {
        if (-not (Get-L3MsApps | Where-Object Id -eq $item.Id).Installed) { Write-L3Log '  removed (verified).'; return '' }
        Start-Sleep -Seconds 1
    }
    Write-L3Log '  FAIL: it is still installed'
    'Windows did not let it go: it is still installed. Details are in the log.'
}
