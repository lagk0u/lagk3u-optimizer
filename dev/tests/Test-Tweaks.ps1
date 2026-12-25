# lagk3u - round-trip test of every tweak on this PC:
#   record state -> apply / switch -> verify -> undo -> verify the original is back.
# Leaves the PC as it was. Run as administrator.
param([string[]]$Only, [string[]]$Skip = @('gaming.gamebarapp'))   # app removal: undo would open the Store

$Root = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'src'
. "$Root\core\Engine.ps1"
foreach ($f in 'Toggles', 'Network', 'Gaming', 'Latency', 'Laptop', 'Mouse', 'Taskbar') { . "$Root\tweaks\$f.ps1" }
. "$Root\core\NvApi.ps1"; . "$Root\tweaks\Nvidia.ps1"
. "$Root\tweaks\Privacy.ps1"; . "$Root\tweaks\Services.ps1"; . "$Root\tweaks\Updates.ps1"
$script:L3OnLog = $null

$bk = $script:L3BackupFile
$saved = if (Test-Path $bk) { Get-Content $bk -Raw } else { $null }

function Test-State($t) { try { [bool](& $t.IsOn) } catch { "ERR: $($_.Exception.Message)" } }

$runBefore = @(Get-Service -ErrorAction SilentlyContinue | Where-Object Status -eq 'Running' | ForEach-Object Name)
$results = foreach ($t in $script:L3Tweaks) {
    if ($t.Type -eq 'Choice') { continue }
    if ($Only -and $Only -notcontains $t.Id) { continue }
    if ($Skip -contains $t.Id) { continue }
    $before = Test-State $t
    $steps = @()
    try {
        $want = -not $before                  # flip it
        Invoke-L3Toggle $t $want
        $mid = Test-State $t
        $steps += "flip->$mid"
        Invoke-L3Toggle $t $before            # flip back
        $after = Test-State $t
        $steps += "back->$after"
        # a toggle/tweak that started without a backup should leave none behind
        $store = Get-L3Backup
        if ($store.ContainsKey($t.Id)) { $store.Remove($t.Id); Save-L3Backup $store }
        $ok = (($mid -eq $want) -and ($after -eq $before)) -or ($t.DefaultIsTarget -and $mid -eq $before -and $after -eq $before)
        [pscustomobject]@{ Id = $t.Id; Before = $before; Flipped = $mid; Restored = $after; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }) }
    } catch {
        [pscustomobject]@{ Id = $t.Id; Before = $before; Flipped = '-'; Restored = '-'; Result = "ERROR $($_.Exception.Message)" }
    }
}
if ($null -ne $saved) { Set-Content $bk $saved -Encoding UTF8 } elseif (Test-Path $bk) { Remove-Item $bk }
$results | Format-Table -AutoSize | Out-String -Width 200
Start-Sleep -Seconds 3
$runAfter = @(Get-Service -ErrorAction SilentlyContinue | Where-Object Status -eq 'Running' | ForEach-Object Name)
$lost = @($runBefore | Where-Object { $runAfter -notcontains $_ })
if ($lost.Count) { "Services that were running before but not after: $($lost -join ', ')" } else { 'Running services: same as before the test.' }


