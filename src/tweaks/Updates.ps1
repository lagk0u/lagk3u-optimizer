# lagk3u optimizer - UPDATES
# Safer alternative to turning Windows Update off. Not part of the presets (your choice).

$wuPol = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
$auPol = "$wuPol\AU"

Register-L3Tweak @{
    Id = 'wu.drivers'; Category = 'updates'; Type = 'Tweak'; Level = $null
    Name = 'No driver updates from Windows Update'
    Desc = 'Windows Update sometimes replaces your NVIDIA/AMD/Intel driver with an older or generic one (lower FPS, missing features). This keeps the drivers you installed. Security updates still come.'
    Warning = 'Update drivers yourself (SYSTEM tab checks NVIDIA for you).'
    Changes = @("$wuPol\ExcludeWUDriversInQualityUpdate = 1", 'HKLM\...\DriverSearching\SearchOrderConfig = 0')
    IsOn = { (Get-L3RegValue $wuPol 'ExcludeWUDriversInQualityUpdate') -eq 1 }
    Apply = {
        param($Id)
        Set-L3Reg $Id $wuPol 'ExcludeWUDriversInQualityUpdate' 1
        Set-L3Reg $Id 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching' 'SearchOrderConfig' 0
    }
    Defaults = { Remove-L3Reg $null $wuPol 'ExcludeWUDriversInQualityUpdate'; Set-L3Reg $null 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching' 'SearchOrderConfig' 1 }
}

Register-L3Tweak @{
    Id = 'wu.norestart'; Category = 'updates'; Type = 'Tweak'; Level = $null
    Name = 'Never restart by itself while you are logged in'
    Desc = 'Windows Update will not reboot the PC on its own while you are signed in (no more "your PC will restart" in the middle of a match). It waits for you to restart.'
    Changes = @("$auPol\NoAutoRebootWithLoggedOnUsers = 1", "$auPol\AUOptions = 3 (download automatically, you decide when to install)")
    IsOn = { (Get-L3RegValue $auPol 'NoAutoRebootWithLoggedOnUsers') -eq 1 }
    Apply = { param($Id) Set-L3Reg $Id $auPol 'NoAutoRebootWithLoggedOnUsers' 1; Set-L3Reg $Id $auPol 'AUOptions' 3 }
    Defaults = { Remove-L3Reg $null $auPol 'NoAutoRebootWithLoggedOnUsers'; Remove-L3Reg $null $auPol 'AUOptions' }
}

Register-L3Tweak @{
    Id = 'wu.shield'; Category = 'updates'; Type = 'Tweak'; Level = $null
    Name = 'Shield mode: security now, big updates later'
    Desc = 'Security/quality updates arrive normally (4 days later, after early bugs are found). Big feature updates (24H2 -> 25H2 ...) wait 1 year, so a new version cannot surprise you or break your tweaks. Much safer than turning updates off.'
    Warning = 'Works fully on Pro / Enterprise / Education. Windows Home may ignore the delays (the other two cards work on Home).'
    Changes = @("$wuPol\DeferFeatureUpdates = 1, DeferFeatureUpdatesPeriodInDays = 365", "$wuPol\DeferQualityUpdates = 1, DeferQualityUpdatesPeriodInDays = 4")
    IsOn = { (Get-L3RegValue $wuPol 'DeferFeatureUpdates') -eq 1 -and (Get-L3RegValue $wuPol 'DeferFeatureUpdatesPeriodInDays') -eq 365 }
    Apply = {
        param($Id)
        Set-L3Reg $Id $wuPol 'DeferFeatureUpdates' 1; Set-L3Reg $Id $wuPol 'DeferFeatureUpdatesPeriodInDays' 365
        Set-L3Reg $Id $wuPol 'DeferQualityUpdates' 1; Set-L3Reg $Id $wuPol 'DeferQualityUpdatesPeriodInDays' 4
    }
    Defaults = { foreach ($n in 'DeferFeatureUpdates', 'DeferFeatureUpdatesPeriodInDays', 'DeferQualityUpdates', 'DeferQualityUpdatesPeriodInDays') { Remove-L3Reg $null $wuPol $n } }
}
