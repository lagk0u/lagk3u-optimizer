# lagk3u optimizer - TASKBAR
# Only settings that Windows itself has (Settings > Personalization > Taskbar, Settings > System > For developers).
# No Level: never part of a preset, because how the taskbar looks is a personal choice.

$tbKey    = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$tbSearch = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'
$tbDev    = "$tbKey\TaskbarDeveloperSettings"
$tbHide   = 'ShowTaskViewButton', 'TaskbarMn', 'ShowCopilotButton', 'ShowSecondsInSystemClock'

Register-L3Tweak @{
    Id = 'taskbar.clean'; Category = 'taskbar'; Type = 'Tweak'
    Name = 'Optimize taskbar: only your apps'
    Desc = 'Hides the search box, the Task View, Chat and Copilot buttons, and the seconds on the clock. More room for your apps. Search still works: press the Windows key and type. Task View: Win+Tab.'
    Changes = @("$tbSearch\SearchboxTaskbarMode = 0 (search box hidden)", "$tbKey\ShowTaskViewButton = 0", "$tbKey\TaskbarMn = 0 (Chat)",
                "$tbKey\ShowCopilotButton = 0", "$tbKey\ShowSecondsInSystemClock = 0")
    IsOn = {
        $on = (Get-L3RegValue $tbSearch 'SearchboxTaskbarMode') -eq 0
        foreach ($n in $tbHide) { if ((Get-L3RegValue $tbKey $n) -ne 0) { $on = $false } }
        $on
    }
    Apply = {
        param($Id)
        Set-L3Reg $Id $tbSearch 'SearchboxTaskbarMode' 0
        foreach ($n in $tbHide) { Set-L3Reg $Id $tbKey $n 0 }
        Write-L3Log '  if a button is still there: REPAIR > Taskbar, or sign out and in'
    }
    Defaults = {
        Remove-L3Reg $null $tbSearch 'SearchboxTaskbarMode'
        foreach ($n in $tbHide) { Remove-L3Reg $null $tbKey $n }
    }
}

Register-L3Tweak @{
    Id = 'taskbar.endtask'; Category = 'taskbar'; Type = 'Tweak'
    Name = 'End task with right-click'
    Desc = 'Adds "End task" to the right-click menu of every app on the taskbar. A frozen game or program closes at once, without opening Task Manager.'
    Skip = { if (-not (Test-L3Win11)) { '~Only Windows 11 has this setting.' } }
    Changes = @("$tbDev\TaskbarEndTask = 1")
    IsOn = { (Get-L3RegValue $tbDev 'TaskbarEndTask') -eq 1 }
    Apply = { param($Id) Set-L3Reg $Id $tbDev 'TaskbarEndTask' 1 }
    Defaults = { Remove-L3Reg $null $tbDev 'TaskbarEndTask' }
}

Register-L3Tweak @{
    Id = 'taskbar.left'; Category = 'taskbar'; Type = 'Tweak'
    Name = 'Start and icons on the left'
    Desc = 'Start stays in the corner, like in Windows 10, instead of moving every time an app opens or closes. Only a matter of taste: it does not change speed.'
    Skip = { if (-not (Test-L3Win11)) { '~Only Windows 11 has this setting.' } }
    Changes = @("$tbKey\TaskbarAl = 0")
    IsOn = { (Get-L3RegValue $tbKey 'TaskbarAl') -eq 0 }
    Apply = { param($Id) Set-L3Reg $Id $tbKey 'TaskbarAl' 0 }
    Defaults = { Remove-L3Reg $null $tbKey 'TaskbarAl' }
}
