# Builds docs\banner.png in the app's minimal style: black, white, coral + the app icon.
# A small Greek flag says where it is made.
param([string]$OutFile = (Join-Path (Split-Path $PSScriptRoot) 'docs\banner.png'), [int]$W = 1280, [int]$H = 420)
Add-Type -AssemblyName System.Drawing, PresentationCore, WindowsBase
$root = Split-Path $PSScriptRoot
New-Item -ItemType Directory -Force -Path (Split-Path $OutFile) | Out-Null
function Col([string]$h) { [System.Drawing.ColorTranslator]::FromHtml($h) }
function RR([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $p.AddArc($x, $y, 2 * $r, 2 * $r, 180, 90); $p.AddArc($x + $w - 2 * $r, $y, 2 * $r, 2 * $r, 270, 90)
    $p.AddArc($x + $w - 2 * $r, $y + $h - 2 * $r, 2 * $r, 2 * $r, 0, 90); $p.AddArc($x, $y + $h - 2 * $r, 2 * $r, 2 * $r, 90, 90)
    $p.CloseFigure(); $p
}
$bmp = New-Object System.Drawing.Bitmap $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'; $g.InterpolationMode = 'HighQualityBicubic'
$bg = New-Object System.Drawing.Drawing2D.LinearGradientBrush ([System.Drawing.Point]::new(0, 0)), ([System.Drawing.Point]::new($W, $H)), (Col '#161618'), (Col '#09090A')
$g.FillRectangle($bg, 0, 0, $W, $H)

# soft coral glow behind the icon
$gp = New-Object System.Drawing.Drawing2D.GraphicsPath; $gp.AddEllipse(40, -20, 460, 460)
$pg = New-Object System.Drawing.Drawing2D.PathGradientBrush $gp
$pg.CenterColor = [System.Drawing.Color]::FromArgb(70, 255, 94, 126); $pg.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 255, 94, 126))
$g.FillPath($pg, $gp)

# the app icon (largest frame of src\assets\lagk3u.ico)
$dec = New-Object System.Windows.Media.Imaging.IconBitmapDecoder ([Uri](Join-Path $root 'src\assets\lagk3u.ico')), 'None', 'OnLoad'
$fr = $dec.Frames | Sort-Object { $_.PixelWidth } -Descending | Select-Object -First 1
$enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder; $enc.Frames.Add($fr)
$ms = New-Object IO.MemoryStream; $enc.Save($ms); $ms.Position = 0
$icon = [System.Drawing.Image]::FromStream($ms)
$g.DrawImage($icon, 150, 90, 240, 240)

# wordmark + tagline
$fBold = New-Object System.Drawing.Font('Segoe UI Semibold', 78, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$fLight = New-Object System.Drawing.Font('Segoe UI Light', 78, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$fTag = New-Object System.Drawing.Font('Segoe UI', 22, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$fSmall = New-Object System.Drawing.Font('Segoe UI Semibold', 15, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$x = 450
$g.DrawString('lagk3u', $fBold, (New-Object System.Drawing.SolidBrush (Col '#F5F5F7')), $x, 112)
$wBold = $g.MeasureString('lagk3u', $fBold).Width - 18
$g.DrawString('optimizer', $fLight, (New-Object System.Drawing.SolidBrush (Col '#FF5E7E')), $x + $wBold, 112)
$g.FillPath((New-Object System.Drawing.SolidBrush (Col '#FF5E7E')), (RR ($x + 8) 238 90 5 2.5))
$g.DrawString(('Windows 10 / 11 optimizer  ' + [char]0x00B7 + '  every tweak backed up and undoable'), $fTag, (New-Object System.Drawing.SolidBrush (Col '#8A8A93')), ($x + 4), 258)

# "made in Greece" chip with a small flag (27:18, 9 stripes, cross in the canton)
$cx = $x + 6; $cy = 312
$g.FillPath((New-Object System.Drawing.SolidBrush (Col '#1F1F23')), (RR $cx $cy 206 36 18))
$fx = $cx + 14; $fy = $cy + 9; $fw = 27; $fh = 18; $st = $fh / 9
$blue = New-Object System.Drawing.SolidBrush (Col '#0D5EAF'); $white = [System.Drawing.Brushes]::White
for ($i = 0; $i -lt 9; $i++) { $g.FillRectangle($(if ($i % 2) { $white } else { $blue }), $fx, $fy + $i * $st, $fw, $st) }
$g.FillRectangle($blue, $fx, $fy, 5 * $st, 5 * $st)
$g.FillRectangle($white, $fx + 2 * $st, $fy, $st, 5 * $st); $g.FillRectangle($white, $fx, $fy + 2 * $st, 5 * $st, $st)
$g.DrawString('made in Greece', $fSmall, (New-Object System.Drawing.SolidBrush (Col '#C9C9D1')), ($fx + $fw + 10), ($cy + 8))

$bmp.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
"banner -> $OutFile"
