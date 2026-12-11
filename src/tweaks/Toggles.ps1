# lagk3u optimizer - TOGGLES
# ON = the Windows feature works.  OFF = the feature is shut down.
# Turning a feature back ON restores the exact values saved when it was turned OFF.

$policyStore = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore'
$disallowRun = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer\DisallowRun'
$explorerPol = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'
$storeTasks  = 'ScanForUpdates', 'ScanForUpdatesAsUser', 'SmartRetry', 'WakeUpAndContinueUpdates', 'WakeUpAndScanForUpdates'

# ---------------------------------------------------------------- Microsoft Store
Register-L3Tweak @{
    Id       = 'toggle.store'
    Category = 'toggles'
    Name     = 'Microsoft Store'
    Desc     = 'OFF stops the Store from installing and auto-updating apps in the background and blocks the Store app from opening. Installed apps keep working.'
    Warning  = 'Store downloads, Game Pass installs and Store app updates stop until you turn it back ON.'
    Changes  = @(
        'service InstallService -> Disabled (stopped)',
        'service PushToInstall -> Disabled (stopped)',
        "policy  $policyStore\AutoDownload = 2 (no auto app updates)",
        "policy  $disallowRun\L3Store = WinStore.App.exe (Store app blocked)",
        'tasks   \Microsoft\Windows\InstallService\* -> disabled'
    )
    IsOn     = { -not (Test-L3SvcDisabled 'InstallService') }
    TurnOff  = {
        param($Id)
        Set-L3Service $Id 'InstallService' 'Disabled' -Stop
        Set-L3Service $Id 'PushToInstall' 'Disabled' -Stop
        Set-L3Reg $Id $policyStore 'AutoDownload' 2
        Set-L3Reg $Id $explorerPol 'DisallowRun' 1
        Set-L3Reg $Id $disallowRun 'L3Store' 'WinStore.App.exe' 'String'
        foreach ($t in $storeTasks) { Set-L3Task $Id '\Microsoft\Windows\InstallService\' $t $false }
        Get-Process WinStore.App -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    }
    Defaults = {
        Set-L3Service $null 'InstallService' 'Manual'
        Set-L3Service $null 'PushToInstall' 'Manual'
        Remove-L3Reg $null $policyStore 'AutoDownload'
        Remove-L3Reg $null $disallowRun 'L3Store'
        foreach ($t in $storeTasks) { Set-L3Task $null '\Microsoft\Windows\InstallService\' $t $true }
    }
}

# ---------------------------------------------------------------- Bluetooth
Register-L3Tweak @{
    Id       = 'toggle.bluetooth'
    Category = 'toggles'
    Name     = 'Bluetooth'
    Desc     = 'OFF turns off the Bluetooth radio and its services. Frees a few background services and removes the radio''s interrupts. Use it if you play with wired mouse, keyboard and headset.'
    Warning  = 'Bluetooth headsets, controllers and mice stop working until you turn it back ON.'
    Changes  = @(
        'service bthserv (Bluetooth Support) -> Disabled (stopped)',
        'service BTAGService (Audio Gateway) -> Disabled (stopped)',
        'service BthAvctpSvc (AVCTP) -> Disabled (stopped)',
        'device  Bluetooth radio (USB\*) -> disabled in Device Manager'
    )
    IsOn     = { -not (Test-L3SvcDisabled 'bthserv') }
    TurnOff  = {
        param($Id)
        foreach ($s in 'bthserv', 'BTAGService', 'BthAvctpSvc') { Set-L3Service $Id $s 'Disabled' -Stop }
        Get-PnpDevice -Class Bluetooth -ErrorAction SilentlyContinue |
            Where-Object { $_.InstanceId -like 'USB\*' -and $_.Present } |
            ForEach-Object { Set-L3Device $Id $_.InstanceId $false }
    }
    Defaults = {
        foreach ($s in 'bthserv', 'BTAGService', 'BthAvctpSvc') { Set-L3Service $null $s 'Manual' }
        Get-PnpDevice -Class Bluetooth -ErrorAction SilentlyContinue |
            Where-Object { $_.InstanceId -like 'USB\*' } |
            ForEach-Object { Set-L3Device $null $_.InstanceId $true }
    }
}

# ---------------------------------------------------------------- Windows Update
$auPolicy = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
$uoTasks  = 'Schedule Scan', 'Schedule Scan Static Task', 'USO_UxBroker', 'Schedule Work'
Register-L3Tweak @{
    Id       = 'toggle.wu'
    Category = 'toggles'
    Name     = 'Windows Update'
    Desc     = 'OFF stops Windows Update from scanning, downloading and restarting on its own. No surprise downloads while you play.'
    Warning  = 'No security updates while OFF. Turn it ON from time to time to update. (The Updates tab will add a safer "Shield" mode.)'
    Changes  = @(
        "policy  $auPolicy\NoAutoUpdate = 1",
        'service wuauserv (Windows Update) -> Disabled (stopped)',
        'service UsoSvc (Update Orchestrator) -> Disabled (stopped)',
        'service WaaSMedicSvc -> Disabled (Windows may block this; reported in the log)',
        'tasks   \Microsoft\Windows\UpdateOrchestrator\ scan/work tasks -> disabled'
    )
    IsOn     = { -not (Test-L3SvcDisabled 'wuauserv') }
    TurnOff  = {
        param($Id)
        Set-L3Reg $Id $auPolicy 'NoAutoUpdate' 1
        Set-L3Service $Id 'wuauserv' 'Disabled' -Stop
        Set-L3Service $Id 'UsoSvc' 'Disabled' -Stop
        Set-L3Service $Id 'WaaSMedicSvc' 'Disabled'
        foreach ($t in $uoTasks) { Set-L3Task $Id '\Microsoft\Windows\UpdateOrchestrator\' $t $false }
    }
    Defaults = {
        Remove-L3Reg $null $auPolicy 'NoAutoUpdate'
        Set-L3Service $null 'wuauserv' 'Manual'
        Set-L3Service $null 'UsoSvc' 'AutomaticDelayed'
        Set-L3Service $null 'WaaSMedicSvc' 'Manual'
        foreach ($t in $uoTasks) { Set-L3Task $null '\Microsoft\Windows\UpdateOrchestrator\' $t $true }
    }
}

# ---------------------------------------------------------------- Print Spooler
Register-L3Tweak @{
    Id       = 'toggle.spooler'
    Category = 'toggles'
    Name     = 'Printing (Print Spooler)'
    Desc     = 'OFF stops the print service. One less always-running service, and it closes a known attack surface (PrintNightmare) if you never print.'
    Warning  = 'You cannot print or "Print to PDF" while OFF.'
    Changes  = @('service Spooler -> Disabled (stopped)')
    IsOn     = { -not (Test-L3SvcDisabled 'Spooler') }
    TurnOff  = { param($Id) Set-L3Service $Id 'Spooler' 'Disabled' -Stop }
    Defaults = { Set-L3Service $null 'Spooler' 'Automatic'; Start-Service Spooler -ErrorAction SilentlyContinue }
}

# ---------------------------------------------------------------- Windows Search
Register-L3Tweak @{
    Id       = 'toggle.search'
    Category = 'toggles'
    Name     = 'Search Indexing'
    Desc     = 'OFF stops the indexer that constantly scans your drives in the background (disk + CPU spikes). Start menu still finds apps.'
    Warning  = 'File search in Explorer and Outlook becomes slower.'
    Changes  = @('service WSearch -> Disabled (stopped)')
    IsOn     = { -not (Test-L3SvcDisabled 'WSearch') }
    TurnOff  = { param($Id) Set-L3Service $Id 'WSearch' 'Disabled' -Stop }
    Defaults = { Set-L3Service $null 'WSearch' 'AutomaticDelayed'; Start-Service WSearch -ErrorAction SilentlyContinue }
}

# ---------------------------------------------------------------- Xbox services
$xboxSvcs = 'XblAuthManager', 'XblGameSave', 'XboxNetApiSvc', 'XboxGipSvc'
Register-L3Tweak @{
    Id       = 'toggle.xbox'
    Category = 'toggles'
    Name     = 'Xbox Services'
    Desc     = 'OFF disables Xbox Live sign-in, cloud saves, Xbox networking and accessory services.'
    Warning  = 'BREAKS games from the Xbox app / Game Pass (e.g. Call of Duty via Xbox app) and Xbox controllers. Leave ON if you use them.'
    Changes  = @(
        'service XblAuthManager -> Disabled',
        'service XblGameSave -> Disabled',
        'service XboxNetApiSvc -> Disabled',
        'service XboxGipSvc (accessories) -> Disabled'
    )
    IsOn     = { -not (Test-L3SvcDisabled 'XblAuthManager') }
    TurnOff  = { param($Id) foreach ($s in $xboxSvcs) { Set-L3Service $Id $s 'Disabled' -Stop } }
    Defaults = { foreach ($s in $xboxSvcs) { Set-L3Service $null $s 'Manual' } }
}
