# lagk3u optimizer - DEBLOAT
# Pre-installed apps that most people never open. Only the ones found on this PC are listed.
# Never listed: Microsoft Store, Xbox app + Xbox sign-in (Game Pass needs them), Photos, Calculator,
# Notepad, Paint, Terminal, Media Player, Snipping Tool, Edge / WebView2.

$script:L3Bloat = @(
    @('Microsoft.BingNews', 'News'), @('Microsoft.BingWeather', 'Weather'), @('Microsoft.BingSearch', 'Bing Search'),
    @('Microsoft.GetHelp', 'Get Help'), @('Microsoft.Getstarted', 'Tips'), @('Microsoft.MicrosoftSolitaireCollection', 'Solitaire Collection'),
    @('Microsoft.People', 'People'), @('Microsoft.ZuneVideo', 'Movies & TV'), @('Microsoft.WindowsFeedbackHub', 'Feedback Hub'),
    @('Microsoft.MicrosoftOfficeHub', 'Microsoft 365 (Office) hub'), @('Clipchamp.Clipchamp', 'Clipchamp'),
    @('MicrosoftTeams', 'Teams (personal)'), @('MSTeams', 'Teams (personal)'), @('Microsoft.Todos', 'To Do'),
    @('Microsoft.PowerAutomateDesktop', 'Power Automate'), @('Microsoft.549981C3F5F10', 'Cortana'), @('Microsoft.WindowsMaps', 'Maps'),
    @('Microsoft.OutlookForWindows', 'Outlook (new)'), @('Microsoft.Copilot', 'Copilot app'), @('Microsoft.MixedReality.Portal', 'Mixed Reality Portal'),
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
    if (Test-Path $script:L3DebloatLog) { @(Get-Content $script:L3DebloatLog -Raw | ConvertFrom-Json) } else { @() }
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
