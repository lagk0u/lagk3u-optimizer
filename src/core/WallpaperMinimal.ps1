# lagk3u optimizer - minimal "optimized by lagk3u" wallpapers (5 styles), drawn at the screen resolution.

function New-L3MinimalWallpaper {
    param([string]$OutFile, [ValidateRange(1, 5)][int]$Style = 1, [ValidateSet('green', 'red')][string]$Color = 'green',
          [int]$Width = 0, [int]$Height = 0)
    Add-Type -AssemblyName System.Drawing, System.Windows.Forms
    if (-not $Width) { $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds; $Width = $b.Width; $Height = $b.Height }
    $W = $Width; $H = $Height; $u = $H / 1080.0          # scale unit
    $acc = if ($Color -eq 'red') { [System.Drawing.Color]::FromArgb(255, 255, 45, 70) } else { [System.Drawing.Color]::FromArgb(255, 0, 255, 65) }
    $A = { param([int]$a) [System.Drawing.Color]::FromArgb($a, $acc.R, $acc.G, $acc.B) }
    $bmp = New-Object System.Drawing.Bitmap $W, $H
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
    $g.Clear([System.Drawing.Color]::FromArgb(255, 6, 6, 8))
    $sfC = New-Object System.Drawing.StringFormat; $sfC.Alignment = 'Center'; $sfC.LineAlignment = 'Center'
    $font = { param([float]$px, [string]$fam = 'Consolas', $st = [System.Drawing.FontStyle]::Regular) New-Object System.Drawing.Font($fam, [float]($px * $u), $st, [System.Drawing.GraphicsUnit]::Pixel) }
    $brush = { param($c) New-Object System.Drawing.SolidBrush $c }
    $white = [System.Drawing.Color]::FromArgb(235, 235, 240, 235)
    $soft = [System.Drawing.Color]::FromArgb(120, 200, 205, 200)

    switch ($Style) {
        1 {   # MONO: centred wordmark, one thin accent line
            $g.DrawString('LAGK3U', (& $font 88 'Consolas' ([System.Drawing.FontStyle]::Bold)), (& $brush $white), [float]($W / 2), [float]($H / 2 - 40 * $u), $sfC)
            $pen = New-Object System.Drawing.Pen ((& $A 255)), ([float](3 * $u))
            $g.DrawLine($pen, [float]($W / 2 - 60 * $u), [float]($H / 2 + 22 * $u), [float]($W / 2 + 60 * $u), [float]($H / 2 + 22 * $u))
            $g.DrawString('optimized by lagk3u', (& $font 22), (& $brush $soft), [float]($W / 2), [float]($H / 2 + 62 * $u), $sfC)
        }
        2 {   # GLOW: soft accent light from the bottom-left, text bottom-left
            $path = New-Object System.Drawing.Drawing2D.GraphicsPath
            $path.AddEllipse([float](-$W * 0.35), [float]($H * 0.35), [float]($W * 1.0), [float]($H * 1.3))
            $pg = New-Object System.Drawing.Drawing2D.PathGradientBrush $path
            $pg.CenterColor = (& $A 70); $pg.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 0, 0, 0))
            $g.FillPath($pg, $path)
            $g.DrawString('optimized', (& $font 64 'Segoe UI' ([System.Drawing.FontStyle]::Bold)), (& $brush $white), [float](90 * $u), [float]($H - 230 * $u))
            $g.DrawString('by lagk3u', (& $font 64 'Segoe UI' ([System.Drawing.FontStyle]::Regular)), (& $brush (& $A 255)), [float](90 * $u), [float]($H - 155 * $u))
        }
        3 {   # DOTS: faint dot grid, small badge in the centre
            $step = [int](36 * $u); $dot = [float](2.2 * $u)
            $db = & $brush ([System.Drawing.Color]::FromArgb(55, 255, 255, 255))
            for ($y = $step; $y -lt $H; $y += $step) { for ($x = $step; $x -lt $W; $x += $step) { $g.FillEllipse($db, [float]$x, [float]$y, $dot, $dot) } }
            $bw = 420 * $u; $bh = 92 * $u
            $rect = New-Object System.Drawing.RectangleF([float](($W - $bw) / 2), [float](($H - $bh) / 2), [float]$bw, [float]$bh)
            $g.FillRectangle((& $brush ([System.Drawing.Color]::FromArgb(255, 6, 6, 8))), $rect)
            $g.DrawRectangle((New-Object System.Drawing.Pen ((& $A 200)), ([float](2 * $u))), $rect.X, $rect.Y, $rect.Width, $rect.Height)
            $g.DrawString('OPTIMIZED BY LAGK3U', (& $font 30 'Consolas' ([System.Drawing.FontStyle]::Bold)), (& $brush (& $A 255)), [float]($W / 2), [float]($H / 2), $sfC)
        }
        4 {   # HORIZON: one glowing line across the screen, tiny text on it
            $y = [float]($H * 0.62)
            foreach ($w2 in 18, 10, 5) { $g.DrawLine((New-Object System.Drawing.Pen ((& $A 18)), ([float]($w2 * $u))), 0, $y, [float]$W, $y) }
            $lg = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Point(0, 0)), (New-Object System.Drawing.Point($W, 0)), (& $A 0), (& $A 0))
            $cb = New-Object System.Drawing.Drawing2D.ColorBlend(3); $cb.Colors = @((& $A 0), (& $A 255), (& $A 0)); $cb.Positions = @(0.0, 0.5, 1.0); $lg.InterpolationColors = $cb
            $g.FillRectangle($lg, 0, [float]($y - 1.2 * $u), [float]$W, [float](2.4 * $u))
            $g.DrawString('optimized by lagk3u', (& $font 26 'Segoe UI Light'), (& $brush $white), [float]($W / 2), [float]($y - 46 * $u), $sfC)
        }
        5 {   # TERMINAL: a single prompt line with a cursor
            $txt = '> optimized by lagk3u'
            $f5 = & $font 44
            $sz = $g.MeasureString($txt, $f5)
            $x = ($W - $sz.Width) / 2; $y = ($H - $sz.Height) / 2
            $g.DrawString('>', $f5, (& $brush (& $A 255)), [float]$x, [float]$y)
            $g.DrawString(' optimized by lagk3u', $f5, (& $brush $white), [float]($x + $g.MeasureString('>', $f5).Width * 0.62), [float]$y)
            $g.FillRectangle((& $brush (& $A 255)), [float]($x + $sz.Width + 4 * $u), [float]($y + $sz.Height * 0.18), [float](22 * $u), [float]($sz.Height * 0.66))
        }
    }
    # discreet credit, bottom right
    $cf = & $font 13
    $cr = 'built with Claude Code'
    $cs = $g.MeasureString($cr, $cf)
    $g.DrawString($cr, $cf, (& $brush ([System.Drawing.Color]::FromArgb(70, 200, 200, 200))), [float]($W - $cs.Width - 28 * $u), [float]($H - $cs.Height - 24 * $u))

    New-Item -ItemType Directory -Force -Path (Split-Path $OutFile) | Out-Null
    $bmp.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose()
    $OutFile
}


# The lagk3u wallpaper in the style + colour chosen in PRESETS (default: Terminal, green).
$script:L3WallStyles = [ordered]@{ terminal = 5; mono = 1; glow = 2; dots = 3; horizon = 4; matrix = 0 }
function New-L3BrandWallpaper {
    param([string]$OutFile)
    $style = [string](Get-L3Setting 'WallStyle' 'terminal')
    $color = [string](Get-L3Setting 'WallColor' 'green')
    if (-not $script:L3WallStyles.Contains($style)) { $style = 'terminal' }
    if ($style -eq 'matrix') { New-L3Wallpaper -OutFile $OutFile -Color $color }
    else { New-L3MinimalWallpaper -OutFile $OutFile -Style $script:L3WallStyles[$style] -Color $color }
}
