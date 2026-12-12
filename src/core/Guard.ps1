# lagk3u optimizer - GUARD
# Windows updates, driver installs and apps sometimes put back settings you changed (a browser
# re-enables its updater, a mouse on another USB port gets default power settings...).
# The guard re-applies ONLY the tweaks you chose (the ones with a backup = currently applied by you).
# Tweaks you switched back yourself have no backup any more, so they are left alone.

$script:L3GuardTask = 'lagk3u guard'

# tweaks you applied that are no longer in place
function Get-L3Reverted {
    $store = Get-L3Backup
    foreach ($id in @($store.Keys)) {
        $t = $script:L3Tweaks | Where-Object Id -eq $id | Select-Object -First 1
        if (-not $t -or $t.Type -eq 'Choice' -or (Get-L3SkipReason $t)) { continue }
        $on = $null; try { $on = [bool](& $t.IsOn) } catch {}
        if ($null -eq $on) { continue }
        if (($t.Type -eq 'Tweak' -and -not $on) -or ($t.Type -eq 'Toggle' -and $on)) { $t }
    }
}

function Invoke-L3Guard {
    [void](Repair-L3Unsafe)   # first take back anything that turned out unsafe on this PC
    $fixed = @()
    foreach ($t in @(Get-L3Reverted)) {
        Write-L3Log "> guard: '$($t.Name)' was undone by Windows or an app, applying it again"
        try {
            if ($t.Type -eq 'Tweak') { [void](Invoke-L3Apply $t) } else { & $t.TurnOff $t.Id }
            $fixed += $t.Name
        } catch { Write-L3Log "  guard ERROR: $($_.Exception.Message)" }
    }
    Complete-L3Pending
    if (-not $fixed.Count) { Write-L3Log 'guard: all your tweaks are still in place' }
    $fixed
}

function Test-L3GuardTask { [bool](Get-ScheduledTask -TaskName $script:L3GuardTask -ErrorAction SilentlyContinue) }

# scheduled task: at every sign-in (1 minute later), hidden, as administrator
function Set-L3GuardTask([bool]$On, [string]$SrcRoot) {
    Unregister-ScheduledTask -TaskName $script:L3GuardTask -Confirm:$false -ErrorAction SilentlyContinue
    if (-not $On) { Write-L3Log '  guard: turned off'; return }
    $ps = Join-Path $env:windir 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $act = New-ScheduledTaskAction -Execute $ps -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$(Join-Path $SrcRoot 'lagk3u.ps1')`" -Guard"
    $trg = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
    $trg.Delay = 'PT1M'
    $prn = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Highest
    $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
    Register-ScheduledTask -TaskName $script:L3GuardTask -Action $act -Trigger $trg -Principal $prn -Settings $set -Description 'lagk3u optimizer: re-applies your tweaks if Windows or an app undid them' | Out-Null
    Write-L3Log '  guard: on (checks your tweaks at every sign-in)'
}
