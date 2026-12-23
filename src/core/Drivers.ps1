# lagk3u optimizer - DRIVER UPDATES (runs in background runspaces)
# Sources: Windows Update (Microsoft-signed drivers from the hardware makers) and nvidia.com.
# Firmware/BIOS updates are listed but never pre-selected. Every downloaded installer is checked
# for a valid NVIDIA digital signature before it is started.

function Find-L3DriverUpdates {
    param([string]$Root)
    . (Join-Path $Root 'core\SystemInfo.ps1')
    $out = [ordered]@{ Nvidia = $null; WU = @(); WUError = $null; Notes = @() }

    try { $out.Nvidia = Get-L3NvidiaLatest } catch { $out.Notes += "NVIDIA check failed: $($_.Exception.Message)" }

    $gpus = (Get-CimInstance Win32_VideoController).Name -join ' | '
    if ($gpus -match 'AMD|Radeon') { $out.Notes += 'AMD Radeon: get the latest driver with AMD Software (amd.com/support, "Auto-Detect and Install").' }
    if ($gpus -match 'Intel') { $out.Notes += 'Intel graphics / Wi-Fi / Bluetooth: Windows Update covers most; newest ones via Intel Driver & Support Assistant (intel.com/dsa).' }

    $svc = Get-Service wuauserv -ErrorAction SilentlyContinue
    if ($svc.StartType -eq 'Disabled') { $out.WUError = 'Windows Update is turned OFF (TOGGLES). Turn it ON to search for drivers.' }
    else {
        try {
            $s = New-Object -ComObject Microsoft.Update.Session
            $q = $s.CreateUpdateSearcher(); $q.ServerSelection = 2      # ask Microsoft's servers directly
            $res = $q.Search("IsInstalled=0 and Type='Driver'")
            $biosDate = (Get-CimInstance Win32_BIOS).ReleaseDate
            $out.WU = @(foreach ($u in $res.Updates) {
                $isFw = ($u.DriverClass -match 'Firmware' -or $u.Title -match 'Firmware|BIOS')
                # Windows Update sometimes offers the SAME (or an older) BIOS again: never show that
                if ($isFw -and $u.DriverVerDate -and $biosDate -and ([datetime]$u.DriverVerDate).Date -le $biosDate.Date) {
                    $out.Notes += "Firmware '$($u.Title)' hidden: it is not newer than your BIOS ($((Get-CimInstance Win32_BIOS).SMBIOSBIOSVersion))."
                    continue
                }
                [pscustomobject]@{
                    Id = $u.Identity.UpdateID; Title = $u.Title; Class = $u.DriverClass
                    Date = $(if ($u.DriverVerDate) { ([datetime]$u.DriverVerDate).ToString('yyyy-MM-dd') } else { '' })
                    Firmware = ($u.DriverClass -match 'Firmware' -or $u.Title -match 'Firmware|BIOS')
                    Network = ($u.DriverClass -match '^Net' -or $u.Title -match 'Ethernet|Wireless|Wi-?Fi|WLAN|LAN\b|Network')
                    SizeMB = [math]::Round($u.MaxDownloadSize / 1MB, 0)
                }
            })
        } catch { $out.WUError = "Windows Update search failed: $($_.Exception.Message)" }
    }
    [pscustomobject]$out
}

# Downloads + installs the chosen Windows Update drivers. $State is a synchronized hashtable for progress.
function Install-L3WUDrivers {
    param([string[]]$Ids, $State)
    # some drivers only install after another one finished: failed ones get one automatic retry
    $first = @(Install-L3WUDriversOnce $Ids $State)
    $failed = @($first | Where-Object { $_ -match '^\s+\[FAILED\]' })
    if (-not $failed.Count) { return $first }
    $State.Msg = "retrying $($failed.Count) driver(s)..."
    $retry = @(Install-L3WUDriversOnce $Ids $State)
    @($first | Where-Object { $_ -notmatch '^\s+\[FAILED\]' -and $_ -notmatch 'RESTART|done, no restart' }) + @('  retry:') + $retry
}

function Install-L3WUDriversOnce {
    param([string[]]$Ids, $State)
    $s = New-Object -ComObject Microsoft.Update.Session
    $q = $s.CreateUpdateSearcher(); $q.ServerSelection = 2
    $State.Msg = 'finding the selected drivers...'
    $res = $q.Search("IsInstalled=0 and Type='Driver'")
    $col = New-Object -ComObject Microsoft.Update.UpdateColl
    foreach ($u in $res.Updates) { if ($Ids -contains $u.Identity.UpdateID) { [void]$col.Add($u) } }
    if ($col.Count -eq 0) { return @('nothing to install (already installed?)') }
    $State.Msg = "downloading $($col.Count) driver(s)..."
    $dl = $s.CreateUpdateDownloader(); $dl.Updates = $col; [void]$dl.Download()
    $State.Msg = "installing $($col.Count) driver(s)..."
    $in = $s.CreateUpdateInstaller(); $in.Updates = $col
    $r = $in.Install()
    $lines = for ($i = 0; $i -lt $col.Count; $i++) {
        $ur = $r.GetUpdateResult($i)
        $code = $ur.ResultCode          # 2 = succeeded, 3 = succeeded with errors, 4 = failed
        $txt = @{ 2 = 'OK'; 3 = 'OK (with warnings)'; 4 = 'FAILED'; 5 = 'aborted' }[[int]$code]
        $why = ''
        if ($code -ge 4) {
            $hr = '0x{0:X8}' -f $ur.HResult
            $known = @{ '0x80240017' = 'not for this PC any more'; '0x800F0247' = 'device not connected right now'; '0x80070103' = 'a same or newer driver is already installed'; '0x800F020B' = 'device not connected right now'; '0x80240022' = 'all updates failed' }
            $why = " ($hr$(if ($known[$hr]) { ': ' + $known[$hr] }))"
        }
        "  [$txt] $($col.Item($i).Title)$why"
    }
    @($lines) + $(if ($r.RebootRequired) { '  RESTART Windows to finish the driver install.' } else { '  done, no restart needed.' })
}

# Downloads the official NVIDIA driver, checks its digital signature, then starts NVIDIA's installer.
function Install-L3NvidiaDriver {
    param([string]$Url, $State)
    if ($Url -notmatch '^https://([a-z0-9-]+\.)*nvidia\.com/') { throw "refusing a non-nvidia.com URL: $Url" }
    $dir = Join-Path $env:ProgramData 'lagk3u\downloads'; New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $file = Join-Path $dir (Split-Path $Url -Leaf)
    $req = [System.Net.HttpWebRequest]::Create($Url)
    $resp = $req.GetResponse(); $total = $resp.ContentLength
    $in = $resp.GetResponseStream(); $fs = [IO.File]::Create($file)
    $buf = New-Object byte[] 1048576; $done = 0
    try {
        while (($n = $in.Read($buf, 0, $buf.Length)) -gt 0) {
            $fs.Write($buf, 0, $n); $done += $n
            $State.Msg = ('downloading NVIDIA driver: {0:N0} / {1:N0} MB' -f ($done / 1MB), ($total / 1MB))
        }
    } finally { $fs.Close(); $in.Close(); $resp.Close() }
    $sig = Get-AuthenticodeSignature $file
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'NVIDIA Corporation') {
        Remove-Item $file -Force -ErrorAction SilentlyContinue
        throw "signature check FAILED ($($sig.Status)) - file deleted, nothing installed"
    }
    $State.Msg = 'signature OK (NVIDIA Corporation). Starting the NVIDIA installer...'
    Start-Process $file
    @("  downloaded + verified: $(Split-Path $file -Leaf) (signed by NVIDIA Corporation)", '  the NVIDIA installer is open: choose Express, it restarts the screen a few times.')
}
