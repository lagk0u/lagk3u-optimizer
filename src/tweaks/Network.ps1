# lagk3u optimizer - NETWORK
# Section 'common' = every connection, 'wifi' = wireless card, 'ethernet' = cable.
# Switch ON = optimization applied. OFF = the exact original values come back.
# Level: safe / gaming / extreme (used by the presets).

$ifRoot      = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces'
$sysProfile  = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
$wlanPowSub  = '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1'   # Wireless Adapter Settings
$wlanPowSet  = '12bbebe6-58d6-4636-95bb-3217ef867c1a'   # Power Saving Mode (0 = Maximum Performance)

function Get-L3PhysicalAdapters {
    @(Get-L3Adapter wifi) + @(Get-L3Adapter ethernet) | Where-Object { $_ }
}

# "this card does not have the setting": nothing to apply, not an error ('~' keeps an old backup)
$script:L3NicProps = @{}
function Get-L3NoProp([string]$Kind, [string[]]$Keywords) {
    $c = $script:L3NicProps[$Kind]
    if (-not $c -or ((Get-Date) - $c.At).TotalSeconds -gt 15) {
        $a = Get-L3Adapter $Kind
        $c = @{ At = Get-Date; Card = "$($a.InterfaceDescription)"; Keys = @(if ($a) { Get-NetAdapterAdvancedProperty -Name $a.Name -ErrorAction SilentlyContinue | ForEach-Object RegistryKeyword }) }
        $script:L3NicProps[$Kind] = $c
    }
    if (-not ($Keywords | Where-Object { $c.Keys -contains $_ })) { return '~This network card does not have this setting.' }
}
# these values are only known for Intel cards; on other cards the same number can mean something else
function Get-L3NotIntel([string]$Kind, [string]$Keyword) {
    $n = Get-L3NoProp $Kind @($Keyword)
    if ($n) { return $n }
    if ($script:L3NicProps[$Kind].Card -notmatch 'Intel') { return 'On this Wi-Fi card the values mean something else, so it is left alone.' }
}

# ================================================================ COMMON
Register-L3Tweak @{
    Id = 'net.throttle'; Category = 'network'; Section = 'common'; Type = 'Tweak'; Level = 'safe'
    Name = 'Remove multimedia network throttling'
    Desc = 'While audio/video plays, Windows (MMCSS) caps how many network packets per millisecond it processes for non-multimedia apps. This removes the cap, so game traffic is not slowed down when Discord or music is running.'
    Changes = @("$sysProfile\NetworkThrottlingIndex = 0xFFFFFFFF (Windows default: 10)")
    IsOn  = { $v = Get-L3RegValue $sysProfile 'NetworkThrottlingIndex'; ($v -eq -1) -or ($v -eq 4294967295) }
    Apply = { param($Id) Set-L3Reg $Id $sysProfile 'NetworkThrottlingIndex' -1 }
    Defaults = { Set-L3Reg $null $sysProfile 'NetworkThrottlingIndex' 10 }
}

Register-L3Tweak @{
    Id = 'net.nagle'; Category = 'network'; Section = 'common'; Type = 'Tweak'; Level = 'gaming'
    Name = "Disable Nagle + delayed ACK"
    Desc = 'Windows waits to bundle small TCP packets and delays acknowledgements (up to 200 ms). Turning this off sends them immediately. Helps games, launchers and voice chat that use TCP. (Most shooters use UDP, which is not affected.)'
    Changes = @(
        "$ifRoot\{each network card}\TcpAckFrequency = 1",
        "$ifRoot\{each network card}\TCPNoDelay = 1",
        "$ifRoot\{each network card}\TcpDelAckTicks = 0"
    )
    IsOn = {
        $ok = $true; $any = $false
        foreach ($a in Get-L3PhysicalAdapters) {
            $any = $true
            $p = "$ifRoot\$($a.InterfaceGuid)"
            if ((Get-L3RegValue $p 'TcpAckFrequency') -ne 1 -or (Get-L3RegValue $p 'TCPNoDelay') -ne 1 -or (Get-L3RegValue $p 'TcpDelAckTicks') -ne 0) { $ok = $false }
        }
        $any -and $ok
    }
    Apply = {
        param($Id)
        foreach ($a in Get-L3PhysicalAdapters) {
            $p = "$ifRoot\$($a.InterfaceGuid)"
            Set-L3Reg $Id $p 'TcpAckFrequency' 1
            Set-L3Reg $Id $p 'TCPNoDelay' 1
            Set-L3Reg $Id $p 'TcpDelAckTicks' 0
        }
    }
    Defaults = {
        foreach ($a in Get-L3PhysicalAdapters) {
            $p = "$ifRoot\$($a.InterfaceGuid)"
            foreach ($n in 'TcpAckFrequency', 'TCPNoDelay', 'TcpDelAckTicks') { Remove-L3Reg $null $p $n }
        }
    }
}

$tcpTarget = [ordered]@{
    autotuninglevel = 'normal'; rss = 'enabled'; timestamps = 'disabled'; ecncapability = 'disabled'
    nonsackrttresiliency = 'disabled'
}
Register-L3Tweak @{
    Id = 'net.tcp'; Category = 'network'; Section = 'common'; Type = 'Tweak'; Level = 'safe'; DefaultIsTarget = $true
    Name = 'TCP stack: low-latency profile'
    Desc = 'Like TCP Optimizer: receive window auto-tuning on, RSS on (spreads network work over CPU cores), no timestamp overhead. Also repairs bad values left by other optimizers.'
    Changes = @($tcpTarget.Keys | ForEach-Object { "netsh int tcp set global $_=$($tcpTarget[$_])" })
    IsOn = {
        $cur = Get-L3TcpGlobal; $ok = $true
        foreach ($k in $tcpTarget.Keys) { if ($cur[$k] -ne $tcpTarget[$k]) { $ok = $false } }
        $ok
    }
    Apply = { param($Id) foreach ($k in $tcpTarget.Keys) { Set-L3TcpGlobal $Id $k $tcpTarget[$k] } }
    Defaults = {
        $def = @{ autotuninglevel = 'normal'; rss = 'enabled'; timestamps = 'disabled'; ecncapability = 'disabled'
                  nonsackrttresiliency = 'disabled'; initialrto = '1000'; maxsynretransmissions = '4' }
        foreach ($k in $def.Keys) { Set-L3TcpGlobal $null $k $def[$k] }
    }
}

Register-L3Tweak @{
    Id = 'net.power'; Category = 'network'; Section = 'common'; Type = 'Tweak'; Level = 'safe'
    Name = 'Network card never sleeps'
    Desc = 'Stops Windows from switching the network card off to save power (Device Manager > Power Management). A sleeping card can cause drops and lag spikes after idle.'
    Skip = { if (Test-L3ModernStandby) { 'This laptop uses Modern Standby: Windows has to switch the network card off and on by itself, otherwise the internet can stop working after sleep.' } }
    Changes = @('Wi-Fi + Ethernet: "Allow the computer to turn off this device" -> off', 'adapter driver key: PnPCapabilities = 24 (keeps it off)')
    IsOn = {
        $st = @(Get-L3PhysicalAdapters | ForEach-Object { Get-L3AdapterPower $_.Name } | Where-Object { $_ })
        $st.Count -gt 0 -and -not ($st -contains 'Enabled')
    }
    Apply = { param($Id) foreach ($a in Get-L3PhysicalAdapters) { Set-L3AdapterPower $Id $a.Name 'Disabled' } }
    Defaults = { foreach ($a in Get-L3PhysicalAdapters) { Set-L3AdapterPower $null $a.Name 'Enabled' } }
}

$dnsOptions = [ordered]@{
    'AUTO'       = @()
    'CLOUDFLARE' = @('1.1.1.1', '1.0.0.1')
    'GOOGLE'     = @('8.8.8.8', '8.8.4.4')
    'QUAD9'      = @('9.9.9.9', '149.112.112.112')
}
Register-L3Tweak @{
    Id = 'net.dns'; Category = 'network'; Section = 'common'; Type = 'Choice'; Level = 'safe'
    Name = 'DNS server'
    Desc = 'Who turns website/game-server names into addresses. A fast DNS makes connecting and loading quicker. It does NOT change your in-game ping. AUTO = whatever your router gives.'
    Changes = @('Set-DnsClientServerAddress on the active connection (IPv4)')
    Options = $dnsOptions
    GetChoice = {
        $a = Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up' | Select-Object -First 1
        if (-not $a) { return $null }
        $d = Get-L3Dns $a.Name
        if ($d.Dhcp) { return 'AUTO' }
        foreach ($k in $dnsOptions.Keys) { if ($dnsOptions[$k].Count -and ($d.Servers -join ',') -eq ($dnsOptions[$k] -join ',')) { return $k } }
        'CUSTOM (' + ($d.Servers -join ', ') + ')'
    }
    SetChoice = {
        param($Id, $Choice)
        foreach ($a in (Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up')) {
            Set-L3Dns $Id $a.Name $dnsOptions[$Choice]
        }
    }
}

# ================================================================ WI-FI
Register-L3Tweak @{
    Id = 'wifi.roam'; Category = 'network'; Section = 'wifi'; Type = 'Tweak'; Level = $null; WarnShort = 'Slower switching between mesh routers'
    Name = 'Roaming aggressiveness: lowest'
    Desc = 'With high roaming the card keeps scanning for "better" access points while you play. Every scan pauses traffic = ping spikes. Lowest = it stays on your router.'
    Warning = 'If you have several routers / mesh and walk around, switching between them gets slower.'
    Changes = @('adapter property RoamAggressiveness = lowest value')
    Skip = { Get-L3NotIntel wifi 'RoamAggressiveness' }
    IsOn  = { $a = Get-L3Adapter wifi; $a -and (Get-L3AdvValue $a.Name 'RoamAggressiveness') -eq '0' }
    Apply = { param($Id) $a = Get-L3Adapter wifi; if ($a) { Set-L3AdvProp $Id $a.Name 'RoamAggressiveness' '0' } }
    Defaults = { $a = Get-L3Adapter wifi; if ($a) { Set-L3AdvProp $null $a.Name 'RoamAggressiveness' '2' } }
}

Register-L3Tweak @{
    Id = 'wifi.band'; Category = 'network'; Section = 'wifi'; Type = 'Tweak'; Level = 'safe'
    Name = 'Prefer 5 GHz band'
    Desc = '5 GHz is faster and much less crowded than 2.4 GHz (neighbours, microwaves, Bluetooth). Best when you are in the same room or next to the router.'
    Changes = @('adapter property RoamingPreferredBandType = prefer 5 GHz')
    # only where this driver itself says value 2 means 5 GHz (Intel). Other cards use other values.
    Skip = {
        $a = Get-L3Adapter wifi
        if (-not $a) { return '~No Wi-Fi card.' }
        $p = Get-NetAdapterAdvancedProperty -Name $a.Name -RegistryKeyword 'RoamingPreferredBandType' -ErrorAction SilentlyContinue
        if (-not $p) { return '~This Wi-Fi card has no band preference setting.' }
        $i = [array]::IndexOf([string[]]$p.ValidRegistryValues, '2')
        $txt = if ($i -ge 0 -and $p.ValidDisplayValues) { [string]$p.ValidDisplayValues[$i] -replace '^\s*\d+[.)]\s*', '' } else { '' }
        if ($txt -notmatch '(^|\D)5(\D|$)' -or $txt -match '2[.,]4|(^|\D)6(\D|$)') { return 'On this Wi-Fi card the band values mean something else, so it is left alone.' }
    }
    IsOn  = { $a = Get-L3Adapter wifi; $a -and (Get-L3AdvValue $a.Name 'RoamingPreferredBandType') -eq '2' }
    Apply = { param($Id) $a = Get-L3Adapter wifi; if ($a) { Set-L3AdvProp $Id $a.Name 'RoamingPreferredBandType' '2' } }
    Defaults = { $a = Get-L3Adapter wifi; if ($a) { Set-L3AdvProp $null $a.Name 'RoamingPreferredBandType' '0' } }
}

Register-L3Tweak @{
    Id = 'wifi.mimo'; Category = 'network'; Section = 'wifi'; Type = 'Tweak'; Level = 'gaming'; WarnShort = 'A bit more battery use'
    Name = 'MIMO power save: off (No SMPS)'
    Desc = 'Keeps all Wi-Fi antennas active all the time instead of switching some off to save battery. Steadier signal and throughput.'
    Warning = 'Slightly more battery use when unplugged.'
    Changes = @('adapter property MIMOPowerSaveMode = 3 (No SMPS)')
    Skip = { Get-L3NotIntel wifi 'MIMOPowerSaveMode' }
    IsOn  = { $a = Get-L3Adapter wifi; $a -and (Get-L3AdvValue $a.Name 'MIMOPowerSaveMode') -eq '3' }
    Apply = { param($Id) $a = Get-L3Adapter wifi; if ($a) { Set-L3AdvProp $Id $a.Name 'MIMOPowerSaveMode' '3' } }
    Defaults = { $a = Get-L3Adapter wifi; if ($a) { Set-L3AdvProp $null $a.Name 'MIMOPowerSaveMode' '0' } }
}

Register-L3Tweak @{
    Id = 'wifi.coalesce'; Category = 'network'; Section = 'wifi'; Type = 'Tweak'; Level = 'gaming'
    Name = 'Packet coalescing: off'
    Desc = 'Packet coalescing holds some incoming packets and delivers them in batches so the CPU can sleep longer. Off = every packet is delivered immediately.'
    Changes = @('adapter property *PacketCoalescing = 0')
    Skip = { Get-L3NoProp wifi @('*PacketCoalescing') }
    IsOn  = { $a = Get-L3Adapter wifi; $a -and (Get-L3AdvValue $a.Name '*PacketCoalescing') -eq '0' }
    Apply = { param($Id) $a = Get-L3Adapter wifi; if ($a) { Set-L3AdvProp $Id $a.Name '*PacketCoalescing' '0' } }
    Defaults = { $a = Get-L3Adapter wifi; if ($a) { Set-L3AdvProp $null $a.Name '*PacketCoalescing' '1' } }
}

Register-L3Tweak @{
    Id = 'wifi.power'; Category = 'network'; Section = 'wifi'; Type = 'Tweak'; Level = 'safe'
    Name = 'Wi-Fi power plan: maximum performance'
    Desc = 'The power plan has its own Wi-Fi power-saving level. Maximum performance stops the card from napping between packets (a common cause of 50-200 ms spikes on laptops).'
    Changes = @("powercfg Wireless Adapter Settings > Power Saving Mode = 0 (plugged in + battery)")
    IsOn  = { $v = Get-L3PowerValue $wlanPowSub $wlanPowSet; $v -and $v[0] -eq 0 -and $v[1] -eq 0 }
    Apply = { param($Id) Set-L3PowerValue $Id $wlanPowSub $wlanPowSet 0 }
    Defaults = { Set-L3PowerValue $null $wlanPowSub $wlanPowSet 3 }
}

Register-L3Tweak @{
    Retired = 'Wi-Fi did not reconnect by itself after a restart.'
    Id = 'wifi.scan'; Category = 'network'; Section = 'wifi'; Type = 'Tweak'; Level = 'extreme'; WarnShort = 'Wi-Fi will not switch networks by itself'
    Name = 'Stop background Wi-Fi scanning'
    Desc = 'Windows scans for networks about every minute even when connected. Each scan can cause a ping spike. This freezes the connection on your current network: no scans while you play.'
    Warning = 'While ON, Windows will not connect to other networks or reconnect on its own. Turn it OFF before changing Wi-Fi network.'
    Changes = @('netsh wlan set autoconfig enabled=no interface="<your Wi-Fi>"')
    IsOn  = { $a = Get-L3Adapter wifi; $a -and ((Get-L3WlanAuto $a.Name) -eq $false) }
    Apply = { param($Id) $a = Get-L3Adapter wifi; if ($a) { Set-L3WlanAuto $Id $a.Name $false } }
    Defaults = { $a = Get-L3Adapter wifi; if ($a) { Set-L3WlanAuto $null $a.Name $true } }
}

# ================================================================ ETHERNET
Register-L3Tweak @{
    Retired = 'Older CPUs can lose speed and packets without interrupt moderation.'
    Id = 'eth.im'; Category = 'network'; Section = 'ethernet'; Type = 'Tweak'; Level = 'gaming'
    Name = 'Interrupt moderation: off'
    Desc = 'The card normally waits to collect several packets before telling the CPU. Off = the CPU hears about every packet right away. Lower latency, slightly more CPU work.'
    Changes = @('adapter property *InterruptModeration = 0')
    IsOn  = { $a = Get-L3Adapter ethernet; $a -and (Get-L3AdvValue $a.Name '*InterruptModeration') -eq '0' }
    Apply = { param($Id) $a = Get-L3Adapter ethernet; if ($a) { Set-L3AdvProp $Id $a.Name '*InterruptModeration' '0' } }
    Defaults = { $a = Get-L3Adapter ethernet; if ($a) { Set-L3AdvProp $null $a.Name '*InterruptModeration' '1' } }
}

$ethGreen = '*EEE', 'AdvancedEEE', 'EnableGreenEthernet', 'PowerSavingMode', 'GigaLite'
Register-L3Tweak @{
    Id = 'eth.green'; Category = 'network'; Section = 'ethernet'; Type = 'Tweak'; Level = 'safe'
    Name = 'Ethernet power saving: off'
    Desc = 'Energy-Efficient Ethernet and "Green" modes put the link to sleep between packets; waking it adds delay and can cause micro-stutters.'
    Changes = @($ethGreen | ForEach-Object { "adapter property $_ = 0 (if the card has it)" })
    Skip = { Get-L3NoProp ethernet $ethGreen }
    IsOn = {
        $a = Get-L3Adapter ethernet; if (-not $a) { return $false }
        $ok = $true; $any = $false
        foreach ($k in $ethGreen) { $v = Get-L3AdvValue $a.Name $k; if ($null -ne $v) { $any = $true; if ($v -ne '0') { $ok = $false } } }
        $any -and $ok
    }
    Apply = { param($Id) $a = Get-L3Adapter ethernet; if ($a) { foreach ($k in $ethGreen) { Set-L3AdvProp $Id $a.Name $k '0' } } }
    Defaults = { $a = Get-L3Adapter ethernet; if ($a) { Set-L3AdvProp $null $a.Name '*EEE' '1' } }
}

Register-L3Tweak @{
    Retired = 'Without flow control the card can drop packets when the router is busy.'
    Id = 'eth.flow'; Category = 'network'; Section = 'ethernet'; Type = 'Tweak'; Level = 'gaming'
    Name = 'Flow control: off'
    Desc = 'Flow control lets the router tell your card to pause sending when it is busy. Off = no pause frames, so your game packets are never held back.'
    Changes = @('adapter property *FlowControl = 0')
    IsOn  = { $a = Get-L3Adapter ethernet; $a -and (Get-L3AdvValue $a.Name '*FlowControl') -eq '0' }
    Apply = { param($Id) $a = Get-L3Adapter ethernet; if ($a) { Set-L3AdvProp $Id $a.Name '*FlowControl' '0' } }
    Defaults = { $a = Get-L3Adapter ethernet; if ($a) { Set-L3AdvProp $null $a.Name '*FlowControl' '3' } }
}
