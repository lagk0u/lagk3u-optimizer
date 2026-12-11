# Builds docs\banner.png: matrix code rain + the Greek flag drawn out of code characters.
param([string]$OutFile = (Join-Path (Split-Path $PSScriptRoot) 'docs\banner.png'), [int]$W = 1280, [int]$H = 420)
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force -Path (Split-Path $OutFile) | Out-Null
$bmp = New-Object System.Drawing.Bitmap $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
$g.Clear([System.Drawing.Color]::FromArgb(5, 8, 6))
$rnd = New-Object System.Random 1821   # 1821: the Greek War of Independence
$chars = '01アイウエオカキクケコサシスセソタチツテトナニヌネノΑΒΓΔΕΖΗΘΛΞΠΣΦΨΩ'.ToCharArray()
$cell = 14
$f = New-Object System.Drawing.Font 'Consolas', 10, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)

# background rain (green, fading columns)
for ($x = 0; $x -lt $W; $x += $cell) {
    $head = $rnd.Next(-10, [int]($H / $cell) + 10); $len = $rnd.Next(6, 26)
    for ($r = 0; $r -lt [int]($H / $cell) + 1; $r++) {
        $d = $head - $r
        $a = if ($d -ge 0 -and $d -lt $len) { [int](150 * (1 - $d / $len)) + 20 } else { 14 }
        $br = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb($a, 0, 255, 70))
        $g.DrawString([string]$chars[$rnd.Next($chars.Length)], $f, $br, $x, $r * $cell); $br.Dispose()
    }
}

# Greek flag out of characters (27:18, 9 stripes, cross in the canton)
$fx = 70; $fy = 60; $fw = 405; $fh = 270; $stripe = $fh / 9
$blue = [System.Drawing.Color]::FromArgb(13, 94, 175)
$panel = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(235, 5, 8, 6))
$g.FillRectangle($panel, $fx - 10, $fy - 10, $fw + 20, $fh + 20)
$fc = New-Object System.Drawing.Font 'Consolas', 12, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
for ($py = 0; $py -lt $fh; $py += 11) {
    for ($px = 0; $px -lt $fw; $px += 9) {
        $cx = $px + 4; $cy = $py + 5
        $isBlue = ([int][math]::Floor($cy / $stripe) % 2) -eq 0
        if ($cx -lt 5 * $stripe -and $cy -lt 5 * $stripe) {
            $isBlue = -not (($cx -ge 2 * $stripe -and $cx -lt 3 * $stripe) -or ($cy -ge 2 * $stripe -and $cy -lt 3 * $stripe))
        }
        $bg = if ($isBlue) { [System.Drawing.Color]::FromArgb(215, $blue) } else { [System.Drawing.Color]::FromArgb(225, 232, 240, 250) }
        $bb = New-Object System.Drawing.SolidBrush $bg; $g.FillRectangle($bb, $fx + $px, $fy + $py, 9, 11); $bb.Dispose()
        $col = if ($isBlue) { [System.Drawing.Color]::FromArgb(90 + $rnd.Next(120), 170, 215, 255) } else { [System.Drawing.Color]::FromArgb(60 + $rnd.Next(110), 13, 94, 175) }
        $br = New-Object System.Drawing.SolidBrush $col
        $g.DrawString([string]$chars[$rnd.Next($chars.Length)], $fc, $br, $fx + $px, $fy + $py); $br.Dispose()
    }
}
$pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(160, 0, 255, 70)), 1
$g.DrawRectangle($pen, $fx - 10, $fy - 10, $fw + 20, $fh + 20)

# title
$tx = 540
$green = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(0, 255, 70))
$glow = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(45, 0, 255, 70))
$white = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(225, 240, 235))
$dim = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(150, 0, 255, 70))
$big = New-Object System.Drawing.Font 'Consolas', 64, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
$mid = New-Object System.Drawing.Font 'Consolas', 26, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
$sm  = New-Object System.Drawing.Font 'Consolas', 18, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
$bk = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(225, 5, 8, 6))
$g.FillRectangle($bk, $tx - 20, 70, $W - $tx - 30, 255)
foreach ($o in @(-3, 3)) { $g.DrawString('LAGK3U', $big, $glow, $tx + $o, 92); $g.DrawString('LAGK3U', $big, $glow, $tx, 92 + $o) }
$g.DrawString('LAGK3U', $big, $green, $tx, 92)
$g.DrawString('_OPTIMIZER', $big, $white, $tx + 228, 92)
$g.DrawString('> made in Greece // ΦΤΙΑΓΜΕΝΟ ΣΤΗΝ ΕΛΛΑΔΑ', $mid, $green, $tx + 4, 182)
$g.DrawString('Windows 10/11 optimizer  ·  every tweak documented + undoable', $sm, $dim, $tx + 6, 230)
$g.DrawString('[ ROOT ACCESS ]  EN / ΕΛ  ·  open source  ·  MIT', $sm, $dim, $tx + 6, 262)
$g.Dispose()
$bmp.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
"banner -> $OutFile"
