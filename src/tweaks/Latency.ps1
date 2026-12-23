# lagk3u optimizer - LATENCY
# Scheduler, MMCSS, timer and power settings that change how fast Windows reacts.

$prioCtl   = 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'
$mmcss     = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
$mmGames   = "$mmcss\Tasks\Games"
$kernelKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel'
$usbSub    = '2a737441-1930-4402-8d77-b2bebba308a3'; $usbSet = '48e6b7a6-50f5-4782-a5d4-53bb8f07e226'   # USB selective suspend
$cpuSub    = '54533251-82be-4824-96c1-47b60b740d00'; $parkSet = '0cc5b647-c1df-4637-891a-dec35c318583'  # min unparked cores %
$ultimate  = 'e9a42b02-d5df-448d-aa00-03f14749eb61'

Register-L3Tweak @{
    Id = 'lat.priosep'; Category = 'latency'; Type = 'Tweak'; Level = 'gaming'
    Name = 'CPU scheduler: favour the active window'
    Desc = 'Win32PrioritySeparation 0x26: short, variable time slices and a 3x boost for the window you are using. The game gets the CPU back faster than background programs.'
    Changes = @("$prioCtl\Win32PrioritySeparation = 0x26 (38). Windows default: 2")
    IsOn = { (Get-L3RegValue $prioCtl 'Win32PrioritySeparation') -eq 38 }
    Apply = { param($Id) Set-L3Reg $Id $prioCtl 'Win32PrioritySeparation' 38 }
    Defaults = { Set-L3Reg $null $prioCtl 'Win32PrioritySeparation' 2 }
}

Register-L3Tweak @{
    Id = 'lat.sysresp'; Category = 'latency'; Type = 'Tweak'; Level = 'gaming'
    Name = 'MMCSS: less CPU reserved for background'
    Desc = 'By default the multimedia scheduler reserves 20% of CPU time for low-priority work. 10 is the lowest value Windows accepts: more CPU time for games and audio.'
    Changes = @("$mmcss\SystemResponsiveness = 10 (default 20)")
    IsOn = { (Get-L3RegValue $mmcss 'SystemResponsiveness') -eq 10 }
    Apply = { param($Id) Set-L3Reg $Id $mmcss 'SystemResponsiveness' 10 }
    Defaults = { Set-L3Reg $null $mmcss 'SystemResponsiveness' 20 }
}

Register-L3Tweak @{
    Id = 'lat.mmgames'; Category = 'latency'; Type = 'Tweak'; Level = 'gaming'
    Name = 'MMCSS "Games" task: high priority'
    Desc = 'Raises the priority Windows gives to threads registered as "Games" in the multimedia scheduler (GPU priority 8, CPU priority 6, high I/O). Only affects games/engines that register with MMCSS, but costs nothing for the others.'
    Changes = @("$mmGames\GPU Priority = 8", "$mmGames\Priority = 6", "$mmGames\Scheduling Category = High", "$mmGames\SFIO Priority = High")
    IsOn = { (Get-L3RegValue $mmGames 'GPU Priority') -eq 8 -and (Get-L3RegValue $mmGames 'Priority') -eq 6 -and (Get-L3RegValue $mmGames 'Scheduling Category') -eq 'High' -and (Get-L3RegValue $mmGames 'SFIO Priority') -eq 'High' }
    Apply = {
        param($Id)
        Set-L3Reg $Id $mmGames 'GPU Priority' 8
        Set-L3Reg $Id $mmGames 'Priority' 6
        Set-L3Reg $Id $mmGames 'Scheduling Category' 'High' 'String'
        Set-L3Reg $Id $mmGames 'SFIO Priority' 'High' 'String'
    }
    Defaults = {
        Set-L3Reg $null $mmGames 'GPU Priority' 8
        Set-L3Reg $null $mmGames 'Priority' 2
        Set-L3Reg $null $mmGames 'Scheduling Category' 'Medium' 'String'
        Set-L3Reg $null $mmGames 'SFIO Priority' 'Normal' 'String'
    }
}

Register-L3Tweak @{
    Id = 'lat.timer'; Category = 'latency'; Type = 'Tweak'; Level = 'gaming'; WarnShort = 'Slightly more power use'
    Name = 'Global timer resolution (Windows 11)'
    Desc = 'Since Windows 10 2004, a high timer resolution asked by one app (game, Discord) no longer applies to the others. This restores the old global behaviour, so frame pacing / sleep timing stays precise in every program.'
    Warning = 'A little more power use. Takes effect after a restart.'
    Changes = @("$kernelKey\GlobalTimerResolutionRequests = 1")
    Skip = { if (-not (Test-L3Win11)) { '~Only Windows 11 supports this.' } }
    IsOn = { (Get-L3RegValue $kernelKey 'GlobalTimerResolutionRequests') -eq 1 }
    Apply = { param($Id) Set-L3Reg $Id $kernelKey 'GlobalTimerResolutionRequests' 1 }
    Defaults = { Remove-L3Reg $null $kernelKey 'GlobalTimerResolutionRequests' }
}

Register-L3Tweak @{
    Id = 'lat.usb'; Category = 'latency'; Type = 'Tweak'; Level = 'safe'
    Name = 'USB selective suspend: off'
    Desc = 'Windows can put idle USB ports to sleep. Waking the mouse/keyboard/headset port adds delay and can cause missed inputs or audio crackle.'
    Changes = @('power plan: USB settings > USB selective suspend = Disabled (plugged in + battery)')
    IsOn = { $v = Get-L3PowerValue $usbSub $usbSet; $v -and $v[0] -eq 0 -and $v[1] -eq 0 }
    Apply = { param($Id) Set-L3PowerValue $Id $usbSub $usbSet 0 }
    Defaults = { Set-L3PowerValue $null $usbSub $usbSet 1 }
}

Register-L3Tweak @{
    Id = 'lat.parking'; Category = 'latency'; Type = 'Tweak'; Level = 'gaming'
    Name = 'CPU core parking: off (plugged in)'
    Desc = 'Windows "parks" (sleeps) CPU cores when load is low. Waking a parked core when the game suddenly needs it costs time = stutter. This keeps all cores ready while on the charger; battery behaviour is unchanged.'
    Changes = @('power plan: Processor > minimum unparked cores = 100% (plugged in only)')
    IsOn = { $v = Get-L3PowerValue $cpuSub $parkSet; $v -and $v[0] -eq 100 }
    Apply = { param($Id) Set-L3PowerValue $Id $cpuSub $parkSet 100 -AcOnly }
    Defaults = { Set-L3PowerValue $null $cpuSub $parkSet 10 -AcOnly }
}

Register-L3Tweak @{
    Id = 'lat.plan'; Category = 'latency'; Type = 'Choice'; Level = 'gaming'
    Name = 'Power plan'
    Desc = 'The power plan decides how fast the CPU ramps up. "Ultimate Performance" keeps it at full speed (best for desktops / laptops on the charger). Custom OS plans (e.g. Atlas Power Scheme) are already tuned.'
    Warning = 'Ultimate Performance on battery drains a laptop fast.'
    Changes = @('powercfg /setactive <plan>', 'ULTIMATE: powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61')
    Options = {
        $o = [ordered]@{}
        foreach ($p in Get-L3Plans) { if (-not $o.Contains($p.Name)) { $o[$p.Name] = $p.Guid } }
        if (-not (Get-L3Plans | Where-Object { $_.Name -match 'Ultimate|lagk3u' })) { $o['+ ULTIMATE PERFORMANCE'] = 'new' }
        $o
    }
    GetChoice = { (Get-L3Plans | Where-Object Active | Select-Object -First 1).Name }
    SetChoice = {
        param($Id, $Choice)
        if ($Choice -like '+*') {
            $out = powercfg -duplicatescheme $ultimate 2>&1 | Out-String
            $m = [regex]::Match($out, '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
            if (-not $m.Success) { Write-L3Log "  FAIL creating Ultimate Performance: $out"; return }
            powercfg /changename $m.Value 'lagk3u Ultimate Performance' | Out-Null
            Write-L3Log '  created plan "lagk3u Ultimate Performance"'
            Set-L3Plan $Id $m.Value
        } else {
            $p = Get-L3Plans | Where-Object { $_.Name -eq $Choice } | Select-Object -First 1
            if ($p) { Set-L3Plan $Id $p.Guid }
        }
    }
}

# ---------------------------------------------------------------- everyday safe basics
$serKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'
Register-L3Tweak @{
    Id = 'lat.startupdelay'; Category = 'latency'; Type = 'Tweak'; Level = 'safe'
    Name = 'No startup delay for your apps'
    Desc = 'After you sign in, Windows waits about 10 seconds before it starts the apps in your startup list. Off = they start right away, so the PC is ready sooner.'
    Changes = @("$serKey\StartupDelayInMSec = 0", "$serKey\WaitForIdleState = 0")
    IsOn = { (Get-L3RegValue $serKey 'StartupDelayInMSec') -eq 0 }
    Apply = { param($Id) Set-L3Reg $Id $serKey 'StartupDelayInMSec' 0; Set-L3Reg $Id $serKey 'WaitForIdleState' 0 }
    Defaults = { Remove-L3Reg $null $serKey 'StartupDelayInMSec'; Remove-L3Reg $null $serKey 'WaitForIdleState' }
}

Register-L3Tweak @{
    Id = 'lat.menudelay'; Category = 'latency'; Type = 'Tweak'; Level = 'safe'
    Name = 'Faster menus (100 ms instead of 400 ms)'
    Desc = 'Sub-menus (right-click "More options", Start, classic menus) wait 400 ms before they open. 100 ms makes the whole desktop feel snappier, without menus opening by accident.'
    Changes = @('HKCU\Control Panel\Desktop\MenuShowDelay = 100 (default 400)')
    IsOn = { $v = Get-L3RegValue 'HKCU:\Control Panel\Desktop' 'MenuShowDelay'; $null -ne $v -and [int]$v -le 100 }
    Apply = { param($Id) Set-L3Reg $Id 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' '100' 'String' }
    Defaults = { Set-L3Reg $null 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' '400' 'String' }
}

$pwrSM = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power'
Register-L3Tweak @{
    Id = 'lat.faststartup'; Category = 'latency'; Type = 'Tweak'; Level = 'safe'; WarnShort = 'Boot 2-3 s slower'
    Name = 'Fast Startup off (Shut Down = real fresh start)'
    Desc = 'With Fast Startup, "Shut down" only half-sleeps Windows: drivers, memory leaks and stuck processes survive to the next day. Off = every shut down gives a clean start (the classic "it works after Restart but not after Shut down" problem disappears) and driver/update installs complete properly.'
    Warning = 'Booting from a full shut down takes a few seconds longer.'
    Changes = @("$pwrSM\HiberbootEnabled = 0")
    IsOn = { (Get-L3RegValue $pwrSM 'HiberbootEnabled') -eq 0 }
    Apply = { param($Id) Set-L3Reg $Id $pwrSM 'HiberbootEnabled' 0 }
    Defaults = { Set-L3Reg $null $pwrSM 'HiberbootEnabled' 1 }
}
