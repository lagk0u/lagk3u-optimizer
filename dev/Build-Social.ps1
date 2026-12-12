# Builds docs\social-preview.png (1280x640): GitHub "Social preview" image (Settings > General > Social preview).
param([string]$OutFile = (Join-Path (Split-Path $PSScriptRoot) 'docs\social-preview.png'))
Add-Type -AssemblyName System.Drawing
$W = 1280; $H = 640
$root = Split-Path $PSScriptRoot
$bmp = New-Object System.Drawing.Bitmap $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'; $g.InterpolationMode = 'HighQualityBicubic'
$g.Clear([System.Drawing.Color]::FromArgb(5, 8, 6))
$rnd = New-Object System.Random 1821
$chars = '01アイウエオカキクケコサシスセソタチツテトナニヌネノΑΒΓΔΕΖΗΘΛΞΠΣΦΨΩ'.ToCharArray()
function New-Brush($a, $r, $gg, $b) { New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb($a, $r, $gg, $b)) }
function New-Font($size, $bold = $true) { New-Object System.Drawing.Font 'Consolas', $size, $(if ($bold) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }), ([System.Drawing.GraphicsUnit]::Pixel) }

# matrix rain
$cell = 14; $f = New-Font 10
for ($x = 0; $x -lt $W; $x += $cell) {
    $head = $rnd.Next(-10, [int]($H / $cell) + 10); $len = $rnd.Next(6, 30)
    for ($r = 0; $r -lt [int]($H / $cell) + 1; $r++) {
        $d = $head - $r
        $a = if ($d -ge 0 -and $d -lt $len) { [int](140 * (1 - $d / $len)) + 18 } else { 12 }
        $br = New-Brush $a 0 255 70
        $g.DrawString([string]$chars[$rnd.Next($chars.Length)], $f, $br, $x, $r * $cell); $br.Dispose()
    }
}

# dark panel behind the text column
$bk = New-Brush 228 5 8 6
$g.FillRectangle($bk, 40, 40, 560, 560)

# small Greek flag made of characters
$fx = 64; $fy = 66; $fw = 108; $fh = 72; $stripe = $fh / 9
$blue = [System.Drawing.Color]::FromArgb(13, 94, 175)
$fc = New-Font 8
for ($py = 0; $py -lt $fh; $py += 8) {
    for ($px = 0; $px -lt $fw; $px += 6) {
        $cx = $px + 3; $cy = $py + 4
        $isBlue = ([int][math]::Floor($cy / $stripe) % 2) -eq 0
        if ($cx -lt 5 * $stripe -and $cy -lt 5 * $stripe) {
            $isBlue = -not (($cx -ge 2 * $stripe -and $cx -lt 3 * $stripe) -or ($cy -ge 2 * $stripe -and $cy -lt 3 * $stripe))
        }
        $bg = if ($isBlue) { [System.Drawing.Color]::FromArgb(225, $blue) } else { [System.Drawing.Color]::FromArgb(235, 232, 240, 250) }
        $bb = New-Object System.Drawing.SolidBrush $bg; $g.FillRectangle($bb, $fx + $px, $fy + $py, 6, 8); $bb.Dispose()
        $col = if ($isBlue) { [System.Drawing.Color]::FromArgb(80 + $rnd.Next(110), 170, 215, 255) } else { [System.Drawing.Color]::FromArgb(50 + $rnd.Next(100), 13, 94, 175) }
        $br = New-Object System.Drawing.SolidBrush $col
        $g.DrawString([string]$chars[$rnd.Next($chars.Length)], $fc, $br, $fx + $px - 1, $fy + $py - 1); $br.Dispose()
    }
}
$green = New-Brush 255 0 255 70; $glow = New-Brush 45 0 255 70
$white = New-Brush 255 225 240 235; $dim = New-Brush 160 0 255 70; $grey = New-Brush 255 150 165 155
$g.DrawString('made in Greece', (New-Font 18), $dim, 186, 86)
$g.DrawString('ΦΤΙΑΓΜΕΝΟ ΣΤΗΝ ΕΛΛΑΔΑ', (New-Font 16 $false), $grey, 186, 112)

# title
$big = New-Font 64; $ty = 168; $tx = 60
foreach ($o in @(-3, 3)) { $g.DrawString('LAGK3U', $big, $glow, $tx + $o, $ty); $g.DrawString('LAGK3U', $big, $glow, $tx, $ty + $o) }
$g.DrawString('LAGK3U', $big, $green, $tx, $ty)
$g.DrawString('_OPTIMIZER', $big, $white, $tx + 222, $ty)
$g.DrawString('> Windows 10/11 optimizer for gamers', (New-Font 22), $green, $tx + 2, $ty + 86)

# real before/after numbers (from docs\shot-dashboard.png, RTX 3060 laptop)
$sy = 312
$stats = @(@('-94%', 'DPC time'), @('-97%', 'interrupt time'), @('-72%', 'idle CPU'))
$i = 0
foreach ($s in $stats) {
    $x = $tx + $i * 176
    $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(120, 0, 255, 70)), 1
    $g.DrawRectangle($pen, $x, $sy, 160, 96)
    $g.DrawString($s[0], (New-Font 40), $green, $x + 12, $sy + 10)
    $g.DrawString($s[1], (New-Font 16 $false), $grey, $x + 14, $sy + 64)
    $i++
}
$g.DrawString('measured before/after on a real laptop, Dashboard tab', (New-Font 14 $false), $dim, $tx + 2, $sy + 106)

$lines = @('[+] every tweak documented + undoable', '[+] EN / ΕΛ  ·  free  ·  open source  ·  MIT')
$ly = 470
foreach ($l in $lines) { $g.DrawString($l, (New-Font 19 $false), $white, $tx + 2, $ly); $ly += 32 }
$g.DrawString('github.com/lagk0u/lagk3u-optimizer', (New-Font 18), $green, $tx + 2, 556)

# app screenshot on the right, framed with a glow
$shot = [System.Drawing.Image]::FromFile((Join-Path $root 'docs\shot-dashboard.png'))
$sw = 620; $sh = [int]($shot.Height * $sw / $shot.Width); $sx = 630; $syy = [int](($H - $sh) / 2)
for ($k = 18; $k -ge 2; $k -= 2) {
    $gp = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb([int](4 + (18 - $k) * 1.4), 0, 255, 70)), $k
    $g.DrawRectangle($gp, $sx, $syy, $sw, $sh); $gp.Dispose()
}
$g.DrawImage($shot, $sx, $syy, $sw, $sh)
$g.DrawRectangle((New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(220, 0, 255, 70)), 2), $sx, $syy, $sw, $sh)
$shot.Dispose()

$bmp.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()
"saved $OutFile"
