# lagk3u optimizer - automatic updates from GitHub Releases
# src\update.json holds the repository ("owner/name"). The app asks GitHub for the latest release,
# and if it is newer it downloads the release zip, checks it, copies the new files over this copy
# and restarts. Your settings, backups and log live in C:\ProgramData\lagk3u and are not touched.

function Get-L3UpdateRepo([string]$SrcRoot) {
    $f = Join-Path $SrcRoot 'update.json'
    if (-not (Test-Path $f)) { return $null }
    try { $r = (Get-Content $f -Raw | ConvertFrom-Json).repo } catch { return $null }
    if ($r -match '^[\w.-]+/[\w.-]+$') { $r } else { $null }
}

# -> $null (no repo / offline) or { Version, Tag, Notes, ZipUrl, Sha256Url, Newer }
function Get-L3LatestRelease([string]$SrcRoot, [string]$Current) {
    $repo = Get-L3UpdateRepo $SrcRoot
    if (-not $repo) { return $null }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $rel = Invoke-RestMethod -UseBasicParsing -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers @{ 'User-Agent' = 'lagk3u-optimizer' } -TimeoutSec 15
    $ver = ($rel.tag_name -replace '^v', '')
    $zip = $rel.assets | Where-Object { $_.name -like '*.zip' } | Select-Object -First 1
    $sha = $rel.assets | Where-Object { $_.name -like '*.sha256' } | Select-Object -First 1
    $newer = $false
    try { $newer = ([version]$ver -gt [version]$Current) } catch {}
    [pscustomobject]@{
        Version = $ver; Tag = $rel.tag_name; Notes = [string]$rel.body
        ZipUrl = $zip.browser_download_url; Sha256Url = $sha.browser_download_url; Newer = $newer
    }
}

# Step 1 (while the app runs): download, verify (SHA-256 published next to the zip), extract.
# Returns the folder with the new program. Nothing of the installed copy is changed yet.
function Get-L3UpdatePackage([pscustomobject]$Release) {
    if (-not $Release.ZipUrl -or $Release.ZipUrl -notmatch '^https://(github\.com|objects\.githubusercontent\.com)/') { throw 'release has no GitHub zip' }
    $tmp = Join-Path $env:TEMP "lagk3u-update-$($Release.Version)"
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    $zip = Join-Path $tmp 'update.zip'
    Invoke-WebRequest -UseBasicParsing -Uri $Release.ZipUrl -OutFile $zip -TimeoutSec 120 -Headers @{ 'User-Agent' = 'lagk3u-optimizer' }
    if ($Release.Sha256Url) {
        # GitHub serves the .sha256 as binary, so save it and read it as text
        $shaFile = Join-Path $tmp 'update.sha256'
        Invoke-WebRequest -UseBasicParsing -Uri $Release.Sha256Url -OutFile $shaFile -TimeoutSec 30 -Headers @{ 'User-Agent' = 'lagk3u-optimizer' }
        $want = ((Get-Content $shaFile -Raw).Trim() -split '\s+')[0].ToLower()
        $have = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
        if ($want -ne $have) { throw "download damaged (SHA-256 mismatch) - nothing was changed" }
    }
    Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $tmp 'x') -Force
    $new = Get-ChildItem (Join-Path $tmp 'x') -Recurse -Filter 'lagk3u.ps1' | Where-Object { $_.Directory.Name -eq 'src' } | Select-Object -First 1
    if (-not $new) { throw 'the release zip does not contain src\lagk3u.ps1 - nothing was changed' }
    $new.Directory.Parent.FullName
}

# Step 2: a small helper waits until this app has closed (its files are free then),
# copies the new files over the old ones, and starts lagk3u again. Log: C:\ProgramData\lagk3u\update.log
function Start-L3UpdateApply([string]$PkgRoot, [string]$AppRoot, [int]$AppPid) {
    $helper = Join-Path (Split-Path $PkgRoot) 'apply-update.ps1'
    @'
param([string]$Pkg, [string]$App, [int]$AppPid)
$log = Join-Path $env:ProgramData 'lagk3u\update.log'
function Out-Log([string]$m) { Add-Content -Path $log -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  $m" -Encoding UTF8 }
try { Wait-Process -Id $AppPid -Timeout 60 -ErrorAction Stop } catch {}
$ok = $false
for ($i = 1; $i -le 20 -and -not $ok; $i++) {
    try {
        Copy-Item (Join-Path $Pkg 'src\*') (Join-Path $App 'src') -Recurse -Force -ErrorAction Stop
        foreach ($f in 'lagk3u optimizer.cmd', 'README.txt', 'README.md', 'LICENSE') {
            $p = Join-Path $Pkg $f
            if (Test-Path $p) { Copy-Item $p $App -Force -ErrorAction Stop }
        }
        $ok = $true
    } catch { Out-Log "try $i : $($_.Exception.Message)"; Start-Sleep -Seconds 1 }
}
Out-Log $(if ($ok) { "update installed in $App" } else { "update FAILED: files stayed in use" })
Start-Process -FilePath (Join-Path $App 'lagk3u optimizer.cmd')
if ($ok) { Remove-Item (Split-Path $Pkg -Parent | Split-Path -Parent) -Recurse -Force -ErrorAction SilentlyContinue }
'@ | Set-Content -Path $helper -Encoding UTF8
    Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$helper`"", '-Pkg', "`"$PkgRoot`"", '-App', "`"$AppRoot`"", '-AppPid', $AppPid)
}
