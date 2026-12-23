# lagk3u - tests of the internet safety features. Uses a temporary data folder and only a harmless
# test registry key, fake netsh / ipconfig and a fake "is there internet" answer: the PC is not changed.
$tmp = Join-Path $env:TEMP "l3nettest-$PID"; New-Item -ItemType Directory -Force $tmp | Out-Null
$env:ProgramData = $tmp
$Root = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'src'
. "$Root\core\Health.ps1"; . Import-L3AllTweaks $Root
$script:bad = 0
function Check($name, $ok) { if (-not $ok) { $script:bad++ }; "{0}  {1}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $name }
$key = 'HKCU:\Software\lagk3u-test'
function Seed($id) { New-Item $key -Force | Out-Null; New-ItemProperty $key x -Value 1 -Force | Out-Null; Set-L3Reg $id $key 'x' 2 }
function Val { (Get-ItemProperty $key).x }
$script:calls = @()
function netsh { $script:calls += "netsh $args"; $global:LASTEXITCODE = 0 }
function ipconfig { $script:calls += "ipconfig $args" }
function Enable-NetAdapter { $script:calls += 'enable' }
$script:online = $true
function Test-L3Internet { $script:online }

# 1. no adapter restart any more
$src = Get-ChildItem "$Root" -Recurse -Filter *.ps1 | Select-String -Pattern 'Restart-NetAdapter|Disable-NetAdapter'
Check 'the program never restarts or disables a network card' (-not $src)

# 2. safety net
Seed 'net.throttle'
Set-L3Setting 'NetCheck' (Get-L3BootTime).ToString('o')
$script:online = $false
Check 'same boot: nothing is undone' ((-not (Invoke-L3NetCheck 1)) -and (Val) -eq 2)
Set-L3Setting 'NetCheck' (Get-L3BootTime).AddHours(-5).ToString('o')
$script:online = $true
Check 'after a restart, internet OK: tweaks stay' ((-not (Invoke-L3NetCheck 1)) -and (Val) -eq 2 -and -not (Get-L3Setting 'NetCheck' ''))
Set-L3Setting 'NetCheck' (Get-L3BootTime).AddHours(-5).ToString('o')
$script:online = $false
Check 'after a restart, NO internet: network tweaks undone' ((Invoke-L3NetCheck 1) -and (Val) -eq 1 -and -not (Test-L3HasBackup 'net.throttle'))

# 3. retired tweaks and bad old values
Seed 'eth.im'; Seed 'gaming.gamemode'
$f = @(Repair-L3Unsafe)
Check 'retired tweak is undone' ((Val) -eq 1 -or -not (Test-L3HasBackup 'eth.im'))
Check 'other tweaks keep their backup' (Test-L3HasBackup 'gaming.gamemode')
$script:calls = @()
Add-L3BackupEntry 'net.tcp' @{ Kind = 'Tcp'; Path = 'tcp'; Name = 'rss'; Value = 'enabled' }
Add-L3BackupEntry 'net.tcp' @{ Kind = 'Tcp'; Path = 'tcp'; Name = 'initialrto'; Value = '1000' }
Add-L3BackupEntry 'net.tcp' @{ Kind = 'Tcp'; Path = 'tcp'; Name = 'maxsynretransmissions'; Value = '4' }
$f = @(Repair-L3Unsafe)
Check 'old TCP values restored (1000 / 4)' (($script:calls -match 'initialrto=1000') -and ($script:calls -match 'maxsynretransmissions=4'))
Check 'the good TCP part stays applied' (@((Get-L3Backup)['net.tcp']).Count -eq 1)
Check 'second run finds nothing' (@(Repair-L3Unsafe).Count -eq 0)
$rt = $script:L3Tweaks | Where-Object Id -eq 'eth.flow'
Check 'retired tweak cannot be applied' (-not (Invoke-L3Apply $rt))

# 4. graphics cards for HAGS
$h = $script:L3Tweaks | Where-Object Id -eq 'gaming.hags'
foreach ($g in @(@('NVIDIA GeForce GTX 970', $true), @('NVIDIA GeForce GT 730', $true), @('NVIDIA GeForce GTX 1060 6GB', $false), @('NVIDIA GeForce GTX 1650', $false), @('Intel(R) UHD Graphics | NVIDIA GeForce RTX 3060 Laptop GPU', $false), @('Radeon RX 580 Series', $true), @('AMD Radeon RX 6600', $false))) {
    $script:L3Gpus = $g[0]; Check "HAGS on $($g[0]): skip=$($g[1])" ([bool](Get-L3SkipReason $h) -eq $g[1])
}

# 4b. other hardware / Windows versions
$tw = @{}; foreach ($t in $script:L3Tweaks) { $tw[$t.Id] = $t }
$script:L3Build = 19045
Check 'Windows 10: timer + windowed games skipped' ((Get-L3SkipReason $tw['lat.timer']) -and (Get-L3SkipReason $tw['gaming.windowed']))
$script:L3Build = 26200
Check 'Windows 11: timer + windowed games allowed' (-not (Get-L3SkipReason $tw['lat.timer']) -and -not (Get-L3SkipReason $tw['gaming.windowed']))
$script:L3Hdd = $true;  Check 'Windows on HDD: SysMain stays on' ([bool](Get-L3SkipReason $tw['svc.sysmain']))
$script:L3Hdd = $false; Check 'Windows on SSD: SysMain tweak allowed' (-not (Get-L3SkipReason $tw['svc.sysmain']))
$script:L3AoAc = $true;  Check 'Modern Standby laptop: card + USB power tweaks skipped' ((Get-L3SkipReason $tw['net.power']) -and (Get-L3SkipReason $tw['usb.power']))
$script:L3AoAc = $false; Check 'normal PC: card + USB power tweaks allowed' (-not (Get-L3SkipReason $tw['net.power']) -and -not (Get-L3SkipReason $tw['usb.power']))
function Nic($card, $keys) { foreach ($k in 'wifi', 'ethernet') { $script:L3NicProps[$k] = @{ At = Get-Date; Card = $card; Keys = $keys } } }
Nic 'MediaTek Wi-Fi 6 MT7921' @('RoamAggressiveness', 'MIMOPowerSaveMode')
Check 'MediaTek Wi-Fi: Intel-only values skipped' ((Get-L3SkipReason $tw['wifi.roam']) -and (Get-L3SkipReason $tw['wifi.mimo']) -and (Get-L3SkipReason $tw['wifi.coalesce']))
Nic 'Intel(R) Wi-Fi 6 AX201' @('RoamAggressiveness', 'MIMOPowerSaveMode', '*PacketCoalescing')
Check 'Intel Wi-Fi: allowed' (-not (Get-L3SkipReason $tw['wifi.roam']) -and -not (Get-L3SkipReason $tw['wifi.mimo']) -and -not (Get-L3SkipReason $tw['wifi.coalesce']))
function Get-CimInstance { [pscustomobject]@{ Name = 'AMD Radeon RX 6600' } }
Check 'AMD graphics card: no NVIDIA settings' (-not (Test-L3Nvidia))
Remove-Item function:Get-CimInstance

# 5. repair button
Seed 'net.throttle'; $script:calls = @(); $script:online = $false
$o = @(Repair-L3Internet); $o | ForEach-Object { "      $_" }
Check 'repair: tweaks undone + resets done' ((Val) -eq 1 -and ($script:calls -match 'winsock reset') -and ($script:calls -match 'flushdns') -and $o[-1] -match 'RESTART')

Remove-Item $key -Recurse -Force; Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
if ($script:bad) { "`n$script:bad FAILED" } else { "`nALL PASS" }
