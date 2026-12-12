# Builds 3 GitHub profile pictures (500x500, safe for the round crop) + a preview sheet.
param([string]$OutDir = (Join-Path $env:USERPROFILE 'Pictures\lagk3u-avatar'))
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$S = 500
$chars = '01アイウエオカキクケコサシスセソタチツテトナニヌネノΑΒΓΔΕΖΗΘΛΞΠΣΦΨΩ'.ToCharArray()
function New-Brush($a, $r, $gg, $b) { New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb($a, $r, $gg, $b)) }
function New-Font($size, $bold = $true) { New-Object System.Drawing.Font 'Consolas', $size, $(if ($bold) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }), ([System.Drawing.GraphicsUnit]::Pixel) }
function New-Canvas { $b = New-Object System.Drawing.Bitmap $S, $S; $g = [System.Drawing.Graphics]::FromImage($b); $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'; $g.Clear([System.Drawing.Color]::FromArgb(5, 8, 6)); , @($b, $g) }
function Add-Rain($g, $seed, $max = 120) {
    $rnd = New-Object System.Random $seed; $f = New-Font 13
    for ($x = 0; $x -lt $S; $x += 16) {
        $head = $rnd.Next(-5, 40); $len = $rnd.Next(6, 22)
        for ($r = 0; $r -lt 32; $r++) {
            $d = $head - $r; $a = if ($d -ge 0 -and $d -lt $len) { [int]($max * (1 - $d / $len)) + 15 } else { 12 }
            $br = New-Brush $a 0 255 70; $g.DrawString([string]$chars[$rnd.Next($chars.Length)], $f, $br, $x, $r * 16); $br.Dispose()
        }
    }
}
function Draw-Glow($g, $text, $font, $x, $y, $brush) {
    foreach ($o in 8, 5, 3) { $gb = New-Brush 30 0 255 70; foreach ($p in @(@(-$o,0),@($o,0),@(0,-$o),@(0,$o))) { $g.DrawString($text, $font, $gb, $x + $p[0], $y + $p[1]) }; $gb.Dispose() }
    $g.DrawString($text, $font, $brush, $x, $y)
}
function Center($g, $text, $font) { $sz = $g.MeasureString($text, $font); , @((($S - $sz.Width) / 2), $sz.Height) }
$green = New-Brush 255 0 255 70; $white = New-Brush 255 225 240 235

# 1: L3 badge (like the app icon) over matrix rain
$c = New-Canvas; $b = $c[0]; $g = $c[1]; Add-Rain $g 1821
$path = New-Object System.Drawing.Drawing2D.GraphicsPath; $r = 46; $x0 = 110; $w = 280
$path.AddArc($x0, $x0, $r, $r, 180, 90); $path.AddArc($x0 + $w - $r, $x0, $r, $r, 270, 90); $path.AddArc($x0 + $w - $r, $x0 + $w - $r, $r, $r, 0, 90); $path.AddArc($x0, $x0 + $w - $r, $r, $r, 90, 90); $path.CloseFigure()
for ($k = 30; $k -ge 4; $k -= 4) { $p = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(14, 0, 255, 70)), $k; $g.DrawPath($p, $path); $p.Dispose() }
$g.FillPath((New-Brush 255 0 230 70), $path)
$fL = New-Font 150; $m = Center $g 'L3' $fL
$g.DrawString('L3', $fL, (New-Brush 255 5 30 12), $m[0], ($S - $m[1]) / 2)
$b.Save((Join-Path $OutDir '1-badge.png')); $g.Dispose(); $b.Dispose()

# 2: Greek flag made of code + glowing L3
$c = New-Canvas; $b = $c[0]; $g = $c[1]
$rnd = New-Object System.Random 25; $st = $S / 9; $fc = New-Font 14
$blue = [System.Drawing.Color]::FromArgb(13, 94, 175)
for ($py = 0; $py -lt $S; $py += 16) { for ($px = 0; $px -lt $S; $px += 12) {
    $cx = $px + 6; $cy = $py + 8; $isBlue = ([int][math]::Floor($cy / $st) % 2) -eq 0
    if ($cx -lt 5 * $st -and $cy -lt 5 * $st) { $isBlue = -not (($cx -ge 2 * $st -and $cx -lt 3 * $st) -or ($cy -ge 2 * $st -and $cy -lt 3 * $st)) }
    $bg = if ($isBlue) { [System.Drawing.Color]::FromArgb(255, $blue) } else { [System.Drawing.Color]::FromArgb(255, 232, 240, 250) }
    $bb = New-Object System.Drawing.SolidBrush $bg; $g.FillRectangle($bb, $px, $py, 12, 16); $bb.Dispose()
    $col = if ($isBlue) { [System.Drawing.Color]::FromArgb(70 + $rnd.Next(110), 170, 215, 255) } else { [System.Drawing.Color]::FromArgb(40 + $rnd.Next(90), 13, 94, 175) }
    $br = New-Object System.Drawing.SolidBrush $col; $g.DrawString([string]$chars[$rnd.Next($chars.Length)], $fc, $br, $px - 1, $py - 1); $br.Dispose()
} }
$g.FillEllipse((New-Brush 235 5 8 6), 115, 115, 270, 270)
$g.DrawEllipse((New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(230, 0, 255, 70)), 4), 115, 115, 270, 270)
$fL = New-Font 140; $m = Center $g 'L3' $fL
Draw-Glow $g 'L3' $fL $m[0] (($S - $m[1]) / 2) $green
$b.Save((Join-Path $OutDir '2-flag.png')); $g.Dispose(); $b.Dispose()

# 3: terminal prompt "> lagk3u_" over rain
$c = New-Canvas; $b = $c[0]; $g = $c[1]; Add-Rain $g 7 70
$g.FillEllipse((New-Brush 225 5 8 6), 40, 40, 420, 420)
$f1 = New-Font 72; $m = Center $g '>lagk3u_' $f1
Draw-Glow $g '>lagk3u' $f1 $m[0] 190 $green
$w1 = $g.MeasureString('>lagk3u', $f1).Width
$g.FillRectangle($white, $m[0] + $w1 - 14, 262, 36, 8)
$f2 = New-Font 20 $false; $m2 = Center $g 'optimizer' $f2
$g.DrawString('optimizer', $f2, (New-Brush 170 0 255 70), $m2[0], 290)
$b.Save((Join-Path $OutDir '3-terminal.png')); $g.Dispose(); $b.Dispose()

# preview sheet: each shown in the round crop GitHub uses
$sheet = New-Object System.Drawing.Bitmap 1620, 600; $g = [System.Drawing.Graphics]::FromImage($sheet)
$g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'; $g.Clear([System.Drawing.Color]::FromArgb(13, 17, 23))
$i = 0
foreach ($n in '1-badge', '2-flag', '3-terminal') {
    $img = [System.Drawing.Image]::FromFile((Join-Path $OutDir "$n.png"))
    $x = 30 + $i * 530; $clip = New-Object System.Drawing.Drawing2D.GraphicsPath; $clip.AddEllipse($x, 20, 500, 500)
    $g.SetClip($clip); $g.DrawImage($img, $x, 20, 500, 500); $g.ResetClip(); $img.Dispose()
    $g.DrawString("$($i + 1)", (New-Font 40), $white, $x + 235, 535); $i++
}
$sheet.Save((Join-Path $OutDir 'choices.png')); $g.Dispose(); $sheet.Dispose()
"saved to $OutDir"
