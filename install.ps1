# lagk3u optimizer - download the latest release from GitHub, check it, install it, start it
#   irm https://raw.githubusercontent.com/lagk0u/lagk3u-optimizer/main/install.ps1 | iex
# Keep this file plain ASCII: Windows PowerShell 5.1 can misread other characters through irm.

function Install-Lagk3u {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'   # the progress bar makes downloads very slow in 5.1
    $repo = 'lagk0u/lagk3u-optimizer'
    $dest = Join-Path $env:LOCALAPPDATA 'lagk3u-optimizer'
    $ua   = @{ 'User-Agent' = 'lagk3u-optimizer' }
    $tmp  = Join-Path ([IO.Path]::GetTempPath()) ('lagk3u-install-' + [guid]::NewGuid().ToString('N'))
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    try {
        Write-Host 'Looking for the latest version...'
        $rel = Invoke-RestMethod -UseBasicParsing -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers $ua
        $zipUrl = ($rel.assets | Where-Object { $_.name -like '*.zip' }    | Select-Object -First 1).browser_download_url
        $shaUrl = ($rel.assets | Where-Object { $_.name -like '*.sha256' } | Select-Object -First 1).browser_download_url
        if (-not $zipUrl -or -not $shaUrl) { throw 'the release has no zip or no .sha256 file' }

        Write-Host "Downloading $($rel.tag_name)..."
        New-Item -ItemType Directory -Force -Path $tmp | Out-Null
        $zip = Join-Path $tmp 'app.zip'
        $sha = Join-Path $tmp 'app.sha256'
        Invoke-WebRequest -UseBasicParsing -Uri $zipUrl -OutFile $zip -Headers $ua
        Invoke-WebRequest -UseBasicParsing -Uri $shaUrl -OutFile $sha -Headers $ua

        $want = ((Get-Content $sha -Raw).Trim() -split '\s+')[0]
        $have = (Get-FileHash $zip -Algorithm SHA256).Hash
        if ($want -ne $have) { throw 'damaged download (SHA-256 mismatch), nothing was installed' }

        $x = Join-Path $tmp 'x'
        Expand-Archive -LiteralPath $zip -DestinationPath $x -Force
        $main = Get-ChildItem $x -Recurse -Filter 'lagk3u.ps1' | Where-Object { $_.Directory.Name -eq 'src' } | Select-Object -First 1
        if (-not $main) { throw 'the zip does not contain src\lagk3u.ps1' }

        New-Item -ItemType Directory -Force -Path $dest | Out-Null
        Copy-Item (Join-Path $main.Directory.Parent.FullName '*') $dest -Recurse -Force
        Write-Host "Installed $($rel.tag_name) in $dest" -ForegroundColor Green

        # Windows asks for administrator rights here
        Start-Process -FilePath (Join-Path $dest 'lagk3u optimizer.cmd')
    }
    catch { Write-Host "Install failed: $($_.Exception.Message)" -ForegroundColor Red }
    finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}

Install-Lagk3u
