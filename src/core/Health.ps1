# lagk3u optimizer - PC health score (runs in a background runspace)
# 100 = nothing left to improve. Points are lost for problems found by the checks
# (single-channel RAM, low refresh rate, full disk...) and for recommended tweaks not applied yet.

# loads the engine + every tweak definition into this (background) runspace
function Import-L3AllTweaks([string]$Root) {
    . (Join-Path $Root 'core\Engine.ps1')
    foreach ($f in 'Toggles', 'Network', 'Gaming', 'Latency', 'Laptop', 'Mouse', 'Taskbar') { . (Join-Path $Root "tweaks\$f.ps1") }
    . (Join-Path $Root 'core\NvApi.ps1'); . (Join-Path $Root 'tweaks\Nvidia.ps1')
    foreach ($f in 'Privacy', 'Services', 'Updates') { . (Join-Path $Root "tweaks\$f.ps1") }
    . (Join-Path $Root 'core\SystemInfo.ps1')
    . (Join-Path $Root 'core\Guard.ps1')
}

# real ON/OFF state of the given tweaks, read in the background so pages open instantly
function Get-L3TweakStates([string]$Root, [string[]]$Ids) {
    . Import-L3AllTweaks $Root
    $h = @{}
    foreach ($t in $script:L3Tweaks) {
        if ($Ids -notcontains $t.Id) { continue }
        $on = $false; try { $on = [bool](& $t.IsOn) } catch {}
        $h[$t.Id] = $on
    }
    $h
}

function Get-L3Health {
    param([string]$Root)
    . Import-L3AllTweaks $Root

    $specs = Get-L3Specs
    $checks = @(Get-L3Checks $specs)
    $warn = @($checks | Where-Object Status -eq 'warn')
    # read every tweak's real state ONCE
    $all = @($script:L3Tweaks | Where-Object { $_.Type -eq 'Tweak' -and $_.Level -and ($_.Category -ne 'laptop' -or $specs.IsLaptop) -and -not (Get-L3SkipReason $_) })
    $todo = @($all | Where-Object { $on = $false; try { $on = [bool](& $_.IsOn) } catch {}; -not $on })
    $tw = @($all | Where-Object { $_.Level -in 'safe', 'gaming' })
    $missing = @($todo | Where-Object { $_.Level -in 'safe', 'gaming' })

    # per preset: what it would still change on this PC and the trade-offs (only for those)
    $rank = @{ safe = 1; gaming = 2; extreme = 3 }
    $presets = @{}
    foreach ($lv in 'safe', 'gaming', 'extreme') {
        $p = @($todo | Where-Object { $rank[$_.Level] -le $rank[$lv] })
        $presets[$lv] = [pscustomobject]@{
            Count = $p.Count
            Total = @($all | Where-Object { $rank[$_.Level] -le $rank[$lv] }).Count
            Warn  = @($p | Where-Object Warning | ForEach-Object { [pscustomobject]@{ Short = $(if ($_.WarnShort) { $_.WarnShort } else { $_.Name }); Name = $_.Name; Full = $_.Warning } })
        }
    }

    $score = 100 - 10 * $warn.Count - [math]::Round($missing.Count / [math]::Max(1, $tw.Count) * 45)
    $score = [math]::Max(5, [math]::Min(100, $score))
    [pscustomobject]@{
        Score    = [int]$score
        Applied  = $tw.Count - $missing.Count
        Total    = $tw.Count
        Missing  = @($missing | ForEach-Object Name)
        Warnings = @($warn | ForEach-Object Title)
        RamUsed  = [math]::Round(((Get-CimInstance Win32_OperatingSystem | ForEach-Object { $_.TotalVisibleMemorySize - $_.FreePhysicalMemory }) / 1MB), 1)
        RamTotal = $specs.RamGB
        Presets  = $presets
        Reverted = @(Get-L3Reverted | ForEach-Object Name)
        Gpu      = (($specs.Gpus | Where-Object { $_.Name -notmatch 'Intel|Microsoft Basic' } | Select-Object -First 1).Name)
    }
}
