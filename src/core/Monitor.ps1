# lagk3u optimizer - live temperatures / clocks / throttling (runs in a background runspace)
# Sources: ACPI thermal zone (CPU area, laptops mostly), Windows CPU clock limit, nvidia-smi (NVIDIA driver).

function Get-L3Sensors {
    $r = [ordered]@{ CpuTemp = $null; CpuMax = $null; CpuLimit = $null; GpuName = $null; GpuTemp = $null; GpuClock = $null; GpuClockMax = $null; GpuPower = $null; GpuUtil = $null; GpuReasons = @(); Warnings = @() }

    $z = Get-CimInstance -Namespace root\wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction SilentlyContinue |
         ForEach-Object { $_.CurrentTemperature / 10 - 273.15 } | Where-Object { $_ -gt 0 -and $_ -lt 130 } | Measure-Object -Maximum
    if ($z.Count) { $r.CpuTemp = [math]::Round($z.Maximum, 0) }

    try { $p = [L3P.Power]::Cpu(); $r.CpuMax = $p[0]; $r.CpuLimit = $p[1] } catch {}

    $smi = Join-Path $env:windir 'System32\nvidia-smi.exe'
    if (Test-Path $smi) {
        $l = & $smi --query-gpu=name,temperature.gpu,clocks.gr,clocks.max.gr,power.draw,utilization.gpu,clocks_throttle_reasons.active --format=csv,noheader,nounits 2>$null | Select-Object -First 1
        if ($l) {
            $f = $l -split ',\s*'
            $r.GpuName = $f[0]; $r.GpuTemp = [int][double]$f[1]; $r.GpuClock = [int]$f[2]; $r.GpuClockMax = [int]$f[3]
            $r.GpuPower = $f[4]; $r.GpuUtil = [int]$f[5]
            $bits = [Convert]::ToInt64(($f[6] -replace '^0x', ''), 16)
            $names = @{ 0x4 = 'power limit'; 0x8 = 'hardware slowdown'; 0x20 = 'software THERMAL slowdown'; 0x40 = 'hardware THERMAL slowdown'; 0x80 = 'power brake' }
            foreach ($k in $names.Keys) { if ($bits -band $k) { $r.GpuReasons += $names[$k] } }
        }
    }

    if ($r.CpuTemp -ge 95) { $r.Warnings += "CPU at $($r.CpuTemp) C: it is thermal throttling. Clean the fans / use a cooling pad / repaste." }
    elseif ($r.CpuTemp -ge 88) { $r.Warnings += "CPU at $($r.CpuTemp) C: very hot, close to throttling." }
    if ($r.CpuMax -and $r.CpuLimit -and $r.CpuLimit -lt $r.CpuMax * 0.85) { $r.Warnings += "Windows is limiting the CPU to $([math]::Round($r.CpuLimit / $r.CpuMax * 100))% of its speed (heat or power)." }
    if ($r.GpuTemp -ge 87) { $r.Warnings += "GPU at $($r.GpuTemp) C: very hot." }
    if ($r.GpuReasons | Where-Object { $_ -match 'THERMAL' }) { $r.Warnings += 'The GPU is slowing down because of heat.' }
    [pscustomobject]$r
}
