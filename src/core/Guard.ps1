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
    [void](Invoke-L3NetCheck) # no internet after the restart = undo the network tweaks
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

# REPAIR > Internet problems. Works offline. Returns text lines for the log.
function Repair-L3Internet {
    $ok = Test-L3Internet
    "internet before: $(if ($ok) { 'working' } else { 'NOT working' })"
    $ids = @(Undo-L3Network)
    Set-L3Setting 'NetCheck' ''
    if ($ids.Count) { "lagk3u network tweaks undone: $($ids -join ', ')" } else { 'lagk3u has no network tweaks applied' }

    if (-not $ok) {
        foreach ($a in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object Status -eq 'Disabled')) {
            try { Enable-NetAdapter -Name $a.Name -Confirm:$false -ErrorAction Stop; "network card switched on: $($a.Name)" } catch { "could not switch on $($a.Name): $($_.Exception.Message)" }
        }
    }
    # service = its Windows start type (2 automatic, 3 manual); only touched when disabled
    $svcs = [ordered]@{ nsi = 2; Dhcp = 2; Dnscache = 2; NlaSvc = 2; netprofm = 3; WlanSvc = 2 }
    foreach ($s in $svcs.Keys) {
        $st = Get-L3SvcStart $s
        if (-not $st) { continue }
        if ($st.Start -eq 4) { if (Set-L3SvcStartRaw $s $svcs[$s] $null) { "service $s was disabled: turned on" } }
        Start-Service $s -ErrorAction SilentlyContinue
    }
    $w = Get-L3Adapter wifi
    if ($w) { & netsh wlan set autoconfig enabled=yes interface="$($w.Name)" 2>&1 | Out-Null }

    ipconfig /flushdns | Out-Null; 'DNS cache flushed'
    netsh winsock reset | Out-Null; 'Winsock reset'
    # the TCP/IP reset would delete a fixed IP address somebody typed in by hand
    $fixed = @(Get-NetIPInterface -AddressFamily IPv4 -Dhcp Disabled -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceAlias -notmatch 'Loopback' } |
               ForEach-Object { Get-NetIPAddress -InterfaceIndex $_.InterfaceIndex -AddressFamily IPv4 -PrefixOrigin Manual -ErrorAction SilentlyContinue })
    if ($fixed.Count) { "TCP/IP reset skipped: this PC has a fixed IP address ($($fixed[0].IPAddress))" }
    else { netsh int ip reset | Out-Null; 'TCP/IP reset' }
    $px = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
    if ((Get-L3RegValue $px 'ProxyEnable') -eq 1) { "NOTE: a proxy is on ($(Get-L3RegValue $px 'ProxyServer')). If you did not set it, turn it off in Settings > Network > Proxy." }
    'RESTART Windows to finish the network reset.'
}
