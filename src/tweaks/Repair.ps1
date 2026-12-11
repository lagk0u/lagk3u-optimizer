# lagk3u optimizer - REPAIR
# One-click fixes for common Windows problems. Each Script runs in a background runspace and
# returns text lines for the log. Only standard Windows tools are used.

$script:L3Repairs = @(
    [pscustomobject]@{
        Key = 'security'; Name = 'Windows Security app does not open'; Time = '~10 s'
        Desc = 'Re-registers the Windows Security app (SecHealthUI) and restarts its helper. Fixes the "You''ll need a new app to open this windowsdefender link" message and a blank Security window.'
        Runs = 'Get-AppxPackage Microsoft.SecHealthUI | Reset-AppxPackage / re-register manifest'
        Script = @'
$p = Get-AppxPackage -AllUsers Microsoft.SecHealthUI -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $p) { 'Windows Security app package not found (removed?). Reinstall it with: winget install 9P7KNL5RWT25' ; return }
try { $p | Reset-AppxPackage -ErrorAction Stop; 'app reset done' } catch { 'reset not available, re-registering' }
Add-AppxPackage -DisableDevelopmentMode -Register (Join-Path $p.InstallLocation 'AppxManifest.xml') -ErrorAction SilentlyContinue
Get-Process SecHealthUI -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
'Windows Security re-registered. Open it from Start to check.'
'@
    }
    [pscustomobject]@{
        Key = 'store'; Name = 'Microsoft Store broken / downloads stuck'; Time = '~20 s'
        Desc = 'Clears the Store cache, re-registers the Store app and makes sure its install service can start.'
        Runs = 'wsreset -i, re-register Microsoft.WindowsStore, InstallService -> Manual'
        Script = @'
Get-Process WinStore.App -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Process wsreset.exe -ArgumentList '-i' -Wait -WindowStyle Hidden -ErrorAction SilentlyContinue
Get-AppxPackage -AllUsers Microsoft.WindowsStore | ForEach-Object { Add-AppxPackage -DisableDevelopmentMode -Register (Join-Path $_.InstallLocation 'AppxManifest.xml') -ErrorAction SilentlyContinue }
$s = Get-Service InstallService -ErrorAction SilentlyContinue
if ($s.StartType -eq 'Disabled') { 'NOTE: the Store is turned OFF in TOGGLES. Turn it ON there.' } else { 'Store cache cleared and app re-registered.' }
'@
    }
    [pscustomobject]@{
        Key = 'xbox'; Name = 'Xbox app / Game Pass: games will not install, update or launch'; Time = '~30 s'
        Desc = 'Restarts Gaming Services, clears the Store cache and re-registers the Xbox app, Xbox sign-in and Gaming Services. Fixes stuck "Install" buttons, error 0x80073D26-style install errors and Game Pass games that will not start. Opens the Store page of Gaming Services if it is missing.'
        Runs = 'restart GamingServices(Net), wsreset -i, re-register Microsoft.GamingApp / GamingServices / XboxIdentityProvider'
        Script = @'
Get-Process XboxPcApp, XboxPcAppFT, XboxPcTray -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
foreach ($s in 'GamingServices', 'GamingServicesNet') { if (Get-Service $s -ErrorAction SilentlyContinue) { Restart-Service $s -Force -ErrorAction SilentlyContinue; "restarted $s" } }
Start-Process wsreset.exe -ArgumentList '-i' -Wait -WindowStyle Hidden -ErrorAction SilentlyContinue; 'Store cache cleared'
foreach ($n in 'Microsoft.GamingApp', 'Microsoft.GamingServices', 'Microsoft.XboxIdentityProvider', 'Microsoft.Xbox.TCUI') {
    Get-AppxPackage -AllUsers -Name $n -ErrorAction SilentlyContinue | ForEach-Object { Add-AppxPackage -DisableDevelopmentMode -Register (Join-Path $_.InstallLocation 'AppxManifest.xml') -ErrorAction SilentlyContinue; "re-registered $n" }
}
if (-not (Get-AppxPackage -AllUsers -Name Microsoft.GamingServices -ErrorAction SilentlyContinue)) { Start-Process 'ms-windows-store://pdp/?productid=9MWPM2CQNLHN'; 'Gaming Services is missing: its Store page is open, press Get / Install.' }
if ((Get-Service XblAuthManager -ErrorAction SilentlyContinue).StartType -eq 'Disabled') { 'NOTE: Xbox Services are turned OFF in TOGGLES: turn them ON for Game Pass.' }
'Done. Open the Xbox app again.'
'@
    }
    [pscustomobject]@{
        Key = 'wu'; Name = 'Windows Update errors / stuck downloads'; Time = '~30 s'
        Desc = 'The classic Windows Update reset: stops its services, renames the download store and the signature catalog (Windows rebuilds both), starts the services again.'
        Runs = 'stop wuauserv/bits/cryptsvc/msiserver, rename SoftwareDistribution + catroot2, start again'
        Script = @'
$svcs = 'wuauserv', 'bits', 'cryptsvc', 'msiserver'
$was = @(Get-Service $svcs -ErrorAction SilentlyContinue | Where-Object Status -eq 'Running' | ForEach-Object Name)
Stop-Service $svcs -Force -ErrorAction SilentlyContinue
$stamp = Get-Date -Format 'yyyyMMddHHmmss'
foreach ($d in "$env:windir\SoftwareDistribution", "$env:windir\System32\catroot2") {
    if (Test-Path $d) { try { Rename-Item $d "$(Split-Path $d -Leaf).old.$stamp" -ErrorAction Stop; "renamed $d" } catch { "could not rename $d (in use)" } }
}
foreach ($s in $was + 'cryptsvc') { Start-Service $s -ErrorAction SilentlyContinue }
if ((Get-Service wuauserv).StartType -eq 'Disabled') { 'NOTE: Windows Update is turned OFF in TOGGLES.' }
'Windows Update reset done. Check for updates again.'
'@
    }
    [pscustomobject]@{
        Key = 'net'; Name = 'Internet problems (DNS / Winsock / TCP-IP reset)'; Time = '~10 s, then restart'
        Desc = 'Flushes the DNS cache and resets Winsock and the TCP/IP stack to defaults. Fixes "connected, no internet" after VPNs, proxies or broken network software. lagk3u network tweaks are applied again afterwards from the NETWORK tab if you want them.'
        Runs = 'ipconfig /flushdns, netsh winsock reset, netsh int ip reset'
        Script = @'
ipconfig /flushdns | Out-Null; 'DNS cache flushed'
netsh winsock reset | Out-Null; 'Winsock reset'
netsh int ip reset | Out-Null; 'TCP/IP reset'
'RESTART Windows to finish the network reset.'
'@
    }
    [pscustomobject]@{
        Key = 'sfc'; Name = 'Check + repair system files (SFC)'; Time = '5-15 min'
        Desc = 'System File Checker compares every protected Windows file with the original and replaces damaged ones. First thing to run after crashes, blue screens or strange errors.'
        Runs = 'sfc /scannow'
        Script = @'
$o = (& sfc.exe /scannow | Out-String) -replace "`0", ''
$l = ($o -split "`r?`n" | Where-Object { $_.Trim() }) | Select-Object -Last 3
$l
'@
    }
    [pscustomobject]@{
        Key = 'dism'; Name = 'Repair the Windows image (DISM)'; Time = '10-20 min, needs internet'
        Desc = 'Repairs the component store SFC uses as its source. Run it when SFC says it found errors it could not fix, then run SFC again.'
        Runs = 'DISM /Online /Cleanup-Image /RestoreHealth'
        Script = @'
$o = & dism.exe /Online /Cleanup-Image /RestoreHealth 2>&1 | Out-String
($o -split "`r?`n" | Where-Object { $_.Trim() }) | Select-Object -Last 2
if ($LASTEXITCODE -ne 0) { "DISM exit code $LASTEXITCODE (Windows Update must be ON to download repair files)" }
'@
    }
    [pscustomobject]@{
        Key = 'explorer'; Name = 'Taskbar / Start / icons frozen or wrong'; Time = '~5 s'
        Desc = 'Restarts Explorer, Start and Search, and rebuilds the icon cache. Fixes blank icons, a frozen taskbar or a Start menu that does not open.'
        Runs = 'restart explorer, StartMenuExperienceHost, SearchHost; delete iconcache*.db'
        Script = @'
Get-Process explorer, StartMenuExperienceHost, SearchHost, ShellExperienceHost -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 800
Get-ChildItem "$env:LOCALAPPDATA\Microsoft\Windows\Explorer" -Filter 'iconcache*.db' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
Remove-Item "$env:LOCALAPPDATA\IconCache.db" -Force -ErrorAction SilentlyContinue
if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
'Explorer, Start and Search restarted; icon cache rebuilt.'
'@
    }
    [pscustomobject]@{
        Key = 'audio'; Name = 'No sound / audio crackling'; Time = '~5 s'
        Desc = 'Restarts the Windows audio services (the usual fix for "no sound" without rebooting).'
        Runs = 'restart Audiosrv + AudioEndpointBuilder'
        Script = @'
Restart-Service AudioEndpointBuilder -Force -ErrorAction SilentlyContinue
Start-Service Audiosrv -ErrorAction SilentlyContinue
"audio services: $((Get-Service Audiosrv).Status)"
'@
    }
    [pscustomobject]@{
        Key = 'time'; Name = 'Clock wrong / time out of sync'; Time = '~5 s'
        Desc = 'Forces a time sync with the Windows time server. A wrong clock breaks HTTPS sites, game logins and anti-cheat.'
        Runs = 'w32tm /resync'
        Script = @'
$t = Get-Service W32Time -ErrorAction SilentlyContinue
if ($t.StartType -eq 'Disabled') { Set-Service W32Time -StartupType Manual }
Start-Service W32Time -ErrorAction SilentlyContinue
(& w32tm.exe /resync /force 2>&1 | Out-String).Trim()
'@
    }
)
