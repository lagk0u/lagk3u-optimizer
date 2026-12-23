# Builds a GitHub release of lagk3u optimizer and (with -Publish) uploads it.
#   1. raise $script:Version in src\lagk3u.ps1
#   2. run:  powershell -File dev\Make-Release.ps1 -Publish -Notes "what changed"
# Friends' copies see the new release at their next start and ask to update.
param([switch]$Publish, [string]$Notes = '')
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$env:PATH += ';C:\Program Files\GitHub CLI'

# Publishing from an old copy would tag the wrong code: get the newest commits from GitHub first.
# --ff-only never overwrites local work; if it can't update cleanly we stop here.
if ($Publish) {
    Push-Location $root
    try {
        $branch = git rev-parse --abbrev-ref HEAD
        if ($LASTEXITCODE -ne 0) { throw 'this folder is not a git repository' }
        git pull -q --ff-only origin $branch
        if ($LASTEXITCODE -ne 0) { throw "git pull failed (exit $LASTEXITCODE) - nothing was published" }
    } finally { Pop-Location }
}

$ver = [regex]::Match((Get-Content "$root\src\lagk3u.ps1" -Raw), "\`$script:Version = '([\d.]+)'").Groups[1].Value
if (-not $ver) { throw 'version not found in src\lagk3u.ps1' }

# no parse errors allowed in a release
$bad = Get-ChildItem "$root\src" -Recurse -Filter *.ps1 | ForEach-Object {
    $e = $null; [void][System.Management.Automation.Language.Parser]::ParseFile($_.FullName, [ref]$null, [ref]$e)
    if ($e) { "$($_.Name): $($e[0].Message)" } }
if ($bad) { throw "parse errors:`n$($bad -join "`n")" }
# el.json may hold keys that differ only in case ("Home" / "HOME"): check it the way the app reads it
Add-Type -AssemblyName System.Web.Extensions
$null = (New-Object System.Web.Script.Serialization.JavaScriptSerializer).DeserializeObject((Get-Content "$root\src\lang\el.json" -Raw -Encoding UTF8))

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
# (the zip is no longer copied to the Desktop: the user gets it from GitHub / the in-app update)

if ($Publish) {
    Push-Location $root
    try {
        git add -A
        if ($LASTEXITCODE -ne 0) { throw "git add failed (exit $LASTEXITCODE) - nothing was published" }
        git diff --cached --quiet   # exit 1 = there is something to commit
        if ($LASTEXITCODE -ne 0) {
            git commit -q -m "lagk3u optimizer v$ver"
            if ($LASTEXITCODE -ne 0) { throw "git commit failed (exit $LASTEXITCODE) - nothing was published" }
        }
        git push -q origin HEAD
        if ($LASTEXITCODE -ne 0) { throw "git push failed (exit $LASTEXITCODE) - no release was made" }
        $commit = git rev-parse HEAD
        if (-not $Notes) { $Notes = "lagk3u optimizer v$ver" }
        # notes go through a file: quotes and new lines in them would break the command line
        $nf = Join-Path $out 'notes.md'; $Notes | Set-Content $nf -Encoding UTF8
        gh release create "v$ver" $zip "$zip.sha256" --target $commit --title "lagk3u optimizer v$ver" --notes-file $nf
        if ($LASTEXITCODE -ne 0) { throw "gh release create failed (exit $LASTEXITCODE)" }
        "published v$ver"
    } finally { Pop-Location }
}
