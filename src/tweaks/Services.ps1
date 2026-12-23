# lagk3u optimizer - SERVICES
# Only services that almost nobody needs. Turned off = they no longer start or use memory.
# Core Windows services are never touched.

$unusedSvcs = [ordered]@{
    'MapsBroker'     = 'Downloaded Maps Manager (offline maps)'
    'Fax'            = 'Fax'
    'RetailDemo'     = 'Retail Demo (shop display mode)'
    'RemoteRegistry' = 'Remote Registry (lets others edit your registry over the network)'
    'WMPNetworkSvc'  = 'Windows Media Player network sharing'
    'wisvc'          = 'Windows Insider service'
    'PhoneSvc'       = 'Telephony state for phone apps'
    'lfsvc'          = 'Geolocation (apps asking where you are)'
}
Register-L3Tweak @{
    Id = 'svc.unused'; Category = 'services'; Type = 'Tweak'; Level = 'safe'; WarnShort = 'Location features turn off'
    Name = 'Services nobody uses: off'
    Desc = 'Offline maps, fax, shop demo mode, remote registry, media sharing, Insider, phone telephony, geolocation. Each one is a process that can wake up and use RAM/CPU for nothing.'
    Warning = 'Location-based features (weather location, Find my device) stop until you turn this off again.'
    Changes = @($unusedSvcs.Keys | ForEach-Object { "service $_ ($($unusedSvcs[$_])) -> Disabled" })
    IsOn = {
        $present = @($unusedSvcs.Keys | Where-Object { Get-L3SvcStart $_ })
        $present.Count -gt 0 -and -not ($present | Where-Object { -not (Test-L3SvcDisabled $_) })
    }
    Apply = { param($Id) foreach ($s in $unusedSvcs.Keys) { Set-L3Service $Id $s 'Disabled' -Stop } }
    Defaults = { foreach ($s in $unusedSvcs.Keys) { Set-L3Service $null $s 'Manual' } }
}

# Browser/app updaters: the scheduled task still updates them, the always-on service is not needed.
$updaterSvcs = 'edgeupdate', 'edgeupdatem', 'brave', 'bravem', 'GoogleUpdaterService', 'GoogleUpdaterInternalService', 'gupdate', 'gupdatem', 'MozillaMaintenance'
Register-L3Tweak @{
    Id = 'svc.updaters'; Category = 'services'; Type = 'Tweak'; Level = 'safe'
    Name = 'Browser updater services: on demand'
    Desc = 'Edge / Chrome / Brave / Firefox install updater services that start with Windows. Set to Manual they only run when the browser or its update task needs them; browsers still update.'
    Changes = @('services edgeupdate, Chrome/Google updater, Brave updater, Mozilla Maintenance -> Manual (only those installed)')
    IsOn = {
        $present = @($updaterSvcs | ForEach-Object { Get-Service -Name "$_*" -ErrorAction SilentlyContinue } | Where-Object { $_ })
        $present.Count -gt 0 -and -not ($present | Where-Object { $_.StartType -eq 'Automatic' })
    }
    Apply = {
        param($Id)
        foreach ($s in @($updaterSvcs | ForEach-Object { Get-Service -Name "$_*" -ErrorAction SilentlyContinue } | Where-Object { $_.StartType -eq 'Automatic' })) {
            Set-L3Service $Id $s.Name 'Manual'
        }
    }
    Defaults = { foreach ($s in 'edgeupdate', 'brave') { Set-L3Service $null $s 'AutomaticDelayed' } }
}

Register-L3Tweak @{
    Id = 'svc.sysmain'; Category = 'services'; Type = 'Tweak'; Level = 'gaming'; WarnShort = 'Keep it ON if Windows is on an HDD'
    Name = 'SysMain (Superfetch): off'
    Desc = 'SysMain preloads apps into RAM and reorganises memory in the background. On an SSD the gain is tiny, while its background disk/CPU work can cause stutters during games.'
    Warning = 'If Windows is on a hard disk (HDD), keep it ON: apps would start slower.'
    Changes = @('service SysMain -> Disabled')
    Skip = { if (Test-L3SystemHdd) { 'Windows is on a hard disk (HDD): without SysMain apps would start slower.' } }
    IsOn = { Test-L3SvcDisabled 'SysMain' }
    Apply = { param($Id) Set-L3Service $Id 'SysMain' 'Disabled' -Stop }
    Defaults = { Set-L3Service $null 'SysMain' 'Automatic'; Start-Service SysMain -ErrorAction SilentlyContinue }
}

# Browsers keep running (or pre-load) after you close them, to open faster: RAM + CPU used all day.
$brPol = [ordered]@{
    'HKLM:\SOFTWARE\Policies\Microsoft\Edge'           = @('BackgroundModeEnabled', 'StartupBoostEnabled')
    'HKLM:\SOFTWARE\Policies\Google\Chrome'            = @('BackgroundModeEnabled')
    'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave'      = @('BackgroundModeEnabled')
}
Register-L3Tweak @{
    Id = 'svc.browserbg'; Category = 'services'; Type = 'Tweak'; Level = 'safe'
    Name = 'Browsers stop running after you close them'
    Desc = 'Edge, Chrome and Brave keep running in the background after you close them (and Edge even pre-loads at sign-in) so they open a bit faster. Off = closed means closed: that RAM and CPU go back to your games.'
    Changes = @($brPol.Keys | ForEach-Object { $k = $_; $brPol[$k] | ForEach-Object { "$k\$_ = 0" } })
    IsOn = {
        $ok = $true
        foreach ($k in $brPol.Keys) { foreach ($n in $brPol[$k]) { if ((Get-L3RegValue $k $n) -ne 0) { $ok = $false } } }
        $ok
    }
    Apply = { param($Id) foreach ($k in $brPol.Keys) { foreach ($n in $brPol[$k]) { Set-L3Reg $Id $k $n 0 } } }
    Defaults = { foreach ($k in $brPol.Keys) { foreach ($n in $brPol[$k]) { Remove-L3Reg $null $k $n } } }
}
