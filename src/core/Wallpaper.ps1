# lagk3u optimizer - "TWEAKED BY LAGK3U" matrix wallpaper, drawn at the screen's resolution

function New-L3Wallpaper {
    param([string]$OutFile, [int]$Width = 0, [int]$Height = 0, [ValidateSet('green', 'red')][string]$Color = 'green')
    Add-Type -AssemblyName System.Drawing, System.Windows.Forms
    if (-not $Width) {
        $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
        $Width = $b.Width; $Height = $b.Height
    }
    $W = $Width; $H = $Height
    $bmp = New-Object System.Drawing.Bitmap $W, $H
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
    $g.Clear([System.Drawing.Color]::Black)
    $rnd = New-Object System.Random
    $green = { param($a, $r = 0, $gg = 255, $bb = 65) [System.Drawing.Color]::FromArgb([int]$a, $r, $gg, $bb) }

    # --- matrix rain (Greek letters + digits)
    $glyphs = @(); foreach ($c in 0x0391..0x03A9) { if ($c -ne 0x03A2) { $glyphs += [char]$c } }
    foreach ($c in 0x03B1..0x03C9) { $glyphs += [char]$c }; $glyphs += '0123456789'.ToCharArray()
    $fs = [math]::Max(12, [int]($H / 54))
    $font = New-Object System.Drawing.Font('Consolas', $fs, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    for ($x = 0; $x -lt $W; $x += [int]($fs * 0.95)) {
        $streams = $rnd.Next(1, 3)
        for ($s = 0; $s -lt $streams; $s++) {
            $headRow = $rnd.Next(0, [int]($H / $fs) + 10)
            $len = $rnd.Next(6, 30)
            for ($i = 0; $i -lt $len; $i++) {
                $row = $headRow - $i
                if ($row -lt 0) { break }
                $a = [int](150 * (1 - $i / $len)) + 10
                $col = if ($i -eq 0) { & $green 230 200 255 210 } else { & $green $a }
                $br = New-Object System.Drawing.SolidBrush $col
                $g.DrawString([string]$glyphs[$rnd.Next($glyphs.Count)], $font, $br, $x, $row * $fs)
                $br.Dispose()
            }
        }
    }

    # --- darken the centre so the text reads well
    $cx = $W / 2; $cy = $H * 0.47
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddEllipse([float]($cx - $W * 0.45), [float]($cy - $H * 0.42), [float]($W * 0.9), [float]($H * 0.84))
    $pgb = New-Object System.Drawing.Drawing2D.PathGradientBrush $path
    $pgb.CenterColor = [System.Drawing.Color]::FromArgb(235, 0, 0, 0)
    $pgb.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 0, 0, 0))
    $g.FillPath($pgb, $path)
    $g.FillPath($pgb, $path)

    # --- green starburst behind the title (Claude-style mark, as credits)
    $R = $H * 0.30
    for ($k = 0; $k -lt 12; $k++) {
        $ang = $k * [math]::PI / 6 + 0.13
        $len = if ($k % 2) { $R * 0.78 } else { $R }
        $pen = New-Object System.Drawing.Pen ((& $green 58)), ([float]($H * 0.045))
        $pen.StartCap = 'Round'; $pen.EndCap = 'Round'
        $g.DrawLine($pen, [float]($cx + [math]::Cos($ang) * $R * 0.12), [float]($cy + [math]::Sin($ang) * $R * 0.12),
                          [float]($cx + [math]::Cos($ang) * $len), [float]($cy + [math]::Sin($ang) * $len))
        $pen.Dispose()
    }

    # --- title with glow
    $fam = New-Object System.Drawing.FontFamily('Consolas')
    $sf = New-Object System.Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
    $drawGlow = {
        param([string]$text, [float]$size, [float]$y, $fill, [bool]$bold)
        $st = if ($bold) { [int][System.Drawing.FontStyle]::Bold } else { [int][System.Drawing.FontStyle]::Regular }
        $p = New-Object System.Drawing.Drawing2D.GraphicsPath
        $p.AddString($text, $fam, $st, $size, (New-Object System.Drawing.PointF([float]$cx, $y)), $sf)
        foreach ($w in 26, 18, 12, 7, 4) {
            $pen = New-Object System.Drawing.Pen ((& $green 22)), ([float]($w * $size / 120))
            $pen.LineJoin = 'Round'; $g.DrawPath($pen, $p); $pen.Dispose()
        }
        $g.FillPath($fill, $p); $p.Dispose()
    }
    & $drawGlow 'TWEAKED BY' ([float]($H * 0.045)) ([float]($cy - $H * 0.085)) (New-Object System.Drawing.SolidBrush (& $green 255 120 255 150)) $false
    foreach ($sh in @(@(-1, 255, 40, 80), @(1, 0, 230, 255))) {
        $gp = New-Object System.Drawing.Drawing2D.GraphicsPath
        $gp.AddString('LAGK3U', $fam, [int][System.Drawing.FontStyle]::Bold, [float]($H * 0.15), (New-Object System.Drawing.PointF([float]($cx + $sh[0] * $H * 0.006), [float]$cy)), $sf)
        $g.FillPath((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(150, $sh[1], $sh[2], $sh[3]))), $gp); $gp.Dispose()
    }
    & $drawGlow 'LAGK3U' ([float]($H * 0.15)) ([float]$cy) (New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 235, 255, 235))) $true
    $lineY = [float]($cy + $H * 0.085)
    $lp = New-Object System.Drawing.Pen ((& $green 170)), ([float][math]::Max(2, $H / 540))
    $g.DrawLine($lp, [float]($cx - $W * 0.16), $lineY, [float]($cx + $W * 0.16), $lineY)
    & $drawGlow 'POWERED BY CLAUDE' ([float]($H * 0.03)) ([float]($lineY + $H * 0.034)) (New-Object System.Drawing.SolidBrush (& $green 235)) $true

    # --- HUD brackets around the title
    $hp = New-Object System.Drawing.Pen ((& $green 200)), ([float][math]::Max(2, $H / 400))
    $bx = $W * 0.27; $by = $H * 0.25; $bw = $W * 0.46; $bh = $H * 0.42; $bl = $H * 0.05
    foreach ($c in @(@($bx, $by, 1, 1), @(($bx + $bw), $by, -1, 1), @($bx, ($by + $bh), 1, -1), @(($bx + $bw), ($by + $bh), -1, -1))) {
        $g.DrawLine($hp, [float]$c[0], [float]$c[1], [float]($c[0] + $c[2] * $bl), [float]$c[1])
        $g.DrawLine($hp, [float]$c[0], [float]$c[1], [float]$c[0], [float]($c[1] + $c[3] * $bl))
    }

    # --- terminal block (top left)
    $term = @(
        'root@lagk3u:~# ./inject --target=windows --level=max',
        '[ OK ] latency stack ........ patched',
        '[ OK ] network pipeline ..... patched',
        '[ OK ] scheduler ............ patched',
        '[ OK ] telemetry ............ silenced',
        '[ ** ] AI core: CLAUDE ...... online',
        'root@lagk3u:~# _'
    )
    $tf = New-Object System.Drawing.Font('Consolas', [float]($H / 62), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $tx = $H * 0.03; $ty = $H * 0.03; $tl = $H / 62 * 1.35
    $tw = ($term | ForEach-Object { $g.MeasureString($_, $tf).Width } | Measure-Object -Maximum).Maximum
    $g.FillRectangle((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(225, 0, 8, 2))), [float]($tx - $H * 0.012), [float]($ty - $H * 0.012), [float]($tw + $H * 0.024), [float]($term.Count * $tl + $H * 0.02))
    $g.DrawRectangle((New-Object System.Drawing.Pen ((& $green 90)), 1), [float]($tx - $H * 0.012), [float]($ty - $H * 0.012), [float]($tw + $H * 0.024), [float]($term.Count * $tl + $H * 0.02))
    for ($i = 0; $i -lt $term.Count; $i++) {
        $col = if ($term[$i] -match 'CLAUDE') { & $green 255 120 255 160 } else { & $green 190 }
        $g.DrawString($term[$i], $tf, (New-Object System.Drawing.SolidBrush $col), [float]$tx, [float]($ty + $i * $tl))
    }

    # --- credits + stamp
    $small = New-Object System.Drawing.Font('Consolas', [float]($H / 75), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $cr = 'built with CLAUDE CODE'
    $sz = $g.MeasureString($cr, $small)
    $sx = $W - $sz.Width - $H * 0.03; $sy = $H - $sz.Height - $H * 0.06
    $pad = $H * 0.012
    $g.FillRectangle((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(230, 0, 0, 0))), [float]($sx - $sz.Height * 2.2), [float]($sy - $pad), [float]($sz.Width + $sz.Height * 2.2 + $pad), [float]($sz.Height + 2 * $pad))
    $g.DrawString($cr, $small, (New-Object System.Drawing.SolidBrush (& $green 200)), [float]$sx, [float]$sy)
    $ic = $sz.Height * 0.55; $icx = $sx - $ic * 1.4; $icy = $sy + $sz.Height / 2
    for ($k = 0; $k -lt 12; $k++) {
        $ang = $k * [math]::PI / 6
        $l = if ($k % 2) { $ic * 0.75 } else { $ic }
        $pen = New-Object System.Drawing.Pen ((& $green 200)), ([float]($ic * 0.22))
        $pen.StartCap = 'Round'; $pen.EndCap = 'Round'
        $g.DrawLine($pen, [float]$icx, [float]$icy, [float]($icx + [math]::Cos($ang) * $l), [float]($icy + [math]::Sin($ang) * $l))
        $pen.Dispose()
    }
    $stamp = "LAGK3U  //  system tweaked $(Get-Date -Format 'yyyy-MM-dd')"
    $ssz = $g.MeasureString($stamp, $small)
    $g.FillRectangle((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(230, 0, 0, 0))), [float]($H * 0.03 - $pad), [float]($sy - $pad), [float]($ssz.Width + 2 * $pad), [float]($ssz.Height + 2 * $pad))
    $g.DrawString($stamp, $small, (New-Object System.Drawing.SolidBrush (& $green 160)), [float]($H * 0.03), [float]$sy)

    # --- glitch slices: a few thin bands shifted sideways
    for ($k = 0; $k -lt 5; $k++) {
        $sy0 = if ($k % 2) { $rnd.Next([int]($H * 0.70), [int]($H * 0.92)) } else { $rnd.Next([int]($H * 0.22), [int]($H * 0.34)) }; $sh0 = $rnd.Next(3, [int]($H / 90) + 4); $dx = $rnd.Next(-[int]($W / 60), [int]($W / 60))
        $band = $bmp.Clone((New-Object System.Drawing.Rectangle(0, $sy0, $W, $sh0)), $bmp.PixelFormat)
        $g.DrawImage($band, [int]$dx, [int]$sy0); $band.Dispose()
    }
    # --- CRT scanlines
    $scan = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(55, 0, 0, 0)), 1
    for ($y = 0; $y -lt $H; $y += 3) { $g.DrawLine($scan, 0, $y, $W, $y) }

    # red theme (e.g. for red-keyboard laptops): swap the red and green channels -> matrix green becomes crimson
    if ($Color -eq 'red') {
        $cm = New-Object System.Drawing.Imaging.ColorMatrix
        $cm.Matrix00 = 0; $cm.Matrix01 = 1; $cm.Matrix10 = 1; $cm.Matrix11 = 0
        $ia = New-Object System.Drawing.Imaging.ImageAttributes; $ia.SetColorMatrix($cm)
        $red = New-Object System.Drawing.Bitmap $W, $H
        $gr = [System.Drawing.Graphics]::FromImage($red)
        $gr.DrawImage($bmp, (New-Object System.Drawing.Rectangle(0, 0, $W, $H)), 0, 0, $W, $H, [System.Drawing.GraphicsUnit]::Pixel, $ia)
        $gr.Dispose(); $g.Dispose(); $bmp.Dispose()
        $bmp = $red; $g = [System.Drawing.Graphics]::FromImage($bmp)
    }
    New-Item -ItemType Directory -Force -Path (Split-Path $OutFile) | Out-Null
    $bmp.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose()
    $OutFile
}
