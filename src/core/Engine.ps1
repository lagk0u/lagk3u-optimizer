# lagk3u optimizer - tweak engine
# Every change goes through these helpers. Each helper first records the ORIGINAL
# value under the tweak id (backup.json), so every tweak can be undone exactly.

$script:L3Data       = Join-Path $env:ProgramData 'lagk3u'
$script:L3BackupFile = Join-Path $script:L3Data 'backup.json'
$script:L3LogFile    = Join-Path $script:L3Data 'lagk3u.log'
$script:L3Tweaks     = New-Object System.Collections.ArrayList
$script:L3OnLog      = $null
New-Item -ItemType Directory -Force -Path $script:L3Data | Out-Null

# C# helpers (src\native\*.cs) are compiled once into a cached DLL, named after a hash of
# the sources, so starting the app does not run the C# compiler every time.
function Import-L3Native {
    if ('L3N.Drs' -as [type]) { return }
    $src = @(Get-ChildItem (Join-Path (Split-Path $PSScriptRoot) 'native') -Filter *.cs | Sort-Object Name)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $text = ($src | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n"
    $hash = ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($text))) -replace '-', '').Substring(0, 12)
    $bin = Join-Path $script:L3Data 'bin'
    $dll = Join-Path $bin "lagk3u.native.$hash.dll"
    if (-not (Test-Path $dll)) {
        New-Item -ItemType Directory -Force -Path $bin | Out-Null
        Get-ChildItem $bin -Filter 'lagk3u.native.*.dll' -ErrorAction SilentlyContinue | Remove-Item -ErrorAction SilentlyContinue
        Add-Type -Path ($src | ForEach-Object FullName) -OutputAssembly $dll -OutputType Library
    }
    Add-Type -Path $dll
}
Import-L3Native

# ---------------------------------------------------------------- app settings (mode, rain, language)
$script:L3SettingsFile = Join-Path $script:L3Data 'settings.json'
function Get-L3Setting([string]$Name, $Default) {
    if (Test-Path $script:L3SettingsFile) {
        try { $s = Get-Content $script:L3SettingsFile -Raw | ConvertFrom-Json; if ($null -ne $s.$Name) { return $s.$Name } } catch {}
    }
    $Default
}
function Set-L3Setting([string]$Name, $Value) {
    $h = @{}
    if (Test-Path $script:L3SettingsFile) {
        try { $o = Get-Content $script:L3SettingsFile -Raw | ConvertFrom-Json; foreach ($p in $o.PSObject.Properties) { $h[$p.Name] = $p.Value } } catch {}
    }
    $h[$Name] = $Value
    $h | ConvertTo-Json | Set-Content $script:L3SettingsFile -Encoding UTF8
}

# ---------------------------------------------------------------- undo everything lagk3u ever changed
function Undo-L3All {
    $store = Get-L3Backup
    # the original power plan first: the power values below belong to it
    $ids = @($store.Keys | Sort-Object { $_ -ne 'lat.plan' })
    foreach ($id in $ids) { if (Undo-L3Tweak $id) { Write-L3Log "  reverted $id" } }
    Complete-L3Pending
    Remove-Item (Join-Path $script:L3Data 'preset.json') -ErrorAction SilentlyContinue
    $ids.Count
}

function Write-L3Log {
    param([string]$Message)
    $line = '{0:HH:mm:ss}  {1}' -f (Get-Date), $Message
    try { Add-Content -Path $script:L3LogFile -Value ('{0:yyyy-MM-dd} {1}' -f (Get-Date), $line) -Encoding UTF8 } catch {}
    if ($script:L3OnLog) { & $script:L3OnLog $line }
}

# ---------------------------------------------------------------- backup store
function Get-L3Backup {
    $h = @{}
    if (Test-Path $script:L3BackupFile) {
        $raw = Get-Content $script:L3BackupFile -Raw -Encoding UTF8
        if ($raw -and $raw.Trim()) {
            $obj = $raw | ConvertFrom-Json
            foreach ($p in $obj.PSObject.Properties) {
                $list = New-Object System.Collections.ArrayList
                foreach ($e in @($p.Value)) { [void]$list.Add($e) }
                $h[$p.Name] = $list
            }
        }
    }
    $h
}

function Save-L3Backup {
    param([hashtable]$Store)
    $Store | ConvertTo-Json -Depth 6 | Set-Content -Path $script:L3BackupFile -Encoding UTF8
}

function Test-L3HasBackup {
    param([string]$Id)
    (Get-L3Backup).ContainsKey($Id)
}

# Records the original state once per target. A second apply never overwrites
# the first record, so Undo always returns to the true original.
function Add-L3BackupEntry {
    param([string]$Id, [hashtable]$Entry)
    if (-not $Id) { return }
    $store = Get-L3Backup
    if (-not $store.ContainsKey($Id)) { $store[$Id] = New-Object System.Collections.ArrayList }
    $key = '{0}|{1}|{2}' -f $Entry.Kind, $Entry.Path, $Entry.Name
    foreach ($e in $store[$Id]) {
        if (('{0}|{1}|{2}' -f $e.Kind, $e.Path, $e.Name) -eq $key) { return }
    }
    [void]$store[$Id].Add([pscustomobject]$Entry)
    Save-L3Backup $store
}

# ---------------------------------------------------------------- registry
function Get-L3RegRaw {
    param([string]$Path, [string]$Name)
    if (-not (Test-Path $Path)) { return $null }
    $k = Get-Item -Path $Path
    $vn = if ($Name -eq '(default)') { '' } else { $Name }     # the key's default value has an empty name
    if ($k.GetValueNames() -notcontains $vn) { return $null }
    [pscustomobject]@{
        Type  = $k.GetValueKind($vn).ToString()
        Value = $k.GetValue($vn, $null, 'DoNotExpandEnvironmentNames')
    }
}

function Get-L3RegValue {
    param([string]$Path, [string]$Name)
    $r = Get-L3RegRaw $Path $Name
    if ($r) { $r.Value } else { $null }
}

function Set-L3Reg {
    param([string]$Id, [string]$Path, [string]$Name, $Value, [string]$Type = 'DWord')
    $old = Get-L3RegRaw $Path $Name
    if ($old) { Add-L3BackupEntry $Id @{ Kind = 'Reg'; Path = $Path; Name = $Name; Existed = $true; Type = $old.Type; Value = $old.Value } }
    else      { Add-L3BackupEntry $Id @{ Kind = 'Reg'; Path = $Path; Name = $Name; Existed = $false } }
    try {
        if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
        New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType $Type -Force -ErrorAction Stop | Out-Null
        Write-L3Log "  reg  $Path\$Name = $Value"
    } catch { Write-L3Log "  FAIL reg $Path\$Name : $($_.Exception.Message)" }
}

function Remove-L3Reg {
    param([string]$Id, [string]$Path, [string]$Name)
    $old = Get-L3RegRaw $Path $Name
    if (-not $old) { return }
    Add-L3BackupEntry $Id @{ Kind = 'Reg'; Path = $Path; Name = $Name; Existed = $true; Type = $old.Type; Value = $old.Value }
    try {
        Remove-ItemProperty -Path $Path -Name $Name -ErrorAction Stop
        Write-L3Log "  reg  $Path\$Name removed"
    } catch { Write-L3Log "  FAIL reg remove $Path\$Name : $($_.Exception.Message)" }
}

# ---------------------------------------------------------------- services
function Get-L3SvcStart {
    param([string]$Name)
    $p = "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
    if (-not (Test-Path $p)) { return $null }
    $i = Get-ItemProperty -Path $p
    [pscustomobject]@{ Start = $i.Start; Delayed = $i.DelayedAutostart }
}

function Test-L3SvcDisabled {
    param([string]$Name)
    $s = Get-L3SvcStart $Name
    ($null -ne $s) -and ($s.Start -eq 4)
}

function Set-L3SvcStartRaw {
    param([string]$Name, [int]$Start, $Delayed)
    $map = @{ 2 = 'auto'; 3 = 'demand'; 4 = 'disabled' }
    $mode = $map[$Start]
    if ($Start -eq 2 -and $Delayed -eq 1) { $mode = 'delayed-auto' }
    if ($mode) {
        $out = & sc.exe config $Name start= $mode 2>&1
        if ($LASTEXITCODE -eq 0) { return $true }
    }
    try {
        Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\$Name" -Name Start -Value $Start -ErrorAction Stop
        return $true
    } catch {
        Write-L3Log "  FAIL service $Name : protected by Windows ($($_.Exception.Message))"
        return $false
    }
}

function Set-L3Service {
    param(
        [string]$Id, [string]$Name,
        [ValidateSet('Disabled', 'Manual', 'Automatic', 'AutomaticDelayed')][string]$Mode,
        [switch]$Stop
    )
    $cur = Get-L3SvcStart $Name
    if ($null -eq $cur) { Write-L3Log "  skip service $Name (not on this PC)"; return }
    $running = (Get-Service -Name $Name -ErrorAction SilentlyContinue).Status -eq 'Running'
    Add-L3BackupEntry $Id @{ Kind = 'Svc'; Path = $Name; Name = 'Start'; Start = $cur.Start; Delayed = $cur.Delayed; Running = $running }
    $start = @{ Disabled = 4; Manual = 3; Automatic = 2; AutomaticDelayed = 2 }[$Mode]
    $delayed = $null
    if ($Mode -eq 'AutomaticDelayed') { $delayed = 1 }
    if (Set-L3SvcStartRaw $Name $start $delayed) { Write-L3Log "  svc  $Name -> $Mode" }
    if ($Stop -and $Mode -eq 'Disabled') { Stop-Service -Name $Name -Force -ErrorAction SilentlyContinue }
}

# ---------------------------------------------------------------- scheduled tasks
function Set-L3Task {
    param([string]$Id, [string]$TaskPath, [string]$TaskName, [bool]$Enabled)
    $t = Get-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -ErrorAction SilentlyContinue
    if (-not $t) { return }
    Add-L3BackupEntry $Id @{ Kind = 'Task'; Path = $TaskPath; Name = $TaskName; Enabled = ($t.State -ne 'Disabled') }
    try {
        if ($Enabled) { Enable-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -ErrorAction Stop | Out-Null }
        else          { Disable-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -ErrorAction Stop | Out-Null }
        Write-L3Log ("  task {0}{1} -> {2}" -f $TaskPath, $TaskName, $(if ($Enabled) { 'enabled' } else { 'disabled' }))
    } catch { Write-L3Log "  FAIL task $TaskPath$TaskName : protected by Windows" }
}

# ---------------------------------------------------------------- PnP devices
function Set-L3Device {
    param([string]$Id, [string]$InstanceId, [bool]$Enabled)
    $d = Get-PnpDevice -InstanceId $InstanceId -ErrorAction SilentlyContinue
    if (-not $d) { return }
    Add-L3BackupEntry $Id @{ Kind = 'Dev'; Path = $InstanceId; Name = $d.FriendlyName; Enabled = ($d.Status -ne 'Error' -and $d.ConfigManagerErrorCode -ne 22) }
    try {
        if ($Enabled) { Enable-PnpDevice -InstanceId $InstanceId -Confirm:$false -ErrorAction Stop }
        else          { Disable-PnpDevice -InstanceId $InstanceId -Confirm:$false -ErrorAction Stop }
        Write-L3Log ("  dev  {0} -> {1}" -f $d.FriendlyName, $(if ($Enabled) { 'enabled' } else { 'disabled' }))
    } catch { Write-L3Log "  FAIL device $($d.FriendlyName) : $($_.Exception.Message)" }
}

# ---------------------------------------------------------------- network adapters
# Advanced properties are set by RegistryKeyword/RegistryValue, never by the
# display text, so this works on Windows in any language.
$script:L3PendingRestart = New-Object System.Collections.Generic.HashSet[string]

function Get-L3Adapter {
    param([ValidateSet('wifi', 'ethernet')][string]$Kind)
    $all = Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object {
        if ($Kind -eq 'wifi') { $_.PhysicalMediaType -eq 'Native 802.11' }
        else { $_.PhysicalMediaType -eq '802.3' -and $_.InterfaceDescription -notmatch 'Bluetooth|Virtual|VPN|TAP' }
    }
    $up = $all | Where-Object { $_.Status -eq 'Up' } | Select-Object -First 1
    if ($up) { $up } else { $all | Select-Object -First 1 }
}

function Get-L3AdvValue {
    param([string]$Adapter, [string]$Keyword)
    $p = Get-NetAdapterAdvancedProperty -Name $Adapter -RegistryKeyword $Keyword -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($p) { [string](@($p.RegistryValue)[0]) } else { $null }
}

function Set-L3AdvProp {
    param([string]$Id, [string]$Adapter, [string]$Keyword, [string]$Value)
    $cur = Get-L3AdvValue $Adapter $Keyword
    if ($null -eq $cur) { Write-L3Log "  skip $Adapter $Keyword (this adapter does not have it)"; return }
    Add-L3BackupEntry $Id @{ Kind = 'Adv'; Path = $Adapter; Name = $Keyword; Value = $cur }
    if ($cur -eq $Value) { Write-L3Log "  adv  $Adapter $Keyword already $Value"; return }
    try {
        Set-NetAdapterAdvancedProperty -Name $Adapter -RegistryKeyword $Keyword -RegistryValue $Value -NoRestart -ErrorAction Stop
        [void]$script:L3PendingRestart.Add($Adapter)
        Write-L3Log "  adv  $Adapter $Keyword = $Value (was $cur)"
    } catch { Write-L3Log "  FAIL adv $Adapter $Keyword : $($_.Exception.Message)" }
}

# "Allow the computer to turn off this device" (Device Manager > Power Management).
# Read/written like Device Manager does (WMI MSPower_DeviceEnable) + the driver-key lock
# PnPCapabilities = 24, which keeps it off across driver updates.
function Get-L3AdapterClassKey($a) {
    $root = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}'
    foreach ($k in Get-ChildItem $root -ErrorAction SilentlyContinue) {
        if ((Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue).NetCfgInstanceId -eq "$($a.InterfaceGuid)") { return "$root\$($k.PSChildName)" }
    }
    $null
}

function Get-L3AdapterPower {
    param([string]$Adapter)
    $a = Get-NetAdapter -Name $Adapter -ErrorAction SilentlyContinue
    if (-not $a) { return $null }
    $k = Get-L3AdapterClassKey $a
    $cap = if ($k) { Get-L3RegValue $k 'PnPCapabilities' } else { $null }
    if ($cap -and (([int]$cap) -band 8)) { return 'Disabled' }          # locked off
    $pm = Get-CimInstance -Namespace root\wmi -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue |
          Where-Object { $_.InstanceName -like "$($a.PnPDeviceID)*" } | Select-Object -First 1
    if (-not $pm) { return $null }
    if ($pm.Enable) { 'Enabled' } else { 'Disabled' }
}

function Set-L3AdapterPower {
    param([string]$Id, [string]$Adapter, [ValidateSet('Enabled', 'Disabled')][string]$Allow)
    $a = Get-NetAdapter -Name $Adapter -ErrorAction SilentlyContinue
    if (-not $a) { return }
    $k = Get-L3AdapterClassKey $a
    $cur = Get-L3AdapterPower $Adapter
    if ($null -eq $cur) { Write-L3Log "  skip $Adapter power management (not supported)"; return }
    if ($k) { $old = Get-L3RegRaw $k 'PnPCapabilities' }
    if ($Allow -eq 'Disabled') {
        $pm = Get-CimInstance -Namespace root\wmi -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue | Where-Object { $_.InstanceName -like "$($a.PnPDeviceID)*" } | Select-Object -First 1
        if ($pm -and $pm.Enable) { Set-CimInstance -InputObject $pm -Property @{ Enable = $false } -ErrorAction SilentlyContinue }
        if ($k) { Set-L3Reg $Id $k 'PnPCapabilities' 24 }
        Write-L3Log "  pm   $Adapter allow power-off = Disabled$(if ($cur -eq 'Disabled') { ' (already)' })"
    } else {
        if ($k -and $old) { Remove-L3Reg $Id $k 'PnPCapabilities' }
        $pm = Get-CimInstance -Namespace root\wmi -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue | Where-Object { $_.InstanceName -like "$($a.PnPDeviceID)*" } | Select-Object -First 1
        if ($pm) { Set-CimInstance -InputObject $pm -Property @{ Enable = $true } -ErrorAction SilentlyContinue }
        [void]$script:L3PendingRestart.Add($Adapter)
        Write-L3Log "  pm   $Adapter allow power-off = Enabled"
    }
}

# Advanced-property changes start working the next time the card starts. lagk3u never restarts the card
# itself: that cuts the connection (TeamViewer, games, downloads), and if it is interrupted halfway
# the card can stay DISABLED = no internet. The new values are used after the next Windows restart.
function Complete-L3Pending {
    if ($script:L3PendingRestart.Count) { Write-L3Log '  network card settings are saved: they start working after you restart Windows' }
    $script:L3PendingRestart.Clear()
}

# Is there a working connection? (TCP to three independent addresses: no DNS needed, no ping needed)
function Test-L3Internet {
    foreach ($ip in '1.1.1.1', '8.8.8.8', '9.9.9.9') {
        $c = New-Object System.Net.Sockets.TcpClient
        try { $h = $c.BeginConnect($ip, 443, $null, $null); if ($h.AsyncWaitHandle.WaitOne(2500) -and $c.Connected) { return $true } } catch {} finally { $c.Close() }
    }
    $false
}

# every tweak that can affect the connection
function Test-L3NetId([string]$Id) { $Id -match '^(net|wifi|eth)\.' -or $Id -in 'usb.power', 'lat.usb' }

# puts back the original value of every network tweak
function Undo-L3Network {
    $ids = @((Get-L3Backup).Keys | Where-Object { Test-L3NetId $_ })
    foreach ($id in $ids) { if (Undo-L3Tweak $id) { Write-L3Log "  reverted $id" } }
    Complete-L3Pending
    $ids
}

# --- TCP global settings (netsh int tcp set global ...)
function Get-L3TcpGlobal {
    $t = Get-NetTCPSetting -SettingName Internet -ErrorAction SilentlyContinue
    $o = Get-NetOffloadGlobalSetting -ErrorAction SilentlyContinue
    $rto = '3000'
    $m = [regex]::Match((netsh int tcp show global | Out-String), 'RTO\s*:\s*(\d+)')
    if ($m.Success) { $rto = $m.Groups[1].Value }
    @{
        autotuninglevel       = "$($t.AutoTuningLevelLocal)".ToLower()
        rss                   = "$($o.ReceiveSideScaling)".ToLower()
        timestamps            = "$($t.Timestamps)".ToLower()
        ecncapability         = "$($t.EcnCapability)".ToLower()
        nonsackrttresiliency  = "$($t.NonSackRttResiliency)".ToLower()
        maxsynretransmissions = "$($t.MaxSynRetransmissions)"
        initialrto            = $rto
    }
}

function Set-L3TcpGlobal {
    param([string]$Id, [string]$Name, [string]$Value)
    $cur = (Get-L3TcpGlobal)[$Name]
    Add-L3BackupEntry $Id @{ Kind = 'Tcp'; Path = 'tcp'; Name = $Name; Value = $cur }
    if ($cur -eq $Value) { Write-L3Log "  tcp  $Name already $Value"; return }
    $out = & netsh int tcp set global "$Name=$Value" 2>&1
    if ($LASTEXITCODE -eq 0) { Write-L3Log "  tcp  $Name = $Value (was $cur)" }
    else { Write-L3Log "  FAIL tcp $Name : $out" }
}

# --- DNS servers of one adapter
function Get-L3Dns {
    param([string]$Adapter)
    $a = Get-NetAdapter -Name $Adapter -ErrorAction SilentlyContinue
    if (-not $a) { return $null }
    $static = Get-L3RegValue "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($a.InterfaceGuid)" 'NameServer'
    $addr = (Get-DnsClientServerAddress -InterfaceAlias $Adapter -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses
    [pscustomobject]@{ Dhcp = [string]::IsNullOrWhiteSpace($static); Servers = @($addr) }
}

function Set-L3Dns {
    param([string]$Id, [string]$Adapter, [string[]]$Servers)
    $cur = Get-L3Dns $Adapter
    if (-not $cur) { return }
    $was = 'DHCP'
    if (-not $cur.Dhcp) { $was = $cur.Servers -join ',' }
    Add-L3BackupEntry $Id @{ Kind = 'Dns'; Path = $Adapter; Name = 'IPv4'; Value = $was }
    try {
        if ($Servers) { Set-DnsClientServerAddress -InterfaceAlias $Adapter -ServerAddresses $Servers -ErrorAction Stop }
        else { Set-DnsClientServerAddress -InterfaceAlias $Adapter -ResetServerAddresses -ErrorAction Stop }
        Clear-DnsClientCache
        Write-L3Log ("  dns  {0} = {1}" -f $Adapter, $(if ($Servers) { $Servers -join ', ' } else { 'automatic (router)' }))
    } catch { Write-L3Log "  FAIL dns $Adapter : $($_.Exception.Message)" }
}

# --- power plan values (powercfg), AC + DC
function Get-L3PowerValue {
    param([string]$Sub, [string]$Setting)
    $txt = powercfg /qh scheme_current $Sub $Setting 2>$null | Out-String   # /qh also shows hidden settings
    $m = [regex]::Matches($txt, '0x([0-9a-fA-F]{8})')
    if ($m.Count -lt 2) { return $null }
    # the last two hex values are the current AC and DC index
    @([Convert]::ToInt32($m[$m.Count - 2].Groups[1].Value, 16), [Convert]::ToInt32($m[$m.Count - 1].Groups[1].Value, 16))
}

function Set-L3PowerValue {
    param([string]$Id, [string]$Sub, [string]$Setting, [int]$Value, [switch]$AcOnly, [switch]$DcOnly, $DcValue = $null)
    $cur = Get-L3PowerValue $Sub $Setting
    if ($null -eq $cur) { Write-L3Log "  skip power setting $Setting (not in this power plan)"; return }
    Add-L3BackupEntry $Id @{ Kind = 'Pow'; Path = $Sub; Name = $Setting; Value = ($cur -join ',') }
    $dc = $Value
    if ($null -ne $DcValue) { $dc = [int]$DcValue }
    if (-not $DcOnly) { powercfg /setacvalueindex scheme_current $Sub $Setting $Value | Out-Null }
    if (-not $AcOnly) { powercfg /setdcvalueindex scheme_current $Sub $Setting $dc | Out-Null }
    powercfg /setactive scheme_current | Out-Null
    $what = if ($AcOnly) { "charger $Value" } elseif ($DcOnly) { "battery $dc" } else { "charger $Value / battery $dc" }
    Write-L3Log ("  pow  {0} = {1} (was {2})" -f $Setting, $what, ($cur -join '/'))
}

# --- power plans
function Get-L3Plans {
    foreach ($l in (powercfg /list)) {
        if ($l -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})\s+\((.+?)\)(\s*\*)?') {
            [pscustomobject]@{ Guid = $Matches[1]; Name = $Matches[2]; Active = [bool]$Matches[3] }
        }
    }
}

function Set-L3Plan {
    param([string]$Id, [string]$Guid)
    $cur = Get-L3Plans | Where-Object Active | Select-Object -First 1
    if ($cur) { Add-L3BackupEntry $Id @{ Kind = 'Plan'; Path = 'powerplan'; Name = 'active'; Value = $cur.Guid } }
    powercfg /setactive $Guid | Out-Null
    if ($LASTEXITCODE -eq 0) { Write-L3Log "  plan active = $Guid" } else { Write-L3Log "  FAIL plan $Guid" }
}

# --- "key=value;" lists inside one registry string (e.g. DirectXUserGlobalSettings)
function Get-L3RegPair {
    param([string]$Path, [string]$Name, [string]$Key)
    $s = [string](Get-L3RegValue $Path $Name)
    foreach ($p in ($s -split ';')) { $kv = $p -split '=', 2; if ($kv[0] -eq $Key) { return $kv[1] } }
    $null
}

function Set-L3RegPair {
    param([string]$Id, [string]$Path, [string]$Name, [string]$Key, [string]$Value)
    $s = [string](Get-L3RegValue $Path $Name)
    $pairs = [ordered]@{}
    foreach ($p in ($s -split ';')) { if ($p) { $kv = $p -split '=', 2; $pairs[$kv[0]] = $kv[1] } }
    $pairs[$Key] = $Value
    $new = (($pairs.Keys | ForEach-Object { "$_=$($pairs[$_])" }) -join ';') + ';'
    Set-L3Reg $Id $Path $Name $new 'String'
}

# --- Wi-Fi background scanning (WLAN AutoConfig per interface)
function Get-L3WlanAuto {
    param([string]$Adapter)
    $line = netsh wlan show settings | Where-Object { $_ -match [regex]::Escape("""$Adapter""") -or $_ -match "\s$([regex]::Escape($Adapter))$" } | Select-Object -First 1
    if (-not $line) { return $null }
    -not ($line -match 'disabled|\u03b1\u03c0\u03b5\u03bd\u03b5\u03c1\u03b3\u03bf\u03c0')
}

function Set-L3WlanAuto {
    param([string]$Id, [string]$Adapter, [bool]$Enabled)
    $cur = Get-L3WlanAuto $Adapter
    if ($null -eq $cur) { Write-L3Log "  skip wlan autoconfig on $Adapter (not found)"; return }
    Add-L3BackupEntry $Id @{ Kind = 'Wlan'; Path = $Adapter; Name = 'autoconfig'; Value = $cur }
    $v = 'no'; if ($Enabled) { $v = 'yes' }
    $out = & netsh wlan set autoconfig enabled=$v interface="$Adapter" 2>&1
    if ($LASTEXITCODE -eq 0) { Write-L3Log "  wlan autoconfig on $Adapter = $v" } else { Write-L3Log "  FAIL wlan autoconfig: $out" }
}

# --- desktop wallpaper
# native helper L3W.Wall: src/native/Native.cs
function Set-L3Wallpaper {
    param([string]$Id, [string]$Path)
    $desk = 'HKCU:\Control Panel\Desktop'
    Add-L3BackupEntry $Id @{ Kind = 'Wall'; Path = 'wallpaper'; Name = 'file'; Value = [string](Get-L3RegValue $desk 'WallPaper') }
    Set-L3Reg $Id $desk 'WallpaperStyle' '10' 'String'     # fill
    Set-L3Reg $Id $desk 'TileWallpaper' '0' 'String'
    [void][L3W.Wall]::SystemParametersInfo(20, 0, $Path, 3)  # SPI_SETDESKWALLPAPER, save + broadcast
    Write-L3Log "  wallpaper = $Path"
}

# ---------------------------------------------------------------- undo
function Undo-L3Tweak {
    param([string]$Id)
    $store = Get-L3Backup
    if (-not $store.ContainsKey($Id)) { return $false }
    $entries = @($store[$Id])
    [array]::Reverse($entries)
    foreach ($e in $entries) {
        switch ($e.Kind) {
            'Reg' {
                if ($e.Existed) {
                    $v = $e.Value
                    if ($e.Type -eq 'Binary')      { $v = [byte[]]@($e.Value) }
                    if ($e.Type -eq 'MultiString') { $v = [string[]]@($e.Value) }
                    if (-not (Test-Path $e.Path)) { New-Item -Path $e.Path -Force | Out-Null }
                    New-ItemProperty -Path $e.Path -Name $e.Name -Value $v -PropertyType $e.Type -Force | Out-Null
                } else {
                    Remove-ItemProperty -Path $e.Path -Name $e.Name -ErrorAction SilentlyContinue
                }
                Write-L3Log "  undo reg  $($e.Path)\$($e.Name)"
            }
            'Svc'  {
                if (Set-L3SvcStartRaw $e.Path ([int]$e.Start) $e.Delayed) { Write-L3Log "  undo svc  $($e.Path) -> Start=$($e.Start)" }
                # it was running before: start it again, so the PC is really back to how it was
                if ($e.Running) { Start-Service -Name $e.Path -ErrorAction SilentlyContinue }
            }
            'Task' {
                if ($e.Enabled) { Enable-ScheduledTask -TaskPath $e.Path -TaskName $e.Name -ErrorAction SilentlyContinue | Out-Null }
                else            { Disable-ScheduledTask -TaskPath $e.Path -TaskName $e.Name -ErrorAction SilentlyContinue | Out-Null }
                Write-L3Log "  undo task $($e.Path)$($e.Name)"
            }
            'Dev'  {
                if ($e.Enabled) { Enable-PnpDevice -InstanceId $e.Path -Confirm:$false -ErrorAction SilentlyContinue }
                else            { Disable-PnpDevice -InstanceId $e.Path -Confirm:$false -ErrorAction SilentlyContinue }
                Write-L3Log "  undo dev  $($e.Name)"
            }
            'Adv'  {
                Set-NetAdapterAdvancedProperty -Name $e.Path -RegistryKeyword $e.Name -RegistryValue "$($e.Value)" -NoRestart -ErrorAction SilentlyContinue
                [void]$script:L3PendingRestart.Add($e.Path)
                if ((Get-L3AdvValue $e.Path $e.Name) -eq "$($e.Value)") { Write-L3Log "  undo adv  $($e.Path) $($e.Name) = $($e.Value)" }
                else { Write-L3Log "  FAIL undo adv $($e.Path) $($e.Name): the card is missing or renamed. Original value: $($e.Value)" }
            }
            'AdPM' { }
            'Nv'   {
                if ($e.Value -eq 'default') { Reset-L3NvSetting ([uint32]$e.Path) $e.Name }
                else { try { [L3N.Drs]::Set([uint32]$e.Path, [uint32]$e.Value); Write-L3Log "  undo nv   $($e.Name) = $($e.Value)" } catch { Write-L3Log "  FAIL undo nv $($e.Name)" } }
            }
            'Tcp'  { & netsh int tcp set global "$($e.Name)=$($e.Value)" | Out-Null; Write-L3Log "  undo tcp  $($e.Name) = $($e.Value)" }
            'Dns'  {
                if ($e.Value -eq 'DHCP') { Set-DnsClientServerAddress -InterfaceAlias $e.Path -ResetServerAddresses -ErrorAction SilentlyContinue }
                else { Set-DnsClientServerAddress -InterfaceAlias $e.Path -ServerAddresses ($e.Value -split ',') -ErrorAction SilentlyContinue }
                Clear-DnsClientCache
                Write-L3Log "  undo dns  $($e.Path) = $($e.Value)"
            }
            'Pow'  {
                $v = "$($e.Value)" -split ','
                powercfg /setacvalueindex scheme_current $e.Path $e.Name $v[0] | Out-Null
                powercfg /setdcvalueindex scheme_current $e.Path $e.Name $v[1] | Out-Null
                powercfg /setactive scheme_current | Out-Null
                Write-L3Log "  undo pow  $($e.Name) = $($e.Value)"
            }
            'Wall' { [void][L3W.Wall]::SystemParametersInfo(20, 0, [string]$e.Value, 3); Write-L3Log "  undo wallpaper = $($e.Value)" }
            'UsbPM' {
                $d = Get-CimInstance -Namespace root\wmi -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue | Where-Object InstanceName -eq $e.Path
                if ($d) { Set-CimInstance -InputObject $d -Property @{ Enable = [bool]$e.Value } -ErrorAction SilentlyContinue }
                Write-L3Log "  undo usb  $($e.Path)"
            }
            'Plan' { powercfg /setactive $e.Value | Out-Null; Write-L3Log "  undo plan active = $($e.Value)" }
            'Wlan' {
                $v = 'no'; if ($e.Value) { $v = 'yes' }
                & netsh wlan set autoconfig enabled=$v interface="$($e.Path)" | Out-Null
                Write-L3Log "  undo wlan autoconfig $($e.Path) = $v"
            }
        }
    }
    $store.Remove($Id)
    Save-L3Backup $store
    $true
}

# ---------------------------------------------------------------- tweak registry
# A toggle needs: Id, Category, Name, Desc, Changes (what exactly it touches),
# IsOn (reads the REAL current state), TurnOff (param $Id), Defaults (Windows defaults).
function Register-L3Tweak {
    param([hashtable]$Definition)
    foreach ($k in 'Warning', 'Section', 'Level', 'Defaults', 'Apply', 'TurnOff', 'Options', 'GetChoice', 'SetChoice', 'DefaultIsTarget', 'WarnShort', 'AfterUndo', 'Skip', 'Retired') {
        if (-not $Definition.Contains($k)) { $Definition[$k] = $null }
    }
    if (-not $Definition.Contains('Type')) { $Definition.Type = 'Toggle' }
    [void]$script:L3Tweaks.Add([pscustomobject]$Definition)
}

# ---------------------------------------------------------------- safety: tweaks that must not run on this PC
# A tweak can have  Skip = { 'reason' }  : when it returns text, the tweak is never applied here
# (switch, presets, OPTIMIZE, GUARD), does not count in the score, and its card shows the reason.
# A reason that starts with '~' = "does nothing on this hardware": skipped, but an old backup is kept.
# Retired = 'reason' : taken out of lagk3u (hidden everywhere); where it was applied it is undone.
function Get-L3SkipRaw($Tweak) {
    if ($Tweak.Retired) { return [string]$Tweak.Retired }
    if (-not $Tweak.Skip) { return $null }
    try { $r = & $Tweak.Skip; if ($r) { return [string]$r } } catch {}
    $null
}
function Get-L3SkipReason($Tweak) {
    $r = Get-L3SkipRaw $Tweak
    if ($r) { $r.TrimStart('~') } else { $null }
}

# the one place every apply goes through
function Invoke-L3Apply($Tweak) {
    $why = Get-L3SkipReason $Tweak
    if ($why) { Write-L3Log "  skipped on this PC: $why"; return $false }
    # internet works now? then the guard checks after the next restart that it still does
    if ((Test-L3NetId $Tweak.Id) -and -not (Get-L3Setting 'NetCheck' $null) -and (Test-L3Internet)) { Set-L3Setting 'NetCheck' (Get-L3BootTime).ToString('o') }
    & $Tweak.Apply $Tweak.Id
    $true
}

function Get-L3BootTime { (Get-CimInstance Win32_OperatingSystem).LastBootUpTime }

# Safety net: the internet worked before the network tweaks. If it does not come back after the
# restart, every network tweak is undone by itself. Returns $true when it had to undo them.
function Invoke-L3NetCheck([int]$Seconds = 90) {
    $was = Get-L3Setting 'NetCheck' $null
    if (-not $was) { return $false }
    if ($was -isnot [datetime]) { $was = [datetime]::Parse([string]$was, $null, 'RoundtripKind') }
    if ([math]::Abs(((Get-L3BootTime) - $was.ToLocalTime()).TotalSeconds) -lt 60) { return $false }   # not restarted yet
    $end = (Get-Date).AddSeconds($Seconds)
    do {
        if (Test-L3Internet) { Set-L3Setting 'NetCheck' ''; Write-L3Log 'internet check after restart: OK'; return $false }
        Start-Sleep -Seconds 5
    } while ((Get-Date) -lt $end)
    Write-L3Log '> no internet after the restart: undoing every network tweak'
    [void](Undo-L3Network)
    Set-L3Setting 'NetCheck' ''
    $true
}

# single values that older lagk3u versions set and that are not good: put only these back
$script:L3BadValues = @(
    @{ Id = 'net.tcp'; Kind = 'Tcp'; Name = 'initialrto' }              # slower retry than the Windows default
    @{ Id = 'net.tcp'; Kind = 'Tcp'; Name = 'maxsynretransmissions' }   # gave up on slow connections too early
    @{ Id = 'laptop.dc'; Kind = 'Pow'; Name = 'ee12f906-d277-404b-b6da-e5fa1a576df5' }   # PCIe link sleep: can drop Wi-Fi cards
)
function Repair-L3BadValues {
    $done = @()
    foreach ($b in $script:L3BadValues) {
        $store = Get-L3Backup
        if (-not $store.ContainsKey($b.Id)) { continue }
        $e = @($store[$b.Id] | Where-Object { $_.Kind -eq $b.Kind -and $_.Name -eq $b.Name })[0]
        if (-not $e) { continue }
        # move the entry to its own id and undo just that
        $rest = New-Object System.Collections.ArrayList
        foreach ($x in $store[$b.Id]) { if ($x -ne $e) { [void]$rest.Add($x) } }
        if ($rest.Count) { $store[$b.Id] = $rest } else { $store.Remove($b.Id) }
        $one = New-Object System.Collections.ArrayList; [void]$one.Add($e)
        $store['fix.old'] = $one
        Save-L3Backup $store
        [void](Undo-L3Tweak 'fix.old')
        $done += $b.Id
    }
    $done | Select-Object -Unique
}

# Tweaks found unsafe on this PC after they were applied (older lagk3u versions): put the originals back.
function Repair-L3Unsafe {
    $fixed = @()
    foreach ($id in @(Repair-L3BadValues)) { $t = $script:L3Tweaks | Where-Object Id -eq $id | Select-Object -First 1; if ($t) { $fixed += $t.Name } }
    foreach ($t in @($script:L3Tweaks | Where-Object { $_.Type -eq 'Tweak' -and ($_.Skip -or $_.Retired) })) {
        if (-not (Test-L3HasBackup $t.Id)) { continue }
        $why = Get-L3SkipRaw $t
        if (-not $why -or $why.StartsWith('~')) { continue }
        Write-L3Log "> '$($t.Name)' is not safe on this PC ($why) - restoring the original settings"
        try { [void](Undo-L3Tweak $t.Id); if ($t.AfterUndo) { & $t.AfterUndo }; $fixed += $t.Name } catch { Write-L3Log "  ERROR: $($_.Exception.Message)" }
    }
    Complete-L3Pending
    $fixed
}

# ---------------------------------------------------------------- what kind of PC is this (each read once)
function Test-L3Win11 {
    if ($null -eq $script:L3Build) { $script:L3Build = [int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').CurrentBuild }
    $script:L3Build -ge 22000
}
# Windows itself is on a hard disk (not an SSD)
function Test-L3SystemHdd {
    if ($null -eq $script:L3Hdd) {
        $script:L3Hdd = $false
        try {
            $n = (Get-Partition -DriveLetter $env:SystemDrive[0] -ErrorAction Stop).DiskNumber
            $script:L3Hdd = "$((Get-PhysicalDisk -ErrorAction Stop | Where-Object DeviceId -eq "$n" | Select-Object -First 1).MediaType)" -eq 'HDD'
        } catch {}
    }
    $script:L3Hdd
}
# Windows found and switched off broken memory in the last 30 days (Task-Handler event 1001)
function Test-L3BadRam {
    [bool](Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Memory-Diagnostic-Task-Handler'; Id = 1001; StartTime = (Get-Date).AddDays(-30) } -MaxEvents 1 -ErrorAction SilentlyContinue)
}

# Modern Standby (S0 low power idle, "AoAc"): the laptop sleeps like a phone and Windows must be able
# to power devices down/up itself. Read from GetPwrCapabilities, so it works in every Windows language.
function Test-L3ModernStandby {
    if ($null -ne $script:L3AoAc) { return $script:L3AoAc }
    $script:L3AoAc = $false
    try {
        if (-not ('L3T.Pwr' -as [type])) {
            Add-Type -Namespace L3T -Name Pwr -MemberDefinition '[DllImport("powrprof.dll")] public static extern bool GetPwrCapabilities(System.IntPtr p);'
        }
        $buf = [Runtime.InteropServices.Marshal]::AllocHGlobal(256)
        try { if ([L3T.Pwr]::GetPwrCapabilities($buf)) { $script:L3AoAc = [Runtime.InteropServices.Marshal]::ReadByte($buf, 20) -ne 0 } }
        finally { [Runtime.InteropServices.Marshal]::FreeHGlobal($buf) }
    } catch {}
    $script:L3AoAc
}

function Invoke-L3Toggle {
    param($Tweak, [bool]$On)
    try { Invoke-L3ToggleCore $Tweak $On } finally { Complete-L3Pending }
}

# Type 'Toggle': switch ON = Windows feature works (TurnOff disables it).
# Type 'Tweak' : switch ON = optimization applied (Apply), OFF = back to original.
function Invoke-L3ToggleCore {
    param($Tweak, [bool]$On)
    if ($Tweak.Type -eq 'Tweak') {
        if ($On) { [void](Invoke-L3Apply $Tweak); return }
        if (Test-L3HasBackup $Tweak.Id) {
            Write-L3Log '  restoring the original values saved before'
            [void](Undo-L3Tweak $Tweak.Id)
            if ($Tweak.AfterUndo) { & $Tweak.AfterUndo }
        }
        if ([bool](& $Tweak.IsOn) -and $Tweak.Defaults) {
            Write-L3Log '  applying Windows defaults'
            & $Tweak.Defaults
        }
        return
    }
    if ($On) {
        if (Test-L3HasBackup $Tweak.Id) {
            Write-L3Log '  restoring the original values saved before'
            [void](Undo-L3Tweak $Tweak.Id)
        }
        if (-not [bool](& $Tweak.IsOn)) {
            Write-L3Log '  applying Windows defaults'
            & $Tweak.Defaults
        }
    } else {
        & $Tweak.TurnOff $Tweak.Id
    }
}
