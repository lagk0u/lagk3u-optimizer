# lagk3u optimizer - DEEP CLEAN (runs in a background runspace)
# Only caches, temp files, logs and dumps. Never: Desktop, Documents, Downloads, Pictures, Videos,
# Music, game saves, browser passwords/cookies/history, or GPU shader caches (they prevent stutter).

function Get-L3CleanItems {
    $la = $env:LOCALAPPDATA; $w = $env:windir
    $browserCaches = foreach ($b in @("$la\Google\Chrome\User Data", "$la\Microsoft\Edge\User Data", "$la\BraveSoftware\Brave-Browser\User Data", "$la\Vivaldi\User Data", "$env:APPDATA\Opera Software\Opera Stable", "$env:APPDATA\Opera Software\Opera GX Stable")) {
        if (Test-Path $b) {
            foreach ($p in @(Get-ChildItem $b -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' }) + @(Get-Item $b)) {
                foreach ($c in 'Cache', 'Code Cache', 'GPUCache', 'Service Worker\CacheStorage') { $x = Join-Path $p.FullName $c; if (Test-Path $x) { $x } }
            }
        }
    }
    $ff = Get-ChildItem "$la\Mozilla\Firefox\Profiles" -Directory -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName 'cache2' } | Where-Object { Test-Path $_ }

    @(
        [pscustomobject]@{ Key = 'usertemp';  Name = 'Your temp files';            Default = $true;  Paths = @($env:TEMP); Warn = $null }
        [pscustomobject]@{ Key = 'wintemp';   Name = 'Windows temp files';         Default = $true;  Paths = @("$w\Temp"); Warn = $null }
        [pscustomobject]@{ Key = 'wucache';   Name = 'Windows Update downloads';   Default = $true;  Paths = @("$w\SoftwareDistribution\Download"); Warn = 'Already-installed update files. Windows re-downloads only what it still needs.' }
        [pscustomobject]@{ Key = 'docache';   Name = 'Delivery Optimization cache'; Default = $true; Paths = @("$w\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache"); Warn = $null }
        [pscustomobject]@{ Key = 'dumps';     Name = 'Crash dumps';                Default = $true;  Paths = @("$w\Minidump", "$w\MEMORY.DMP", "$la\CrashDumps", "$w\LiveKernelReports"); Warn = $null }
        [pscustomobject]@{ Key = 'wer';       Name = 'Error reports';              Default = $true;  Paths = @("$env:ProgramData\Microsoft\Windows\WER\ReportArchive", "$env:ProgramData\Microsoft\Windows\WER\ReportQueue", "$la\Microsoft\Windows\WER"); Warn = $null }
        [pscustomobject]@{ Key = 'logs';      Name = 'Old Windows setup / servicing logs'; Default = $true; Paths = @("$w\Logs\CBS", "$w\Logs\DISM", "$w\Panther\UnattendGC"); Warn = $null }
        [pscustomobject]@{ Key = 'thumbs';    Name = 'Thumbnail + icon cache';     Default = $true;  Paths = @(Get-ChildItem "$la\Microsoft\Windows\Explorer" -Filter '*cache_*.db' -ErrorAction SilentlyContinue | ForEach-Object FullName); Warn = 'Rebuilt automatically when you open folders.' }
        [pscustomobject]@{ Key = 'browsers';  Name = 'Browser caches (not passwords, cookies or history)'; Default = $true; Paths = @($browserCaches) + @($ff); Warn = 'Close your browsers first for a full clean.' }
        [pscustomobject]@{ Key = 'recycle';   Name = 'Recycle Bin';                Default = $false; Paths = @(); Warn = 'Files in the Recycle Bin are deleted for good.' }
        [pscustomobject]@{ Key = 'winold';    Name = 'Previous Windows installation (Windows.old)'; Default = $false; Paths = @("$env:SystemDrive\Windows.old"); Warn = 'After this you cannot roll back to the previous Windows version.' }
    )
}

function Get-L3FolderSize($p) {
    if (-not (Test-Path -LiteralPath $p)) { return 0 }
    $i = Get-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue
    if (-not $i.PSIsContainer) { return [int64]$i.Length }
    $s = (Get-ChildItem -LiteralPath $p -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    if ($s) { [int64]$s } else { 0 }
}

function Measure-L3Clean {
    foreach ($it in Get-L3CleanItems) {
        $bytes = 0
        if ($it.Key -eq 'recycle') {
            try { $sh = New-Object -ComObject Shell.Application; $bytes = ($sh.Namespace(10).Items() | Measure-Object -Property Size -Sum).Sum } catch {}
        } elseif ($it.Key -in 'usertemp', 'wintemp') {
            # count only what the clean will really delete (older than a day)
            $cut = (Get-Date).AddDays(-1)
            foreach ($p in $it.Paths) {
                foreach ($c in (Get-ChildItem -LiteralPath $p -Force -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt $cut })) { $bytes += Get-L3FolderSize $c.FullName }
            }
        } else { foreach ($p in $it.Paths) { $bytes += Get-L3FolderSize $p } }
        [pscustomobject]@{ Key = $it.Key; Name = $it.Name; Default = $it.Default; Warn = $it.Warn; Bytes = [int64]$bytes }
    }
}

# Deletes the content of the selected items. Files in use are skipped (that is normal).
function Invoke-L3Clean([string[]]$Keys) {
    $out = New-Object System.Collections.ArrayList
    $free0 = (Get-PSDrive ($env:SystemDrive.TrimEnd(':'))).Free
    foreach ($it in (Get-L3CleanItems | Where-Object { $Keys -contains $_.Key })) {
        $before = 0; foreach ($p in $it.Paths) { $before += Get-L3FolderSize $p }
        switch ($it.Key) {
            'recycle' { Clear-RecycleBin -Force -ErrorAction SilentlyContinue }
            'docache' { try { Delete-DeliveryOptimizationCache -Force -ErrorAction Stop } catch { foreach ($p in $it.Paths) { Get-ChildItem -LiteralPath $p -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue } } }
            'wucache' {
                $run = @(Get-Service wuauserv, bits -ErrorAction SilentlyContinue | Where-Object Status -eq 'Running')
                $run | Stop-Service -Force -ErrorAction SilentlyContinue
                foreach ($p in $it.Paths) { Get-ChildItem -LiteralPath $p -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue }
                $run | Start-Service -ErrorAction SilentlyContinue
            }
            'winold' {
                $p = $it.Paths[0]
                if (Test-Path $p) {
                    & takeown.exe /F $p /R /A /D Y 2>&1 | Out-Null
                    & icacls.exe $p /grant '*S-1-5-32-544:F' /T /C /Q 2>&1 | Out-Null
                    Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
                }
            }
            { $_ -in 'usertemp', 'wintemp' } {
                # only what is older than a day: programs running now may still need their temp files
                $cut = (Get-Date).AddDays(-1)
                foreach ($p in $it.Paths) {
                    Get-ChildItem -LiteralPath $p -Force -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt $cut } |
                        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
                }
            }
            default {
                foreach ($p in $it.Paths) {
                    if (-not (Test-Path -LiteralPath $p)) { continue }
                    $i = Get-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue
                    if ($i.PSIsContainer) { Get-ChildItem -LiteralPath $p -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue }
                    else { Remove-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue }
                }
            }
        }
        $after = 0; foreach ($p in $it.Paths) { $after += Get-L3FolderSize $p }
        [void]$out.Add(("  {0}: {1:N0} MB freed{2}" -f $it.Name, (($before - $after) / 1MB), $(if ($after -gt 1MB) { " ($([math]::Round($after / 1MB)) MB kept: in use or newer than 24 h)" } else { '' })))
    }
    $free1 = (Get-PSDrive ($env:SystemDrive.TrimEnd(':'))).Free
    [void]$out.Add(("  TOTAL: {0:N2} GB more free space on {1} (now {2:N1} GB free)" -f (($free1 - $free0) / 1GB), $env:SystemDrive, ($free1 / 1GB)))
    $out
}

# Windows component store cleanup (old versions of updated system files). Takes several minutes.
function Invoke-L3ComponentCleanup {
    $free0 = (Get-PSDrive ($env:SystemDrive.TrimEnd(':'))).Free
    $r = & dism.exe /Online /Cleanup-Image /StartComponentCleanup /NoRestart 2>&1 | Out-String
    $free1 = (Get-PSDrive ($env:SystemDrive.TrimEnd(':'))).Free
    $ok = if ($LASTEXITCODE -eq 0) { 'completed' } else { "exit code $LASTEXITCODE" }
    "  component store cleanup ${ok}: {0:N2} GB freed" -f (($free1 - $free0) / 1GB)
}
