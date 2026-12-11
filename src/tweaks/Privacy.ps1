# lagk3u optimizer - PRIVACY
# Documented Windows policies only. Each one also stops background work (uploads, scans, ads).

$polDC   = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'
$adHKCU  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'
$adPol   = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo'
$privKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy'
$cdm     = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
$copU    = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'
$copM    = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'
$aiPol   = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'
$expPol  = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'
$sysPol  = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'
$siuf    = 'HKCU:\Software\Microsoft\Siuf\Rules'

Register-L3Tweak @{
    Id = 'priv.telemetry'; Category = 'privacy'; Type = 'Tweak'; Level = 'safe'
    Name = 'Telemetry: minimum'
    Desc = 'Sets diagnostic data to the lowest level Windows allows on your edition and stops the two services that collect and send it (Connected User Experiences, WAP push). Less background CPU, disk and network use.'
    Changes = @("$polDC\AllowTelemetry = 0 (Home/Pro treat it as 'Required only')", 'service DiagTrack -> Disabled', 'service dmwappushservice -> Disabled', "$polDC\DoNotShowFeedbackNotifications = 1", "$siuf\NumberOfSIUFInPeriod = 0")
    IsOn = { (Get-L3RegValue $polDC 'AllowTelemetry') -eq 0 -and (Test-L3SvcDisabled 'DiagTrack') }
    Apply = {
        param($Id)
        Set-L3Reg $Id $polDC 'AllowTelemetry' 0
        Set-L3Reg $Id $polDC 'DoNotShowFeedbackNotifications' 1
        Set-L3Reg $Id $siuf 'NumberOfSIUFInPeriod' 0
        Set-L3Service $Id 'DiagTrack' 'Disabled' -Stop
        Set-L3Service $Id 'dmwappushservice' 'Disabled' -Stop
    }
    Defaults = {
        Remove-L3Reg $null $polDC 'AllowTelemetry'; Remove-L3Reg $null $polDC 'DoNotShowFeedbackNotifications'; Remove-L3Reg $null $siuf 'NumberOfSIUFInPeriod'
        Set-L3Service $null 'DiagTrack' 'Automatic'; Set-L3Service $null 'dmwappushservice' 'Manual'
    }
}

$telTasks = @(
    @('\Microsoft\Windows\Application Experience\', 'Microsoft Compatibility Appraiser'),
    @('\Microsoft\Windows\Application Experience\', 'ProgramDataUpdater'),
    @('\Microsoft\Windows\Application Experience\', 'MareBackup'),
    @('\Microsoft\Windows\Customer Experience Improvement Program\', 'Consolidator'),
    @('\Microsoft\Windows\Customer Experience Improvement Program\', 'UsbCeip'),
    @('\Microsoft\Windows\Autochk\', 'Proxy'),
    @('\Microsoft\Windows\DiskDiagnostic\', 'Microsoft-Windows-DiskDiagnosticDataCollector'),
    @('\Microsoft\Windows\Feedback\Siuf\', 'DmClient'),
    @('\Microsoft\Windows\Feedback\Siuf\', 'DmClientOnScenarioDownload')
)
Register-L3Tweak @{
    Id = 'priv.tasks'; Category = 'privacy'; Type = 'Tweak'; Level = 'safe'
    Name = 'Telemetry scheduled tasks: off'
    Desc = 'Windows runs data-collection tasks in the background. The Compatibility Appraiser alone can use a CPU core and the disk for minutes, sometimes while you play.'
    Changes = @($telTasks | ForEach-Object { "task $($_[0])$($_[1]) -> disabled" })
    IsOn = {
        $ok = $true; $any = $false
        foreach ($t in $telTasks) { $s = Get-ScheduledTask -TaskPath $t[0] -TaskName $t[1] -ErrorAction SilentlyContinue; if ($s) { $any = $true; if ($s.State -ne 'Disabled') { $ok = $false } } }
        $any -and $ok
    }
    Apply = { param($Id) foreach ($t in $telTasks) { Set-L3Task $Id $t[0] $t[1] $false } }
    Defaults = { foreach ($t in $telTasks) { Set-L3Task $null $t[0] $t[1] $true } }
}

Register-L3Tweak @{
    Id = 'priv.ads'; Category = 'privacy'; Type = 'Tweak'; Level = 'safe'
    Name = 'Advertising ID + tailored experiences: off'
    Desc = 'Apps stop getting a personal advertising ID, and Microsoft stops using your diagnostic data for "tailored" tips and ads.'
    Changes = @("$adHKCU\Enabled = 0", "$adPol\DisabledByGroupPolicy = 1", "$privKey\TailoredExperiencesWithDiagnosticDataEnabled = 0")
    IsOn = { (Get-L3RegValue $adHKCU 'Enabled') -eq 0 -and (Get-L3RegValue $privKey 'TailoredExperiencesWithDiagnosticDataEnabled') -eq 0 }
    Apply = {
        param($Id)
        Set-L3Reg $Id $adHKCU 'Enabled' 0
        Set-L3Reg $Id $adPol 'DisabledByGroupPolicy' 1
        Set-L3Reg $Id $privKey 'TailoredExperiencesWithDiagnosticDataEnabled' 0
    }
    Defaults = { Set-L3Reg $null $adHKCU 'Enabled' 1; Remove-L3Reg $null $adPol 'DisabledByGroupPolicy'; Set-L3Reg $null $privKey 'TailoredExperiencesWithDiagnosticDataEnabled' 1 }
}

$cdmValues = 'SilentInstalledAppsEnabled', 'SystemPaneSuggestionsEnabled', 'SoftLandingEnabled', 'SubscribedContent-338388Enabled',
             'SubscribedContent-338389Enabled', 'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled', 'SubscribedContent-310093Enabled'
Register-L3Tweak @{
    Id = 'priv.suggest'; Category = 'privacy'; Type = 'Tweak'; Level = 'safe'
    Name = 'No ads, suggestions or auto-installed apps'
    Desc = 'Stops Windows from silently installing "suggested" apps and games (Candy Crush style), and removes ads/tips in Start, Settings and the lock screen.'
    Changes = @($cdmValues | ForEach-Object { "$cdm\$_ = 0" })
    IsOn = { -not ($cdmValues | Where-Object { (Get-L3RegValue $cdm $_) -ne 0 }) }
    Apply = { param($Id) foreach ($v in $cdmValues) { Set-L3Reg $Id $cdm $v 0 } }
    Defaults = { foreach ($v in $cdmValues) { Set-L3Reg $null $cdm $v 1 } }
}

Register-L3Tweak @{
    Id = 'priv.ai'; Category = 'privacy'; Type = 'Tweak'; Level = 'safe'
    Name = 'Copilot + Recall: off'
    Desc = 'Turns off Windows Copilot and Recall (the feature that screenshots your screen every few seconds to make it searchable). Recall uses disk and CPU in the background.'
    Changes = @("$copU\TurnOffWindowsCopilot = 1", "$copM\TurnOffWindowsCopilot = 1", "$aiPol\DisableAIDataAnalysis = 1", "$aiPol\AllowRecallEnablement = 0")
    IsOn = { (Get-L3RegValue $copU 'TurnOffWindowsCopilot') -eq 1 -and (Get-L3RegValue $aiPol 'DisableAIDataAnalysis') -eq 1 }
    Apply = {
        param($Id)
        Set-L3Reg $Id $copU 'TurnOffWindowsCopilot' 1
        Set-L3Reg $Id $copM 'TurnOffWindowsCopilot' 1
        Set-L3Reg $Id $aiPol 'DisableAIDataAnalysis' 1
        Set-L3Reg $Id $aiPol 'AllowRecallEnablement' 0
    }
    Defaults = { foreach ($p in @(@($copU, 'TurnOffWindowsCopilot'), @($copM, 'TurnOffWindowsCopilot'), @($aiPol, 'DisableAIDataAnalysis'), @($aiPol, 'AllowRecallEnablement'))) { Remove-L3Reg $null $p[0] $p[1] } }
}

Register-L3Tweak @{
    Id = 'priv.websearch'; Category = 'privacy'; Type = 'Tweak'; Level = 'safe'
    Name = 'Start menu: no web / Bing results'
    Desc = 'Typing in Start searches only your PC: faster results, nothing you type is sent to Bing.'
    Changes = @("$expPol\DisableSearchBoxSuggestions = 1")
    IsOn = { (Get-L3RegValue $expPol 'DisableSearchBoxSuggestions') -eq 1 }
    Apply = { param($Id) Set-L3Reg $Id $expPol 'DisableSearchBoxSuggestions' 1 }
    Defaults = { Remove-L3Reg $null $expPol 'DisableSearchBoxSuggestions' }
}

$dshPol   = 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh'
$feedsPol = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds'
$tbAdv    = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
Register-L3Tweak @{
    Id = 'priv.widgets'; Category = 'privacy'; Type = 'Tweak'; Level = 'safe'; WarnShort = 'No weather on the taskbar'
    Name = 'Taskbar weather / Widgets / News: off'
    Desc = 'Removes the weather + news button from the taskbar (Widgets on Windows 11, "News and Interests" on Windows 10). It runs a web engine in the background all the time, using RAM, CPU and internet for ads and news.'
    Warning = 'The weather on the taskbar and the Widgets panel (Win+W) are gone. Takes effect after signing out or restarting.'
    Changes = @("$dshPol\AllowNewsAndInterests = 0 (Windows 11 Widgets)", "$feedsPol\EnableFeeds = 0 (Windows 10 News and Interests)", "$tbAdv\TaskbarDa = 0 (button hidden, if Windows allows it)")
    IsOn = { (Get-L3RegValue $dshPol 'AllowNewsAndInterests') -eq 0 -and (Get-L3RegValue $feedsPol 'EnableFeeds') -eq 0 }
    Apply = {
        param($Id)
        Set-L3Reg $Id $dshPol 'AllowNewsAndInterests' 0
        Set-L3Reg $Id $feedsPol 'EnableFeeds' 0
        # newer Windows 11 builds protect this value; the policy above is what really removes it
        try { New-ItemProperty -Path $tbAdv -Name 'TaskbarDa' -Value 0 -PropertyType DWord -Force -ErrorAction Stop | Out-Null } catch {}
        Get-Process Widgets, WidgetService -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        Write-L3Log '  sign out or restart to see the taskbar without the weather'
    }
    Defaults = { Remove-L3Reg $null $dshPol 'AllowNewsAndInterests'; Remove-L3Reg $null $feedsPol 'EnableFeeds'; try { Remove-ItemProperty -Path $tbAdv -Name 'TaskbarDa' -ErrorAction Stop } catch {} }
}

Register-L3Tweak @{
    Id = 'priv.activity'; Category = 'privacy'; Type = 'Tweak'; Level = 'safe'
    Name = 'Activity history: off'
    Desc = 'Windows stops recording which apps, files and sites you open (Timeline / activity history) and stops uploading it.'
    Changes = @("$sysPol\EnableActivityFeed = 0", "$sysPol\PublishUserActivities = 0", "$sysPol\UploadUserActivities = 0")
    IsOn = { (Get-L3RegValue $sysPol 'PublishUserActivities') -eq 0 -and (Get-L3RegValue $sysPol 'UploadUserActivities') -eq 0 }
    Apply = { param($Id) foreach ($n in 'EnableActivityFeed', 'PublishUserActivities', 'UploadUserActivities') { Set-L3Reg $Id $sysPol $n 0 } }
    Defaults = { foreach ($n in 'EnableActivityFeed', 'PublishUserActivities', 'UploadUserActivities') { Remove-L3Reg $null $sysPol $n } }
}

$werPol = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'
Register-L3Tweak @{
    Id = 'priv.wer'; Category = 'privacy'; Type = 'Tweak'; Level = 'safe'
    Name = 'Crash reports: not sent to Microsoft'
    Desc = 'When an app or game crashes, Windows collects a memory dump and uploads it in the background (disk + upload right after a crash). Off = nothing is collected or sent. Crashes themselves are not affected.'
    Changes = @("$werPol\Disabled = 1", "$werPol\DontSendAdditionalData = 1")
    IsOn = { (Get-L3RegValue $werPol 'Disabled') -eq 1 }
    Apply = { param($Id) Set-L3Reg $Id $werPol 'Disabled' 1; Set-L3Reg $Id $werPol 'DontSendAdditionalData' 1 }
    Defaults = { Remove-L3Reg $null $werPol 'Disabled'; Remove-L3Reg $null $werPol 'DontSendAdditionalData' }
}

$advExt = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
Register-L3Tweak @{
    Id = 'priv.fileext'; Category = 'privacy'; Type = 'Tweak'; Level = 'safe'
    Name = 'Show file extensions (spot fake files)'
    Desc = 'Windows hides ".exe", ".pdf" etc. by default, so a virus called "photo.jpg.exe" looks like "photo.jpg". Showing extensions lets you see what a file really is before you open it.'
    Changes = @("$advExt\HideFileExt = 0")
    IsOn = { (Get-L3RegValue $advExt 'HideFileExt') -eq 0 }
    Apply = { param($Id) Set-L3Reg $Id $advExt 'HideFileExt' 0 }
    Defaults = { Set-L3Reg $null $advExt 'HideFileExt' 1 }
}
