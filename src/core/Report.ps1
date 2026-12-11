# lagk3u optimizer - export an HTML report (one file, screenshots embedded) to send to anyone.

function ConvertTo-L3Html([string]$s) { [System.Net.WebUtility]::HtmlEncode($s) }

function New-L3Report {
    param([string]$OutFile, [string]$BenchDir)
    $os = Get-L3OsInfo; $sp = Get-L3Specs; $ck = Get-L3Checks $sp; $drv = @(Get-L3Drivers)
    $sb = New-Object System.Text.StringBuilder
    $add = { param($t) [void]$sb.AppendLine($t) }
    & $add @"
<!DOCTYPE html><html><head><meta charset="utf-8"><title>lagk3u report - $(ConvertTo-L3Html $env:COMPUTERNAME)</title>
<style>
body{background:#000;color:#b8ffc8;font-family:Consolas,monospace;margin:32px;max-width:1100px}
h1{color:#00ff41;text-shadow:0 0 12px #00ff41;margin:0}h2{color:#00ff41;border-bottom:1px solid #0f3;padding-bottom:4px;margin-top:28px}
table{border-collapse:collapse;width:100%}td,th{padding:4px 10px;border-bottom:1px solid #0a3317;text-align:left;vertical-align:top}
th{color:#00a82b}.ok{color:#00ff41}.warn{color:#ffc83b}.info{color:#7fbf8f}.bad{color:#ff3b3b}.dim{color:#7fbf8f}
img{max-width:100%;border:1px solid #0a3317}.grid{display:grid;grid-template-columns:1fr 1fr;gap:12px}
</style></head><body>
<h1>LAGK3U // SYSTEM REPORT</h1><div class="dim">generated $(Get-Date -Format 'yyyy-MM-dd HH:mm') by lagk3u optimizer v$script:Version - built with Claude Code</div>
"@
    & $add '<h2>WINDOWS</h2><table>'
    & $add "<tr><th>System</th><td>$(ConvertTo-L3Html "$($os.Name) $($os.Edition) $($os.Version) (build $($os.Build))")</td></tr>"
    $custom = if ($os.Custom.Count) { ($os.Custom | ForEach-Object { $_.Name }) -join ', ' } else { 'none (stock Windows)' }
    & $add "<tr><th>Custom OS</th><td>$(ConvertTo-L3Html $custom)</td></tr></table>"

    & $add '<h2>HARDWARE</h2><table>'
    $rows = [ordered]@{ Model = $sp.Model; CPU = "$($sp.Cpu) - $($sp.CpuCores)"; RAM = "$($sp.RamGB) GB, $($sp.RamModules) module(s), $($sp.RamSpeed) MT/s, $(if ($sp.RamChannels -ge 2) { 'dual' } else { 'single' }) channel"; 'Board / BIOS' = "$($sp.Board) - $($sp.Bios)" }
    foreach ($g in $sp.Gpus) { $rows["GPU $($sp.Gpus.IndexOf($g) + 1)"] = "$($g.Name)$(if ($g.VramGB) { " ($($g.VramGB) GB)" }) - driver $($g.Driver)" }
    foreach ($d in $sp.Disks) { $rows["Disk $($sp.Disks.IndexOf($d) + 1)"] = "$($d.Model) - $($d.SizeGB) GB" }
    if ($sp.Display) { $rows.Screen = "$($sp.Display[0])x$($sp.Display[1]) @ $($sp.Display[2]) Hz (max $($sp.Display[3]) Hz)" }
    foreach ($k in $rows.Keys) { & $add "<tr><th>$k</th><td>$(ConvertTo-L3Html $rows[$k])</td></tr>" }
    & $add '</table>'

    & $add '<h2>CHECKS</h2><table>'
    foreach ($c in $ck) { & $add "<tr><td class='$($c.Status)'>[$($c.Status.ToUpper())]</td><td class='$($c.Status)'>$(ConvertTo-L3Html $c.Title)</td><td class='dim'>$(ConvertTo-L3Html $c.Detail)</td></tr>" }
    & $add '</table>'

    & $add '<h2>TWEAKS</h2><table><tr><th>Area</th><th>Tweak</th><th>Level</th><th>State</th></tr>'
    foreach ($t in ($script:L3Tweaks | Where-Object { $_.Type -ne 'Choice' } | Sort-Object Category)) {
        $on = $false; try { $on = [bool](& $t.IsOn) } catch {}
        $st = if ($t.Type -eq 'Toggle') { if ($on) { "<span class='ok'>feature ON</span>" } else { "<span class='bad'>feature OFF</span>" } } else { if ($on) { "<span class='ok'>APPLIED</span>" } else { "<span class='dim'>default</span>" } }
        & $add "<tr><td class='dim'>$($t.Category)</td><td>$(ConvertTo-L3Html $t.Name)</td><td class='dim'>$($t.Level)</td><td>$st</td></tr>"
    }
    & $add '</table>'

    $before = $null; $after = $null
    $bf = Join-Path $BenchDir 'before.json'; $af = Join-Path $BenchDir 'after.json'
    if (Test-Path $bf) { $before = Get-Content $bf -Raw | ConvertFrom-Json }
    if (Test-Path $af) { $after = Get-Content $af -Raw | ConvertFrom-Json }
    if ($before -or $after) {
        & $add '<h2>BEFORE / AFTER</h2><table><tr><th>Metric</th><th>Before</th><th>After</th><th>Change</th></tr>'
        $names = [ordered]@{ CpuAvg = 'CPU usage %'; DpcPct = 'DPC time %'; InterruptPct = 'Interrupt time %'; InterruptsPs = 'Interrupts /s'; RamUsedGB = 'RAM in use GB'; Processes = 'Processes'; Threads = 'Threads'; Handles = 'Handles'; Services = 'Running services'; StartupApps = 'Startup apps'; PingMs = 'Ping ms'; JitterMs = 'Jitter ms'; PacketLoss = 'Packet loss %' }
        foreach ($k in $names.Keys) {
            $b = if ($before) { $before.Metrics.$k }; $a = if ($after) { $after.Metrics.$k }
            $chg = ''; $cls = 'dim'
            if ($null -ne $b -and $null -ne $a) { $d = [double]$a - [double]$b; $chg = '{0:+0.##;-0.##;0}' -f $d; if ($d -lt 0) { $cls = 'ok' } elseif ($d -gt 0) { $cls = 'bad' } }
            & $add "<tr><td>$($names[$k])</td><td>$b</td><td>$a</td><td class='$cls'>$chg</td></tr>"
        }
        & $add '</table><div class="grid">'
        foreach ($s in @($before, $after)) {
            if ($s -and $s.Screenshot -and (Test-Path $s.Screenshot)) {
                $b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($s.Screenshot))
                & $add "<div><div class='dim'>Task Manager - $($s.Label) ($($s.Time))</div><img src='data:image/png;base64,$b64'></div>"
            }
        }
        & $add '</div>'
    }

    & $add '<h2>DRIVERS</h2><table>'
    foreach ($d in $drv) { & $add "<tr><td class='dim'>$($d.Class)</td><td>$(ConvertTo-L3Html $d.Device)</td><td>$($d.Version)</td><td class='dim'>$(if ($d.Date) { $d.Date.ToString('yyyy-MM-dd') })</td></tr>" }
    & $add '</table><p class="dim">lagk3u optimizer - open source, every change can be undone.</p></body></html>'
    [IO.File]::WriteAllText($OutFile, $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
    $OutFile
}

# Zip with everything a friend needs (program + README), saved on the Desktop.
function New-L3SharePackage {
    param([string]$ProjectRoot, [string]$OutDir = ([Environment]::GetFolderPath('Desktop')))
    $stage = Join-Path $env:TEMP "lagk3u-share-$(Get-Random)"
    $dir = Join-Path $stage 'lagk3u optimizer'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    Copy-Item (Join-Path $ProjectRoot 'lagk3u optimizer.cmd') $dir
    Copy-Item (Join-Path $ProjectRoot 'src') $dir -Recurse
    @"
LAGK3U OPTIMIZER v$script:Version
================================

1. Extract this zip (right click > Extract All). Do not run it from inside the zip.
2. Double-click "lagk3u optimizer.cmd" and allow administrator rights.
3. If Windows says "Windows protected your PC": click "More info" > "Run anyway".
   (It says that for every program without a paid certificate.)

Start with DASHBOARD > SNAPSHOT // BEFORE, then PRESETS > SAFE or GAMING,
restart, then DASHBOARD > SNAPSHOT // AFTER to see the difference.

- Open source: every file is plain text (.ps1 / .cmd / .cs / .xaml). Read it with Notepad.
- Every change is backed up and can be undone (switch it back, or PRESETS > UNDO PRESET).
  Backups + log: C:\ProgramData\lagk3u
- Updates: at start it asks GitHub if there is a newer lagk3u version and asks you before
  updating (switch it off in SYSTEM > UPDATES). It only downloads drivers when you press install.
- Built with Claude Code.
"@ | Set-Content (Join-Path $dir 'README.txt') -Encoding UTF8
    $zip = Join-Path $OutDir "lagk3u-optimizer-v$script:Version.zip"
    if (Test-Path $zip) { Remove-Item $zip -Force }
    Compress-Archive -Path $dir -DestinationPath $zip
    Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
    $zip
}
