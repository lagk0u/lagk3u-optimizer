# lagk3u optimizer - system detection: OS (+ custom OS), specs, health checks, drivers

# native helper L3S.Display: src/native/Display.cs (loaded by Import-L3Native in Engine.ps1)

function Get-L3OsInfo {
    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $build = [int]$cv.CurrentBuild
    $name = if ($build -ge 22000) { 'Windows 11' } else { 'Windows 10' }   # ProductName still says "Windows 10" on 11
    $edition = ($cv.ProductName -replace '^Windows 1[01]\s*', '')
    $custom = New-Object System.Collections.ArrayList

    # AME playbooks (AtlasOS, ReviOS and other AME Wizard playbooks)
    foreach ($k in (Get-ChildItem 'HKLM:\SOFTWARE\AME\Playbooks\Applied' -ErrorAction SilentlyContinue)) {
        $p = Get-ItemProperty $k.PSPath
        $opts = @($p.SelectedOptions) -join ', '
        [void]$custom.Add([pscustomobject]@{ Name = "$($p.Name) $($p.Version)"; Detail = "AME playbook. Options chosen: $opts" })
    }
    # OEM information that does not belong to the hardware maker (custom ISOs write their name here)
    $oem = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation' -ErrorAction SilentlyContinue
    $hwMaker = (Get-CimInstance Win32_ComputerSystem).Manufacturer
    if ($oem -and $oem.Manufacturer -and $hwMaker -notmatch [regex]::Escape(($oem.Manufacturer -split ' ')[0])) {
        $txt = "$($oem.Manufacturer) $($oem.Model)".Trim()
        if (-not ($custom | Where-Object { $w = (($_.Name -split ' ')[0]) -replace 'OS$', ''; $txt -match [regex]::Escape($w) })) {
            [void]$custom.Add([pscustomobject]@{ Name = $txt; Detail = 'custom Windows build (OEM information)' })
        }
    }
    # well-known names in the registered owner / organization fields
    $known = 'Ghost ?Spectre|ReviOS|Revision|tiny11|AtlasOS|KernelOS|X-?Lite|Windows ?X|Xtreme|Superlite|ShadowOS|Phoenix'
    foreach ($f in $cv.RegisteredOrganization, $cv.RegisteredOwner, $cv.EditionSubstring) {
        if ($f -and $f -match $known -and -not ($custom | Where-Object { $_.Name -match $Matches[0] })) {
            [void]$custom.Add([pscustomobject]@{ Name = $Matches[0]; Detail = "found in Windows registration ('$f')" })
        }
    }
    [pscustomobject]@{
        Name = $name; Edition = $edition; Version = $cv.DisplayVersion
        Build = "$build.$($cv.UBR)"; Custom = @($custom)
        Installed = ([DateTime]'1970-01-01').AddSeconds([double]$cv.InstallDate).ToLocalTime().ToString('yyyy-MM-dd')
    }
}

function Get-L3Specs {
    $cs   = Get-CimInstance Win32_ComputerSystem
    $cpu  = Get-CimInstance Win32_Processor | Select-Object -First 1
    $bb   = Get-CimInstance Win32_BaseBoard
    $bios = Get-CimInstance Win32_BIOS
    $mem  = @(Get-CimInstance Win32_PhysicalMemory)
    $enc  = Get-CimInstance Win32_SystemEnclosure
    $isLaptop = (@(Get-CimInstance Win32_Battery).Count -gt 0) -or (@($enc.ChassisTypes) | Where-Object { $_ -in 8, 9, 10, 11, 12, 14, 30, 31, 32 })

    # GPUs: real VRAM from the driver key (WMI caps at 4 GB)
    $gpus = foreach ($v in Get-CimInstance Win32_VideoController) {
        $vram = $null
        $key = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*' -ErrorAction SilentlyContinue |
               Where-Object { $_.DriverDesc -eq $v.Name } | Select-Object -First 1
        if ($key -and $key.'HardwareInformation.qwMemorySize') { $vram = [math]::Round($key.'HardwareInformation.qwMemorySize' / 1GB, 0) }
        [pscustomobject]@{ Name = $v.Name; VramGB = $vram; Driver = $v.DriverVersion; DriverDate = $v.DriverDate }
    }

    # RAM channels: modules on different controller/channel = dual channel
    $chan = @($mem | ForEach-Object { ($_.DeviceLocator -replace '-?DIMM\d+$', '') + '|' + $_.BankLabel } | Select-Object -Unique).Count
    $rated = ($mem | Measure-Object Speed -Maximum).Maximum
    $actual = ($mem | Measure-Object ConfiguredClockSpeed -Minimum).Minimum

    $disks = foreach ($d in Get-CimInstance Win32_DiskDrive) {
        [pscustomobject]@{ Model = $d.Model.Trim(); SizeGB = [math]::Round($d.Size / 1GB, 0); Bus = $d.InterfaceType }
    }
    $sysDrive = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'"

    $disp = $null
    try { $disp = [L3S.Display]::Primary() } catch {}

    $battery = $null
    if ($isLaptop) {
        $full = (Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity -ErrorAction SilentlyContinue | Select-Object -First 1).FullChargedCapacity
        $design = (Get-CimInstance -Namespace root\wmi -ClassName BatteryStaticData -ErrorAction SilentlyContinue | Select-Object -First 1).DesignedCapacity
        if (-not $design) {
            # fallback: the battery report has the factory capacity
            $xml = Join-Path $env:TEMP 'lagk3u-battery.xml'
            powercfg /batteryreport /xml /output $xml 2>$null | Out-Null
            if (Test-Path $xml) {
                [xml]$br = Get-Content $xml -Raw
                $b = @($br.BatteryReport.Batteries.Battery)[0]
                if ($b) { $design = [int]$b.DesignCapacity; if (-not $full) { $full = [int]$b.FullChargeCapacity } }
                Remove-Item $xml -ErrorAction SilentlyContinue
            }
        }
        if ($full -and $design) { $battery = [pscustomobject]@{ FullmWh = $full; DesignmWh = $design; HealthPct = [math]::Round($full / $design * 100, 0) } }
        elseif ($full) { $battery = [pscustomobject]@{ FullmWh = $full; DesignmWh = $null; HealthPct = $null } }
    }

    [pscustomobject]@{
        Model     = "$($cs.Manufacturer) $($cs.Model)".Trim()
        IsLaptop  = [bool]$isLaptop
        Cpu       = $cpu.Name.Trim()
        CpuCores  = "$($cpu.NumberOfCores) cores / $($cpu.NumberOfLogicalProcessors) threads, base clock $([math]::Round($cpu.MaxClockSpeed / 1000, 1)) GHz"
        Gpus      = @($gpus)
        RamGB     = [math]::Round(($mem | Measure-Object Capacity -Sum).Sum / 1GB, 0)
        RamModules = $mem.Count
        RamChannels = $chan
        RamSpeed  = $actual
        RamRated  = $rated
        RamParts  = (($mem | ForEach-Object { "$([math]::Round($_.Capacity / 1GB))GB $($_.Manufacturer) $($_.PartNumber.Trim())" }) -join ' + ')
        Board     = "$($bb.Manufacturer) $($bb.Product)".Trim()
        Bios      = "$($bios.SMBIOSBIOSVersion) ($(if ($bios.ReleaseDate) { $bios.ReleaseDate.ToString('yyyy-MM-dd') }))"
        BiosDate  = $bios.ReleaseDate
        Disks     = @($disks)
        SysFreeGB = [math]::Round($sysDrive.FreeSpace / 1GB, 0)
        SysSizeGB = [math]::Round($sysDrive.Size / 1GB, 0)
        Display   = $disp
        Battery   = $battery
    }
}

# Health checks: things people miss. Each = Status (ok/warn/info), Title, Detail.
function Get-L3Checks {
    param($Specs)
    $r = New-Object System.Collections.ArrayList
    $add = { param($st, $t, $d) [void]$r.Add([pscustomobject]@{ Status = $st; Title = $t; Detail = $d }) }

    # Windows itself found and switched off broken memory (Task-Handler 1001). Nothing in software can fix that.
    $badRam = Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Memory-Diagnostic-Task-Handler'; Id = 1001; StartTime = (Get-Date).AddDays(-30) } -MaxEvents 1 -ErrorAction SilentlyContinue
    if ($badRam) { & $add 'warn' 'FAULTY RAM: Windows found broken memory' 'Broken RAM makes browsers, games and Windows crash at random. No setting can fix it: test the RAM sticks one by one (MemTest86) and replace the bad one.' }

    if ($Specs.RamModules -eq 1 -or $Specs.RamChannels -lt 2) {
        & $add 'warn' 'RAM runs in SINGLE channel' 'One RAM stick (or both on one channel) halves memory bandwidth: up to 20-30% fewer FPS in CPU-heavy games. Add a matching second stick.'
    } else { & $add 'ok' 'RAM in dual channel' "$($Specs.RamModules) modules on separate channels." }

    if ($Specs.RamRated -and $Specs.RamSpeed -and $Specs.RamSpeed -lt $Specs.RamRated) {
        & $add 'warn' "RAM below its rated speed ($($Specs.RamSpeed) of $($Specs.RamRated) MT/s)" 'Enable XMP / EXPO in BIOS (desktops). Free performance.'
    } else { & $add 'ok' "RAM at full speed ($($Specs.RamSpeed) MT/s)" '' }

    if ($Specs.Display) {
        $d = $Specs.Display
        if ($d[3] -gt $d[2]) { & $add 'warn' "Screen at $($d[2]) Hz but it supports $($d[3]) Hz" 'Settings > Display > Advanced display > refresh rate. A very common miss.' }
        else { & $add 'ok' "Screen at its max refresh rate ($($d[2]) Hz, $($d[0])x$($d[1]))" '' }
    }

    $freePct = if ($Specs.SysSizeGB) { [math]::Round($Specs.SysFreeGB / $Specs.SysSizeGB * 100) } else { 100 }
    if ($freePct -lt 15) { & $add 'warn' "System drive almost full ($($Specs.SysFreeGB) GB free)" 'Below ~15% free, SSDs slow down and Windows updates fail. Use DEEP CLEAN.' }
    else { & $add 'ok' "System drive: $($Specs.SysFreeGB) GB free of $($Specs.SysSizeGB) GB" '' }

    $trim = (fsutil behavior query DisableDeleteNotify 2>$null | Out-String)
    if ($trim -match 'NTFS DisableDeleteNotify\s*=\s*1') { & $add 'warn' 'SSD TRIM is OFF' 'Without TRIM the SSD gets slower over time. Fix: fsutil behavior set DisableDeleteNotify 0' }
    elseif ($trim -match 'NTFS DisableDeleteNotify\s*=\s*0') { & $add 'ok' 'SSD TRIM is on' '' }

    $hags = Get-L3RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode'
    if ($hags -eq 2) { & $add 'ok' 'Hardware-accelerated GPU scheduling: on' '' }
    else { & $add 'info' 'Hardware-accelerated GPU scheduling: off' 'Needed for DLSS Frame Generation. Usually lowers latency slightly on RTX cards. (GAMING tab)' }

    $gm = Get-L3RegValue 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled'
    if ($gm -eq 0) { & $add 'info' 'Game Mode: off' 'Game Mode gives the game CPU priority and blocks Windows Update restarts while playing.' }
    else { & $add 'ok' 'Game Mode: on' '' }

    $vbs = (Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction SilentlyContinue).VirtualizationBasedSecurityStatus
    if ($vbs -eq 2) { & $add 'info' 'VBS / Memory Integrity is running' 'Costs ~5-10% FPS in some games. It is a security feature: turn off only if you understand the trade-off.' }
    elseif ($null -ne $vbs) { & $add 'ok' 'VBS / Memory Integrity: not running' '' }

    $plan = (powercfg /getactivescheme) -replace '^.*:\s*[0-9a-f-]+\s*', ''
    & $add 'info' "Active power plan: $plan" ''

    if ($Specs.Battery -and $Specs.Battery.HealthPct) {
        $h = $Specs.Battery.HealthPct
        $st = if ($h -lt 70) { 'warn' } else { 'ok' }
        & $add $st "Battery health: $h% of original capacity" "$($Specs.Battery.FullmWh) of $($Specs.Battery.DesignmWh) mWh."
    }

    if ($Specs.BiosDate -and $Specs.BiosDate -lt (Get-Date).AddYears(-2)) {
        & $add 'info' "BIOS is from $($Specs.BiosDate.ToString('yyyy-MM'))" 'Check the laptop/motherboard maker''s site for a newer BIOS (stability, CPU microcode, fan curves).'
    }

    $pending = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
               (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
    if ($pending) { & $add 'warn' 'A restart is pending' 'Windows has changes waiting for a restart. Restart before benchmarking or tweaking.' }

    $up = (Get-Date) - (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
    if ($up.TotalDays -gt 7) { & $add 'info' "Up for $([math]::Floor($up.TotalDays)) days without a real restart" 'Shut down + Fast Startup does not reset Windows. A restart clears leaks and pending work.' }
    @($r)
}

# Key drivers with version + date
function Get-L3Drivers {
    $classes = 'Display', 'Net', 'MEDIA', 'AudioEndpoint', 'System', 'HIDClass', 'SCSIAdapter', 'Bluetooth'
    Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue |
        Where-Object { $_.DeviceClass -in 'DISPLAY', 'NET', 'MEDIA', 'SCSIADAPTER', 'BLUETOOTH' -and $_.DeviceName -and $_.DriverProviderName -notmatch '^Microsoft$' } |
        Sort-Object DeviceClass, DeviceName -Unique |
        ForEach-Object {
            $date = $null
            if ($_.DriverDate) { $date = [datetime]$_.DriverDate }
            [pscustomobject]@{
                Class = $_.DeviceClass; Device = $_.DeviceName; Version = $_.DriverVersion
                Date = $date; Vendor = $_.DriverProviderName
            }
        }
}

# Latest NVIDIA driver from nvidia.com for the installed GeForce (runs in background)
function Get-L3NvidiaLatest {
    $gpu = Get-CimInstance Win32_VideoController | Where-Object { $_.Name -match 'NVIDIA' } | Select-Object -First 1
    if (-not $gpu) { return $null }
    $parts = $gpu.DriverVersion -split '\.'
    $digits = ($parts[2] + $parts[3]).Substring(1)        # 32.0.16.2147 -> 62147
    $installed = $digits.Substring(0, 3) + '.' + $digits.Substring(3)
    $name = $gpu.Name -replace '^NVIDIA\s+', ''
    [xml]$list = (Invoke-WebRequest -UseBasicParsing 'https://www.nvidia.com/Download/API/lookupValueSearch.aspx?TypeID=3' -TimeoutSec 20).Content
    $prod = $list.LookupValueSearch.LookupValues.LookupValue | Where-Object { $_.Name -eq $name } | Select-Object -First 1
    if (-not $prod) { return [pscustomobject]@{ Gpu = $gpu.Name; Installed = $installed; Latest = $null; Note = 'GPU not found in NVIDIA list' } }
    $url = "https://gfwsl.geforce.com/services_toolkit/services/com/nvidia/services/AjaxDriverService.php?func=DriverManualLookup&psid=$($prod.ParentID)&pfid=$($prod.Value)&osID=57&languageCode=1033&isWHQL=1&dch=1&sort1=0&numberOfResults=1"
    $j = (Invoke-WebRequest -UseBasicParsing $url -TimeoutSec 20).Content | ConvertFrom-Json
    $info = $j.IDS[0].downloadInfo
    [pscustomobject]@{
        Gpu = $gpu.Name; Installed = $installed; Latest = $info.Version
        Released = $info.ReleaseDateTime; Url = $info.DownloadURL
        UpToDate = ([version]$installed -ge [version]$info.Version)
    }
}

# Driver updates offered by Windows Update (runs in background; needs the Windows Update service)
function Find-L3WUDrivers {
    $svc = Get-Service wuauserv -ErrorAction SilentlyContinue
    if ($svc.StartType -eq 'Disabled') { throw 'Windows Update is turned OFF (TOGGLES tab). Turn it ON to search for drivers.' }
    $session = New-Object -ComObject Microsoft.Update.Session
    $searcher = $session.CreateUpdateSearcher()
    $res = $searcher.Search("IsInstalled=0 and Type='Driver'")
    foreach ($u in $res.Updates) {
        [pscustomobject]@{ Title = $u.Title; Date = $u.DriverVerDate; Class = $u.DriverClass }
    }
}
