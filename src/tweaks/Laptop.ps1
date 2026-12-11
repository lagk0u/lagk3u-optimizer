# lagk3u optimizer - LAPTOP (shown only when a battery is found)
# Separate behaviour on the charger (full power) and on battery (long life).

$L3Pow = @{
    Boost = @('54533251-82be-4824-96c1-47b60b740d00', 'be337238-0d82-4146-a960-4f3749d470c7')  # 0 off, 1 on, 2 aggressive, 3 efficient
    Epp   = @('54533251-82be-4824-96c1-47b60b740d00', '36687f9e-e3a5-4dbf-b1dc-15eb381c6863')  # 0 = performance ... 100 = efficiency
    Aspm  = @('501a4d13-42af-4429-9fd1-a8218c268e20', 'ee12f906-d277-404b-b6da-e5fa1a576df5')  # PCIe link power: 0 off, 2 max saving
    Gfx   = @('e276e160-7cb0-43c6-b20b-73f5dce39954', 'a1662ab2-9d34-4e53-ba8b-2639b9e20857')  # switchable graphics: 3 max perf, 1 power saving
}

# $idx 0 = charger (AC), 1 = battery (DC). Settings that a plan does not have are ignored.
function Test-L3PowerSet($targets, [int]$idx) {
    $any = $false
    foreach ($k in $targets.Keys) {
        $v = Get-L3PowerValue $L3Pow[$k][0] $L3Pow[$k][1]
        if ($null -eq $v) { continue }
        $any = $true
        if ($v[$idx] -ne $targets[$k]) { return $false }
    }
    $any
}

$acTarget = [ordered]@{ Boost = 2; Epp = 0; Aspm = 0; Gfx = 3 }
$dcTarget = [ordered]@{ Boost = 3; Epp = 60; Aspm = 2; Gfx = 1 }

Register-L3Tweak @{
    Id = 'laptop.ac'; Category = 'laptop'; Type = 'Tweak'; Level = 'gaming'
    Name = 'On the charger: full power'
    Desc = 'When plugged in: CPU turbo boost aggressive, CPU energy preference = maximum performance, PCIe power saving off (no wake-up delay for the GPU/SSD/Wi-Fi), switchable graphics = maximum performance.'
    Changes = @(
        'power plan (charger): Processor performance boost mode = Aggressive (2)',
        'power plan (charger): Processor energy performance preference = 0%',
        'power plan (charger): PCI Express link state power management = Off',
        'power plan (charger): Switchable dynamic graphics = Maximize performance'
    )
    IsOn = { Test-L3PowerSet $acTarget 0 }
    Apply = { param($Id) foreach ($k in $acTarget.Keys) { Set-L3PowerValue $Id $L3Pow[$k][0] $L3Pow[$k][1] $acTarget[$k] -AcOnly } }
    Defaults = {
        $def = @{ Boost = 2; Epp = 33; Aspm = 1; Gfx = 2 }
        foreach ($k in $def.Keys) { Set-L3PowerValue $null $L3Pow[$k][0] $L3Pow[$k][1] $def[$k] -AcOnly }
    }
}

Register-L3Tweak @{
    Id = 'laptop.dc'; Category = 'laptop'; Type = 'Tweak'; Level = 'safe'
    Name = 'On battery: long life'
    Desc = 'When unplugged: efficient turbo boost, CPU leans to efficiency, PCIe devices may sleep, switchable graphics saves power. Typically 20-40% more battery time for browsing and video. Games on battery run slower (they always do: plug in to play).'
    Changes = @(
        'power plan (battery): Processor performance boost mode = Efficient Enabled (3)',
        'power plan (battery): Processor energy performance preference = 60%',
        'power plan (battery): PCI Express link state power management = Maximum power savings',
        'power plan (battery): Switchable dynamic graphics = Optimize power savings'
    )
    IsOn = { Test-L3PowerSet $dcTarget 1 }
    Apply = { param($Id) foreach ($k in $dcTarget.Keys) { Set-L3PowerValue $Id $L3Pow[$k][0] $L3Pow[$k][1] $dcTarget[$k] -DcOnly -DcValue $dcTarget[$k] } }
    Defaults = {
        $def = @{ Boost = 1; Epp = 50; Aspm = 2; Gfx = 1 }
        foreach ($k in $def.Keys) { Set-L3PowerValue $null $L3Pow[$k][0] $L3Pow[$k][1] $def[$k] -DcOnly -DcValue $def[$k] }
    }
}

# ---------------------------------------------------------------- games on the powerful GPU
$gpuPrefKey = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'

function Get-L3GpuGames {
    if (-not (Test-Path $gpuPrefKey)) { return @() }
    $k = Get-Item $gpuPrefKey
    foreach ($n in $k.GetValueNames()) {
        if ($n -eq 'DirectXUserGlobalSettings' -or -not $n) { continue }
        $v = [string]$k.GetValue($n)
        $pref = if ($v -match 'GpuPreference=(\d)') { [int]$Matches[1] } else { 0 }
        [pscustomobject]@{ Exe = $n; Pref = $pref; Exists = (Test-Path $n) }
    }
}

function Add-L3GpuGame([string]$exe) {
    Set-L3Reg 'laptop.gpu' $gpuPrefKey $exe 'GpuPreference=2;' 'String'
}

function Remove-L3GpuGame([string]$exe) {
    Remove-L3Reg 'laptop.gpu.removed' $gpuPrefKey $exe
}

# Finds game executables in the usual library folders (Steam, Xbox app, Epic, Battle.net, EA, Riot).
function Find-L3Games {
    $roots = New-Object System.Collections.ArrayList
    foreach ($d in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)) {
        foreach ($sub in 'Program Files (x86)\Steam\steamapps\common', 'Program Files\Steam\steamapps\common', 'SteamLibrary\steamapps\common',
                         'XboxGames', 'Program Files\Epic Games', 'Program Files (x86)\Battle.net', 'Program Files\EA Games', 'Riot Games', 'Games') {
            $p = Join-Path $d.Root $sub
            if (Test-Path $p) { [void]$roots.Add($p) }
        }
    }
    $skip = 'unins|setup|install|crash|report|launcher|redist|vc_|dxsetup|helper|update|easyanticheat|battleye|prereq|cefsharp|ue4prereq|dotnet|overlay|electron|webhelper'
    foreach ($r in $roots) {
        # launchers / shared folders are not games
        $notGames = '^(Battle\.net.*|Riot Client|Steamworks Shared|Epic Games Launcher|Launcher|DirectXRedist|GameSave|Shaders|Common Redist|EA Desktop|Origin)$'
        foreach ($game in Get-ChildItem $r -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch $notGames }) {
            $exe = Get-ChildItem $game.FullName -Filter *.exe -Recurse -Depth 4 -ErrorAction SilentlyContinue |
                   Where-Object { $_.Name -notmatch $skip -and $_.Length -gt 5MB } |
                   Sort-Object Length -Descending | Select-Object -First 1
            if ($exe) { [pscustomobject]@{ Game = $game.Name; Exe = $exe.FullName } }
        }
    }
}
