# Builds a GitHub release of lagk3u optimizer and (with -Publish) uploads it.
#   1. raise $script:Version in src\lagk3u.ps1
#   2. run:  powershell -File dev\Make-Release.ps1 -Publish -Notes "what changed"
# Friends' copies see the new release at their next start and ask to update.
param([switch]$Publish, [string]$Notes = '')
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$env:PATH += ';C:\Program Files\GitHub CLI'

$ver = [regex]::Match((Get-Content "$root\src\lagk3u.ps1" -Raw), "\`$script:Version = '([\d.]+)'").Groups[1].Value
if (-not $ver) { throw 'version not found in src\lagk3u.ps1' }

# no parse errors allowed in a release
$bad = Get-ChildItem "$root\src" -Recurse -Filter *.ps1 | ForEach-Object {
    $e = $null; [void][System.Management.Automation.Language.Parser]::ParseFile($_.FullName, [ref]$null, [ref]$e)
    if ($e) { "$($_.Name): $($e[0].Message)" } }
if ($bad) { throw "parse errors:`n$($bad -join "`n")" }
$null = Get-Content "$root\src\lang\el.json" -Raw | ConvertFrom-Json

$out = Join-Path $root 'dist'
New-Item -ItemType Directory -Force -Path $out | Out-Null
Get-ChildItem $out | Remove-Item -Force
. "$root\src\core\Engine.ps1"; . "$root\src\core\Report.ps1"
$script:Version = $ver
$zip = New-L3SharePackage $root $out
$hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
"$hash  $(Split-Path $zip -Leaf)" | Set-Content "$zip.sha256" -Encoding ASCII
"built v$ver -> $zip"
"sha256 $hash"
# keep the friends zip on the Desktop the same as the release
Copy-Item $zip ([Environment]::GetFolderPath('Desktop')) -Force

if ($Publish) {
    Push-Location $root
    try {
        git add -A
        git commit -q -m "lagk3u optimizer v$ver" 2>$null
        git push -q origin HEAD
        if (-not $Notes) { $Notes = "lagk3u optimizer v$ver" }
        # notes go through a file: quotes and new lines in them would break the command line
        $nf = Join-Path $out 'notes.md'; $Notes | Set-Content $nf -Encoding UTF8
        gh release create "v$ver" $zip "$zip.sha256" --title "lagk3u optimizer v$ver" --notes-file $nf
        if ($LASTEXITCODE -ne 0) { throw "gh release create failed (exit $LASTEXITCODE)" }
        "published v$ver"
    } finally { Pop-Location }
}
