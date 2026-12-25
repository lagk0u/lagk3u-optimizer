# lagk3u optimizer - main window
# Run through "lagk3u optimizer.cmd" (asks for administrator rights).
param(
    [string]$SelfTest,          # dev: save a PNG of the window to this path and exit
    [string]$StartPage = 'home',
    [switch]$NoIntro,
    [double]$SelfTestAt = 0,    # dev: seconds into the intro to capture (0 = skip intro)
    [switch]$Guard              # run headless: re-apply tweaks Windows/apps undid, then exit (scheduled task)
)

$script:Version = '1.2.7'

$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $Root 'core\Engine.ps1')          # also loads the cached native helpers
if ($Guard) {
    . (Join-Path $Root 'core\Health.ps1'); . Import-L3AllTweaks $Root
    [void](Invoke-L3Guard)
    exit 0
}
[void][L3.Native]::SetProcessDPIAware()

# ---- language: English built in, Greek from src\lang\el.json (exact strings + a few patterns)
$script:Lang = if ($SelfTest -and $env:L3_DEV_LANG) { $env:L3_DEV_LANG } else { [string](Get-L3Setting 'Lang' 'en') }   # dev: screenshots in a language
$script:L3Dict = New-Object 'System.Collections.Generic.Dictionary[string,string]'   # case-sensitive
$script:L3Pat = @(); $script:L3LangLabel = 'GREEK'
$script:L3Accent = New-Object 'System.Collections.Generic.Dictionary[string,string]'
try {
    # JavaScriptSerializer keeps keys that differ only in case (ConvertFrom-Json in PS 5.1 refuses them)
    Add-Type -AssemblyName System.Web.Extensions
    $js = New-Object System.Web.Script.Serialization.JavaScriptSerializer; $js.MaxJsonLength = 10MB
    $lj = $js.DeserializeObject((Get-Content (Join-Path $Root 'lang\el.json') -Raw -Encoding UTF8))
    foreach ($k in $lj['strings'].Keys) { $script:L3Dict[$k] = [string]$lj['strings'][$k] }
    $script:L3Pat = @($lj['patterns'] | ForEach-Object { , @([string]$_[0], [string]$_[1]) })
    $script:L3LangLabel = $script:L3Dict['__switch_to_el']
    # accent map: every Greek word written in normal case anywhere in the translations,
    # keyed by its capital form without accents - so CAPITAL labels can be shown in normal case WITH accents
    # words that only appear in capitals in the translations
    $extra = 'αναίρεση αναφοράς αρχική αφαιρέθηκαν βρες βροχή διακόπτες δικές διόρθωση εγκατάσταση εκτέλεση έλεγχοι ελληνικά εξαγωγή επαναφοράς επιλεγμένων επισκευή επίτηδες ιδιωτικότητα καμπύλες κοινοποίηση κόκκινο μετρήσεις μέτρηση μου ξανά όλων παλιότερα προβλημάτων προεπισκόπηση σημείο σκορ συνδέσεις σύστημα υγείας φάκελος χαλάει'
    foreach ($v in @($script:L3Dict.Values) + $extra) {
        foreach ($m in [regex]::Matches($v, '[Ͱ-Ͽἀ-῿]+')) {
            $w = $m.Value; if ($w -cnotmatch '[ά-ώ]') { continue }
            $key = (-join ($w.Normalize([Text.NormalizationForm]::FormD).ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark' })).ToUpper()
            $low = $w.ToLower(); if (-not $script:L3Accent.ContainsKey($key) -or $low -cmatch '[Ά-Ώά-ίό-ώ]') { $script:L3Accent[$key] = $low }
        }
    }
} catch {}
function T([string]$s) {
    if ($script:Lang -ne 'el' -or [string]::IsNullOrEmpty($s)) { return $s }
    if ($script:L3Dict.ContainsKey($s)) { return $script:L3Dict[$s] }
    foreach ($p in $script:L3Pat) { if ($s -match $p[0]) { return ($s -replace $p[0], $p[1]) } }
    $s
}
# Minimal look: labels written in CAPITALS are shown in normal case (with Greek accents).
# Acronyms and the preset names stay in capitals.
$script:L3Acr = @('CPU','GPU','RAM','USB','DNS','NVIDIA','AMD','INTEL','PC','OS','SSD','HDD','TCP','IP','MSI','HAGS','VBS','DPC','NTFS','UAC','SAFE','GAMING','EXTREME',
                  'FPS','HDR','XBOX','ID','QOS','LAN','CMD','ZIP','HPET','MMCSS','NIC','RSS','SMB','MTU','BIOS','IRQ','RGB','ME','UI','API','URL','GR','EN','OK','DPI','PS','VRAM','UWP','TPM','SATA','NVME','LTE','AI','MB','GB','KB','TB','HZ')
function Format-L3Caps([string]$s) {
    if ([string]::IsNullOrEmpty($s)) { return $s }
    $s = $s -replace '^\s*##\s*', '' -replace '^\[\s*', '' -replace '\s*\]$', '' -replace '^>>\s*|\s*<<$', '' -replace '^<\s+|\s+>$', ''
    $script:first = $true
    $out = [regex]::Replace($s, '[\p{L}\p{Nd}]+', {
        param($m)
        $w = $m.Value
        if ($w -cmatch '\p{Ll}' -or $w -match '\d' -or $script:L3Acr -contains $w.ToUpper()) { $r = $w }
        elseif ($w.Length -lt 2) { $r = $w.ToLower() }
        elseif ($w -match '[Ͱ-Ͽ]') { $r = if ($script:L3Accent.ContainsKey($w)) { $script:L3Accent[$w] } else { ($w.ToLower() -replace 'σ$', ([string][char]0x03C2)) } }
        else { $r = $w.ToLower() }
        if ($script:first -and $r.Length) { $r = $r.Substring(0, 1).ToUpper() + $r.Substring(1) }
        $script:first = $false
        $r
    })
    $out
}
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Drawing

$IsAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $IsAdmin -and -not $SelfTest) {
    [System.Windows.MessageBox]::Show('Open "lagk3u optimizer.cmd" - it needs administrator rights.', 'lagk3u optimizer') | Out-Null
    exit 1
}

. (Join-Path $Root 'tweaks\Toggles.ps1')
. (Join-Path $Root 'tweaks\Network.ps1')
. (Join-Path $Root 'tweaks\Gaming.ps1')
. (Join-Path $Root 'tweaks\Latency.ps1')
. (Join-Path $Root 'tweaks\Laptop.ps1')
. (Join-Path $Root 'tweaks\Mouse.ps1')
. (Join-Path $Root 'tweaks\Taskbar.ps1')
. (Join-Path $Root 'core\NvApi.ps1')
. (Join-Path $Root 'tweaks\Nvidia.ps1')
. (Join-Path $Root 'tweaks\Privacy.ps1')
. (Join-Path $Root 'tweaks\Services.ps1')
. (Join-Path $Root 'tweaks\Debloat.ps1')
. (Join-Path $Root 'tweaks\Repair.ps1')
. (Join-Path $Root 'tweaks\Updates.ps1')
. (Join-Path $Root 'core\Monitor.ps1')
. (Join-Path $Root 'core\Startup.ps1')
. (Join-Path $Root 'core\Report.ps1')
. (Join-Path $Root 'core\Drivers.ps1')
. (Join-Path $Root 'core\Shortcuts.ps1')
. (Join-Path $Root 'core\Guard.ps1')
. (Join-Path $Root 'core\Update.ps1')
. (Join-Path $Root 'core\Wallpaper.ps1')
. (Join-Path $Root 'core\WallpaperMinimal.ps1')
. (Join-Path $Root 'core\SystemInfo.ps1')
$BenchDir = Join-Path $script:L3Data 'bench'

# ------------------------------------------------------------------ window
$win = [Windows.Markup.XamlReader]::Parse((Get-Content (Join-Path $Root 'ui\Main.xaml') -Raw -Encoding UTF8))
foreach ($n in 'RootGrid', 'Rain', 'MainUI', 'MainScale', 'Header', 'Nav', 'PageTitle', 'PageSub', 'PageScroll', 'Page',
               'LogBox', 'BtnRain', 'BtnMin', 'BtnClose', 'BtnShare', 'BtnMode', 'BtnLang', 'SideCol', 'LogRow', 'VersionText', 'AdminBadge',
               'SearchBox', 'SearchHint', 'BtnSearchClear', 'Intro', 'IntroGlow', 'GlowScale', 'IntroIcon', 'IntroIconMove', 'IconScale', 'IconMove', 'IntroWord', 'WordScale',
               'IntroText', 'IntroFlash') {
    Set-Variable -Name $n -Value $win.FindName($n) -Scope Script
}

function New-L3Brush([string]$hex) {
    $b = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.ColorConverter]::ConvertFromString($hex))
    $b.Freeze(); $b
}
$C = @{
    # minimal palette = the app icon: black + white + coral. 'Green' is the positive/main colour (white)
    Green = New-L3Brush '#F5F5F7'; Dim = New-L3Brush '#8A8A93'; Text = New-L3Brush '#C9C9D1'
    Gray  = New-L3Brush '#8A8A93'; Red = New-L3Brush '#FF5E7E'; Amber = New-L3Brush '#FFB86B'
    Card  = New-L3Brush '#18181B'; Line = New-L3Brush '#26262B'; Clear = [System.Windows.Media.Brushes]::Transparent
    Accent = New-L3Brush '#FF5E7E'; White = New-L3Brush '#F5F5F7'; Sky = New-L3Brush '#8FD3FF'
}

try {
    $ico = New-Object System.Windows.Media.Imaging.IconBitmapDecoder ([Uri](Join-Path $Root 'assets\lagk3u.ico')), 'None', 'OnLoad'
    $big = $ico.Frames | Sort-Object { $_.PixelWidth } -Descending | Select-Object -First 1
    $win.Icon = $big; $win.FindName('Logo').Source = $big; $win.FindName('IntroLogo').Source = $big
} catch {}
$win.FindName('IntroTag').Text = (T ('windows optimizer  ' + [char]0x00B7 + '  everything can be undone'))
$VersionText.Text = "v$script:Version"
if ($IsAdmin) { $AdminBadge.Text = ([char]0x25CF) + '  ' + (T 'Administrator'); $AdminBadge.Foreground = $C.Accent }
else          { $AdminBadge.Text = ([char]0x25CB) + '  ' + (T 'No admin - read only'); $AdminBadge.Foreground = $C.Dim }

$script:L3OnLog = {
    param($line)
    $LogBox.AppendText($line + "`r`n")
    $LogBox.ScrollToEnd()
    # let the window repaint while long work runs
    $win.Dispatcher.Invoke([Action] {}, [System.Windows.Threading.DispatcherPriority]::Background)
}

$Header.Add_MouseLeftButtonDown({ $win.DragMove() })
$BtnClose.Add_Click({ $win.Close() })
$BtnMin.Add_Click({ $win.WindowState = 'Minimized' })
$BtnShare.Add_Click({
    Write-L3Log '> building a zip to share...'
    try {
        $z = New-L3SharePackage (Split-Path $Root)
        Write-L3Log "  saved on the Desktop: $(Split-Path $z -Leaf). Send it to a friend: extract, double-click 'lagk3u optimizer.cmd'."
        Start-Process explorer.exe "/select,`"$z`""
    } catch { Write-L3Log "  share ERROR: $($_.Exception.Message)" }
})

# ------------------------------------------------------------------ matrix rain
$rnd = New-Object System.Random
$glyphs = New-Object System.Collections.Generic.List[char]
foreach ($code in 0x0391..0x03A9) { if ($code -ne 0x03A2) { $glyphs.Add([char]$code) } }   # Greek capitals
foreach ($code in 0x03B1..0x03C9) { $glyphs.Add([char]$code) }                            # Greek small
foreach ($ch in '0123456789#$%&*+=<>/\|:'.ToCharArray()) { $glyphs.Add($ch) }
$LH = 18
function New-RainText([int]$len) {
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $len; $i++) {
        [void]$sb.Append($glyphs[$rnd.Next($glyphs.Count)])
        if ($i -lt $len - 1) { [void]$sb.Append("`n") }
    }
    $sb.ToString()
}
$rainBrush = New-Object System.Windows.Media.LinearGradientBrush
$rainBrush.StartPoint = '0,0'; $rainBrush.EndPoint = '0,1'
foreach ($gs in @(@('#0000FF41', 0), @('#5500FF41', 0.55), @('#DD00FF41', 0.93), @('#FFE8FFE8', 1))) {
    $rainBrush.GradientStops.Add((New-Object System.Windows.Media.GradientStop ([System.Windows.Media.ColorConverter]::ConvertFromString($gs[0])), $gs[1]))
}
$rainBrush.Freeze()
$script:RainCols = New-Object System.Collections.ArrayList

function Initialize-Rain {
    $Rain.Children.Clear(); $script:RainCols.Clear()
    $h = $win.ActualHeight
    for ($x = 0; $x -lt $win.ActualWidth; $x += 20) {
        $len = $rnd.Next(8, 28)
        $tb = New-Object System.Windows.Controls.TextBlock
        $tb.FontFamily = 'Consolas'; $tb.FontSize = 15
        $tb.LineHeight = $LH; $tb.LineStackingStrategy = 'BlockLineHeight'
        $tb.Foreground = $rainBrush
        $tb.Text = New-RainText $len
        $tt = New-Object System.Windows.Media.TranslateTransform
        $tt.Y = - $rnd.Next(0, [int]$h + 400)
        $tb.RenderTransform = $tt
        [System.Windows.Controls.Canvas]::SetLeft($tb, $x)
        [void]$Rain.Children.Add($tb)
        [void]$script:RainCols.Add(@{ TB = $tb; T = $tt; Len = $len; Speed = 2 + $rnd.NextDouble() * 5 })
    }
}

$rainTimer = New-Object System.Windows.Threading.DispatcherTimer
$rainTimer.Interval = [TimeSpan]::FromMilliseconds(40)
$rainTimer.Add_Tick({
    $h = $win.ActualHeight
    foreach ($col in $script:RainCols) {
        $col.T.Y += $col.Speed
        if ($col.T.Y -gt $h) {
            $col.Len = $rnd.Next(8, 28)
            $col.TB.Text = New-RainText $col.Len
            $col.T.Y = - ($col.Len * $LH) - $rnd.Next(0, 300)
            $col.Speed = 2 + $rnd.NextDouble() * 5
        } elseif ($rnd.Next(0, 30) -eq 0) {
            $col.TB.Text = New-RainText $col.Len
        }
    }
})
function Set-Rain([bool]$On) { $rainTimer.Stop() }   # minimal look: no matrix rain
$BtnRain.Add_Click({ Set-Rain (-not $rainTimer.IsEnabled); Set-L3Setting 'Rain' $rainTimer.IsEnabled })

# ------------------------------------------------------------------ intro (icon rises, glow, flash, logo)
function Add-L3Anim($sb, $target, $prop, $from, $to, [double]$begin, [double]$dur, [string]$ease) {
    $a = New-Object System.Windows.Media.Animation.DoubleAnimation
    if ($null -ne $from) { $a.From = $from }
    $a.To = $to
    $a.BeginTime = [TimeSpan]::FromSeconds($begin)
    $a.Duration = [System.Windows.Duration]::new([TimeSpan]::FromSeconds($dur))
    if ($ease) {
        $e = New-Object ("System.Windows.Media.Animation.$ease")
        $e.EasingMode = 'EaseOut'
        $a.EasingFunction = $e
    }
    [System.Windows.Media.Animation.Storyboard]::SetTarget($a, $target)
    $pp = if ($prop -is [System.Windows.PropertyPath]) { $prop } else { New-Object System.Windows.PropertyPath($prop) }
    [System.Windows.Media.Animation.Storyboard]::SetTargetProperty($a, $pp)
    $sb.Children.Add($a)
}

$script:DecodeTicks = 0
$decodeTimer = New-Object System.Windows.Threading.DispatcherTimer
$decodeTimer.Interval = [TimeSpan]::FromMilliseconds(45)
$decodeTimer.Add_Tick({
    $final = 'LAGK3U'
    $script:DecodeTicks++
    $locked = [math]::Floor($script:DecodeTicks / 2)
    $s = ''
    for ($i = 0; $i -lt $final.Length; $i++) {
        if ($i -lt $locked) { $s += $final[$i] } else { $s += $glyphs[$rnd.Next($glyphs.Count)] }
    }
    $IntroText.Text = $s
    if ($locked -ge $final.Length) { $decodeTimer.Stop(); $IntroText.Text = $final }
})

function Start-Intro {
    $n = { param($name) $win.FindName($name) }
    $sb = New-Object System.Windows.Media.Animation.Storyboard
    # glow blooms, the logo pops in, the name slides in, a line + tagline, then it all lifts away
    Add-L3Anim $sb $IntroGlow 'Opacity' 0 1 0.0 0.7 'SineEase'
    Add-L3Anim $sb $GlowScale 'ScaleX' 0.3 1.15 0.0 1.4 'CubicEase'
    Add-L3Anim $sb $GlowScale 'ScaleY' 0.3 1.15 0.0 1.4 'CubicEase'
    Add-L3Anim $sb (& $n 'IntroLogo') 'Opacity' 0 1 0.15 0.35 $null
    Add-L3Anim $sb (& $n 'LogoScale') 'ScaleX' 0.55 1 0.15 0.7 'BackEase'
    Add-L3Anim $sb (& $n 'LogoScale') 'ScaleY' 0.55 1 0.15 0.7 'BackEase'
    Add-L3Anim $sb (& $n 'IntroName') 'Opacity' 0 1 0.45 0.45 $null
    Add-L3Anim $sb (& $n 'NameMove') 'X' -28 0 0.45 0.6 'CubicEase'
    Add-L3Anim $sb (& $n 'IntroLine') 'Width' 0 120 0.85 0.5 'CubicEase'
    Add-L3Anim $sb (& $n 'IntroTag') 'Opacity' 0 1 1.0 0.45 $null
    Add-L3Anim $sb (& $n 'IntroLift') 'Y' 0 -26 2.05 0.5 'CubicEase'
    Add-L3Anim $sb $IntroWord 'Opacity' 1 0 2.05 0.4 $null
    Add-L3Anim $sb $Intro 'Opacity' 1 0 2.2 0.45 $null
    Add-L3Anim $sb $MainUI 'Opacity' 0 1 2.25 0.45 $null
    Add-L3Anim $sb $MainScale 'ScaleX' 0.98 1 2.25 0.5 'CubicEase'
    Add-L3Anim $sb $MainScale 'ScaleY' 0.98 1 2.25 0.5 'CubicEase'
    $sb.Add_Completed({ $Intro.Visibility = 'Collapsed'; $win.Topmost = $false })

    # intro sound: your own src\assets\intro.mp3 / intro.wav if present, else the whoosh
    $snd = $null
    foreach ($f in 'intro.mp3', 'intro.wav', 'intro-whoosh.wav') {
        $p = Join-Path $Root "assets\$f"
        if (Test-Path $p) { $snd = $p; break }
    }
    if ($snd) {
        $script:IntroPlayer = New-Object System.Windows.Media.MediaPlayer
        $script:IntroPlayer.Open([Uri]$snd)
        $script:IntroPlayer.Volume = 0.5
        $script:IntroPlayer.Play()
    }
    $sb.Begin()
}

function Skip-Intro {
    $Intro.Visibility = 'Collapsed'
    $MainUI.Opacity = 1; $MainScale.ScaleX = 1; $MainScale.ScaleY = 1
    Set-Rain ([bool](Get-L3Setting 'Rain' $true))
}

# ------------------------------------------------------------------ ui helpers
function New-L3Text([string]$text, $brush, [double]$size = 13, [string]$weight = 'Normal') {
    $t = New-Object System.Windows.Controls.TextBlock
    $t.Text = (T $text); $t.Foreground = $brush; $t.FontSize = $size; $t.FontWeight = $weight
    $t.TextWrapping = 'Wrap'
    if ($size -le 14) { $t.LineHeight = [math]::Round($size * 1.5) }   # calm reading rhythm
    $t
}
function New-L3Button([string]$text, [scriptblock]$onClick) {
    $b = New-Object System.Windows.Controls.Button
    $b.Content = (Format-L3Caps (T $text)); $b.Style = $win.Resources['L3Btn']; $b.Margin = '0,0,10,10'
    $b.Add_Click($onClick)
    $b
}

# ------------------------------------------------------------------ pages
$Pages = [ordered]@{
    home      = @('HOME',        '')
    system    = @('SYSTEM',      'Your Windows (custom builds too), hardware, things people miss, and driver updates.')
    presets   = @('PRESETS',     'One click: apply a whole set of tweaks. Already-applied tweaks are skipped, everything can be undone.')
    dashboard = @('DASHBOARD',   'Snapshot your PC before and after tweaking. Real numbers + a Task Manager screenshot, side by side.')
    toggles   = @('TOGGLES',     'Turn Windows features ON / OFF. Every switch saves the original values first and can be reversed.')
    gaming    = @('GAMING',      'Game Bar, Game Mode, GPU scheduling, windowed-game optimizations, power throttling.')
    latency   = @('LATENCY',     'How fast Windows reacts: CPU scheduler, multimedia scheduler, timer, USB and CPU power states, power plan.')
    laptop    = @('LAPTOP',      'Charger = full power, battery = long life. And make games use the powerful GPU.')
    network   = @('NETWORK',     'Wi-Fi + Ethernet tweaks like TCP Optimizer. Only real, measurable settings.')
    nvidia    = @('NVIDIA',      'NVIDIA Control Panel > Manage 3D settings > Global settings, set through the official driver API.')
    mouse     = @('MOUSE',       'Raw 1:1 aim, no accessibility popups in game, USB input devices always awake.')
    taskbar   = @('TASKBAR',     'Only what you use on the taskbar. Every switch can be reversed, and no preset changes the first three.')
    privacy   = @('PRIVACY',     'Telemetry, ads, Copilot/Recall, web search, activity history. Documented Windows policies only.')
    services  = @('SERVICES',    'Background services almost nobody needs. Core Windows services are never touched.')
    startup   = @('STARTUP',     'Programs that start with Windows. Same switch as Task Manager > Startup apps: nothing is deleted, flip it back any time.')
    debloat   = @('DEBLOAT',     'Pre-installed apps found on this PC. Store, Xbox app, Photos, Calculator, Notepad, Paint and other useful apps are never listed.')
    clean     = @('DEEP CLEAN',  'Frees space from caches, temp files, logs and dumps. Never touches your files, game saves, passwords or GPU shader caches.')
    repair    = @('REPAIR',      'One-click fixes for common Windows problems, using only Windows'' own tools.')
    updates   = @('UPDATES',     'Control Windows Update without turning it off: keep security updates, stop the surprises.')
}
# menu: Segoe MDL2 Assets glyph + a label in normal case
$NavLabel = @{ home = 'Home'; system = 'System'; presets = 'Presets'; dashboard = 'Dashboard'; toggles = 'Toggles'; gaming = 'Gaming'; latency = 'Latency'
               laptop = 'Laptop'; network = 'Network'; nvidia = 'NVIDIA'; mouse = 'Mouse'; taskbar = 'Taskbar'; privacy = 'Privacy'; services = 'Services'; startup = 'Startup'
               debloat = 'Debloat'; clean = 'Deep clean'; repair = 'Repair'; updates = 'Updates' }
$NavGlyph = @{ home = 0xE80F; system = 0xE770; presets = 0xEA37; dashboard = 0xE9D9; toggles = 0xE8AB; gaming = 0xE7FC; latency = 0xE916
               laptop = 0xE7F8; network = 0xE968; nvidia = 0xE9F5; mouse = 0xE962; taskbar = 0xE90E; privacy = 0xE72E; services = 0xE713; startup = 0xE7E8
               debloat = 0xE74D; clean = 0xEA99; repair = 0xE90F; updates = 0xE895 }
function Build-L3Nav {
    $Nav.Children.Clear()
    foreach ($k in $Pages.Keys) {
        $b = New-Object System.Windows.Controls.Button
        $b.Style = $win.Resources['NavBtn']
        $sp = New-Object System.Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
        $ic = New-Object System.Windows.Controls.TextBlock; $ic.Text = [string][char]$NavGlyph[$k]; $ic.FontFamily = 'Segoe MDL2 Assets'; $ic.FontSize = 15; $ic.Width = 28; $ic.VerticalAlignment = 'Center'; $ic.Foreground = $C.Accent
        $lb = New-Object System.Windows.Controls.TextBlock; $lb.Text = (T $NavLabel[$k]); $lb.VerticalAlignment = 'Center'
        [void]$sp.Children.Add($ic); [void]$sp.Children.Add($lb)
        $b.Content = $sp
        $b.Tag = $k
        $b.Add_Click({ param($s, $e) Show-L3Page $s.Tag })
        [void]$Nav.Children.Add($b)
    }
}
Build-L3Nav

# header labels in the current language (the language button always shows the OTHER language)
function Update-L3HeaderText {
    $BtnLang.Content = if ($script:Lang -eq 'el') { 'ENGLISH' } else { $script:L3LangLabel }
    $BtnShare.Content = Format-L3Caps (T 'SHARE (zip for a friend)')
    $SearchHint.Text = T 'Search tweaks'
    $BtnRain.Content = if ($rainTimer.IsEnabled) { T 'RAIN: ON' } else { T 'RAIN: OFF' }
    $BtnMode.Content = if ($script:Mode -eq 'easy') { Format-L3Caps (T 'ADVANCED  >') } else { Format-L3Caps (T '<  EASY MODE') }
}
$BtnLang.Add_Click({
    $script:Lang = if ($script:Lang -eq 'el') { 'en' } else { 'el' }
    Set-L3Setting 'Lang' $script:Lang
    Build-L3Nav; Update-L3HeaderText
    if ($script:CurrentPage) { Show-L3Page $script:CurrentPage }
})

function Show-L3Page([string]$key) {
    foreach ($b in $Nav.Children) {
        if ($b.Tag -eq $key) { $b.Background = $C.Line; $b.Foreground = $C.White }
        else                 { $b.Background = $C.Clear; $b.Foreground = $C.Text }
    }
    $script:CurrentPage = $key
    if ($key -ne 'search') { $script:PageBeforeSearch = $key; Clear-L3SearchBox }
    $PageTitle.Text = if ($key -eq 'search') { T 'Search' } else { T $NavLabel[$key] }
    $PageSub.Text = if ($key -eq 'search') { '' } else { T $Pages[$key][1] }
    $Page.Children.Clear()
    $script:PendingCards = @{}
    $script:PageToken = [guid]::NewGuid().ToString()
    switch ($key) {
        'home'      { Build-Home }
        'dashboard' { Build-Dashboard }
        'toggles'   { Build-TweakList 'toggles' }
        'network'   { Build-Network }
        'gaming'    { Build-Gaming }
        'presets'   { Build-Presets }
        'laptop'    { Build-Laptop }
        'nvidia'    { Build-Nvidia }
        'taskbar'   { Build-TweakList 'taskbar'; Add-L3Tweaks ($script:L3Tweaks | Where-Object Id -eq 'priv.widgets') }
        'privacy'   { Build-TweakList 'privacy' }
        'services'  { Build-TweakList 'services' }
        'debloat'   { Build-Debloat }
        'clean'     { Build-Clean }
        'repair'    { Build-Repair }
        'updates'   { Build-Updates }
        'startup'   { Build-Startup }
        'mouse'     { Build-TweakList 'mouse'; Add-L3Section '## CUSTOM ACCELERATION CURVES' 'Raw Accel (free, open source, signed driver) gives custom sensitivity curves like a pro setup. lagk3u does not modify drivers: get it from the official page.' $C.Green; [void]$Page.Children.Add((New-L3Button '[ OPEN RAW ACCEL (official GitHub) ]' { Start-Process $script:RawAccelUrl })) }
        'latency'   { Build-TweakList 'latency' }
        'system'    { Build-System }
        'search'    { Build-Search }
        default {
            $PageSub.Text = 'Module under construction.'
            [void]$Page.Children.Add((New-L3Text '[ BUILDING... ]  this module is next on the list.' $C.Dim 14))
        }
    }
    # read the switches' real states in the background, then fill them in (if the page is still open)
    if ($script:PendingCards.Count) {
        $script:StateToken = $script:PageToken
        $known = @{}; foreach ($t in $script:L3Tweaks) { $known[$t.Id] = $true }
        Start-L3Async 'param($r, $ids) . (Join-Path $r "core\Health.ps1"); Get-L3TweakStates $r $ids' @($Root, @($script:PendingCards.Keys)) {
            param($res, $err)
            if ($script:StateToken -ne $script:PageToken) { return }      # user moved to another page
            $states = @($res)[0]
            foreach ($id in @($script:PendingCards.Keys)) {
                $cb = $script:PendingCards[$id]
                if ($states -and $states.ContainsKey($id)) { Update-L3Card $cb $states[$id] } else { Update-L3Card $cb }
                $cb.IsEnabled = $IsAdmin
            }
            $script:PendingCards = @{}
        }
    }
    # scroll to the top after the new page has been laid out (a focused switch can scroll it down)
    $PageScroll.Dispatcher.BeginInvoke([Action] { $PageScroll.ScrollToTop() }, [System.Windows.Threading.DispatcherPriority]::ContextIdle) | Out-Null
}

# ------------------------------------------------------------------ tweak cards
$LevelBrush = @{ safe = $C.Sky; gaming = $C.Amber; extreme = $C.Red }

function Update-L3Card($cb, $State = $null) {
    $t = $cb.Tag.T
    $on = $false
    if ($null -ne $State) { $on = [bool]$State } else { try { $on = [bool](& $t.IsOn) } catch {} }
    $cb.IsChecked = $on
    if ($t.Type -eq 'Tweak') {
        if ($on) { $cb.Tag.Status.Text = (Format-L3Caps (T 'APPLIED')); $cb.Tag.Status.Foreground = $C.Accent }
        else     { $cb.Tag.Status.Text = (Format-L3Caps (T 'DEFAULT')); $cb.Tag.Status.Foreground = $C.Dim }
    } else {
        if ($on) { $cb.Tag.Status.Text = 'On';  $cb.Tag.Status.Foreground = $C.Accent }
        else     { $cb.Tag.Status.Text = 'Off'; $cb.Tag.Status.Foreground = $C.Dim }
    }
}

function Invoke-L3CardToggle($cb) {
    $t = $cb.Tag.T
    $want = [bool]$cb.IsChecked
    $cb.IsEnabled = $false
    $word = if ($t.Type -eq 'Tweak') { if ($want) { 'APPLY' } else { 'REVERT' } } else { if ($want) { 'ON' } else { 'OFF' } }
    Write-L3Log ("> {0} -> {1}" -f $t.Name, $word)
    try { Invoke-L3Toggle $t $want } catch { Write-L3Log "  ERROR: $($_.Exception.Message)" }
    Update-L3Card $cb
    if ([bool]$cb.IsChecked -eq $want) { Write-L3Log '  done. verified by reading the system again.' }
    else { Write-L3Log '  WARNING: not every change was accepted (see FAIL / skip lines above).' }
    $cb.IsEnabled = $IsAdmin
}

function New-L3CardShell($t) {
    $card = New-Object System.Windows.Controls.Border
    $card.Background = $C.Card; $card.BorderBrush = $C.Line; $card.BorderThickness = 1
    $card.BorderThickness = 0; $card.CornerRadius = 14; $card.Padding = '20,16'; $card.Margin = '0,0,0,10'
    $g = New-Object System.Windows.Controls.Grid
    $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = '*'
    $c2 = New-Object System.Windows.Controls.ColumnDefinition; $c2.Width = 'Auto'
    $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2)

    $left = New-Object System.Windows.Controls.StackPanel
    $head = New-Object System.Windows.Controls.WrapPanel
    [void]$head.Children.Add((New-L3Text $t.Name $C.White 15.5 'SemiBold'))
    if ($t.Level) {
        $pill = New-Object System.Windows.Controls.Border; $pill.CornerRadius = 8; $pill.Padding = '8,1'; $pill.Margin = '10,2,0,0'; $pill.VerticalAlignment = 'Center'
        $pill.Background = $C.Line; $pill.Child = (New-L3Text $t.Level $LevelBrush[$t.Level] 11 'SemiBold'); [void]$head.Children.Add($pill)
    }
    [void]$left.Children.Add($head)
    $d = New-L3Text $t.Desc $C.Text 13; $d.Margin = '0,6,0,0'; $d.MaxWidth = 720; $d.HorizontalAlignment = 'Left'
    [void]$left.Children.Add($d)
    if ($t.Warning) { $w = New-L3Text $t.Warning $C.Amber 12.5; $w.Margin = '0,6,0,0'; [void]$left.Children.Add($w) }
    $skip = Get-L3SkipReason $t
    if ($skip) { $sk = New-L3Text ((T 'NOT FOR THIS PC: ') + (T $skip)) $C.Red 12 'Bold'; $sk.Margin = '0,4,0,0'; [void]$left.Children.Add($sk) }
    $exp = New-Object System.Windows.Controls.Expander
    $exp.Header = (Format-L3Caps (T 'what it changes')); $exp.Foreground = $C.Dim; $exp.FontSize = 11.5; $exp.Margin = '0,6,0,0'
    $ch = New-L3Text (($t.Changes | ForEach-Object { '  ' + $_ }) -join "`n") $C.Gray 11.5
    $ch.Margin = '0,4,0,0'
    $exp.Content = $ch
    [void]$left.Children.Add($exp)
    [System.Windows.Controls.Grid]::SetColumn($left, 0)
    [void]$g.Children.Add($left)

    $right = New-Object System.Windows.Controls.StackPanel
    $right.VerticalAlignment = 'Center'; $right.Margin = '20,0,0,0'
    [System.Windows.Controls.Grid]::SetColumn($right, 1)
    [void]$g.Children.Add($right)
    $card.Child = $g
    @{ Card = $card; Right = $right; Left = $left }
}

function Add-L3SwitchCard($t) {
    $sh = New-L3CardShell $t
    $status = New-L3Text '' $C.Green 13 'Bold'
    $status.HorizontalAlignment = 'Center'; $status.Margin = '0,0,0,6'
    $cb = New-Object System.Windows.Controls.CheckBox
    $cb.Style = $win.Resources['L3Switch']
    $cb.HorizontalAlignment = 'Center'
    $cb.Tag = @{ T = $t; Status = $status }
    $cb.IsEnabled = $IsAdmin
    $cb.Add_Click({ param($s, $e) Invoke-L3CardToggle $s })
    [void]$sh.Right.Children.Add($status)
    [void]$sh.Right.Children.Add($cb)
    [void]$Page.Children.Add($sh.Card)
    # the real state is read in the background (see Show-L3Page) so the page opens instantly
    $status.Text = (T 'checking'); $status.Foreground = $C.Gray; $cb.IsEnabled = $false
    $script:PendingCards[$t.Id] = $cb
}

function Add-L3ChoiceCard($t) {
    $sh = New-L3CardShell $t
    $sh.Right.VerticalAlignment = 'Top'
    $cur = $null
    try { $cur = & $t.GetChoice } catch {}
    $now = New-L3Text ((T 'current: ') + $(if ($cur) { $cur } else { '?' })) $C.Green 12 'Bold'
    $now.Margin = '0,0,0,6'
    [void]$sh.Left.Children.Insert(1, $now)
    $wp = New-Object System.Windows.Controls.WrapPanel
    $wp.MaxWidth = 300
    $opts = $t.Options
    if ($opts -is [scriptblock]) { $opts = & $opts }
    foreach ($opt in @($opts.Keys)) {
        $b = New-L3Button $opt { param($s, $e)
            $tw = $s.Tag.T
            Write-L3Log ("> {0} -> {1}" -f $tw.Name, $s.Tag.O)
            try {
                if ($s.Tag.O -eq 'AUTO' -and (Test-L3HasBackup $tw.Id)) { [void](Undo-L3Tweak $tw.Id) }
                if ((& $tw.GetChoice) -ne $s.Tag.O) { & $tw.SetChoice $tw.Id $s.Tag.O }
            } catch { Write-L3Log "  ERROR: $($_.Exception.Message)" }
            Write-L3Log ('  now: ' + (& $tw.GetChoice))
            Show-L3Page $script:CurrentPage
        }
        $b.Tag = @{ T = $t; O = $opt }
        $b.Margin = '0,0,6,6'; $b.Padding = '10,5'; $b.FontSize = 12
        if ($cur -eq $opt) { $b.Background = $C.Accent; $b.BorderBrush = $C.Accent; $b.Foreground = $C.White }
        else { $b.Background = $C.Line; $b.BorderBrush = $C.Line; $b.Foreground = $C.Text }
        $b.IsEnabled = $IsAdmin
        [void]$wp.Children.Add($b)
    }
    [void]$sh.Right.Children.Add($wp)
    [void]$Page.Children.Add($sh.Card)
}

function Add-L3Tweaks($list) {
    foreach ($t in $list) {
        if ($t.Type -eq 'Choice') { Add-L3ChoiceCard $t } else { Add-L3SwitchCard $t }
    }
}

function Add-L3Section([string]$title, [string]$sub, $brush) {
    $h = New-L3Text $title $(if ($brush -eq $C.Amber -or $brush -eq $C.Red) { $brush } else { $C.White }) 17 'SemiBold'
    $h.Text = Format-L3Caps $h.Text
    $h.Margin = '0,26,0,4'
    [void]$Page.Children.Add($h)
    if ($sub) { $s = New-L3Text $sub $C.Dim 12.5; $s.Margin = '0,0,0,12'; $s.MaxWidth = 780; $s.HorizontalAlignment = 'Left'; [void]$Page.Children.Add($s) }
}

function Build-TweakList([string]$cat) {
    Add-L3Tweaks ($script:L3Tweaks | Where-Object { $_.Category -eq $cat })
}

function Build-Network {
    $all = $script:L3Tweaks | Where-Object { $_.Category -eq 'network' -and -not $_.Retired }
    $wifi = Get-L3Adapter wifi
    $eth = Get-L3Adapter ethernet
    $active = 'none'
    if ($wifi -and $wifi.Status -eq 'Up') { $active = 'Wi-Fi' }
    if ($eth -and $eth.Status -eq 'Up') { $active = 'Ethernet' }
    $PageSub.Text = T "Detected connection: $active.  [SAFE] = for everyone  [GAMING] = lower latency  [EXTREME] = read the warning.  Card settings start working after a restart."

    Add-L3Section '## ALL CONNECTIONS' '' $C.Green
    Add-L3Tweaks ($all | Where-Object { $_.Section -eq 'common' })

    $tag = { param($a) if (-not $a) { '(no adapter found)' } elseif ($a.Status -eq 'Up') { "$($a.InterfaceDescription)   [ CONNECTED ]" } else { "$($a.InterfaceDescription)   [ not connected ]" } }
    Add-L3Section '## WI-FI' (& $tag $wifi) $(if ($active -eq 'Wi-Fi') { $C.Green } else { $C.Dim })
    if ($wifi) { Add-L3Tweaks ($all | Where-Object { $_.Section -eq 'wifi' }) }
    Add-L3Section '## ETHERNET' (& $tag $eth) $(if ($active -eq 'Ethernet') { $C.Green } else { $C.Dim })
    if ($eth) { Add-L3Tweaks ($all | Where-Object { $_.Section -eq 'ethernet' }) }
}

# ------------------------------------------------------------------ updates of lagk3u itself
function Start-L3UpdateCheck([bool]$Quiet) {
    if (-not (Get-L3UpdateRepo $Root)) { if (-not $Quiet) { Write-L3Log '  updates: no update source set in src\update.json' }; return }
    if (-not $Quiet) { Write-L3Log '> checking for a new lagk3u version...' }
    Start-L3Async 'param($r, $v) . (Join-Path $r "core\Update.ps1"); Get-L3LatestRelease $r $v' @($Root, $script:Version) {
        param($res, $err)
        $rel = @($res)[0]
        if ($err -or -not $rel) { if (-not $Quiet) { Write-L3Log "  update check failed: $err" }; return }
        if (-not $rel.Newer) { if (-not $Quiet) { Write-L3Log "  you have the latest version (v$script:Version)" }; return }
        Write-L3Log "  NEW VERSION available: v$($rel.Version) (you have v$script:Version)"
        $msg = (T "lagk3u v$($rel.Version) is available (you have v$script:Version). Update now?") + $(if ($rel.Notes) { "`n`n" + $rel.Notes.Substring(0, [math]::Min(600, $rel.Notes.Length)) } else { '' })
        if ([System.Windows.MessageBox]::Show($msg, 'lagk3u optimizer', 'YesNo', 'Question') -ne 'Yes') { return }
        Write-L3Log "> updating to v$($rel.Version)..."
        $script:PendingRelease = $rel
        Start-L3Async 'param($r, $rel) . (Join-Path $r "core\Update.ps1"); Get-L3UpdatePackage $rel' @($Root, $rel) {
            param($res2, $err2)
            $pkg = [string](@($res2)[-1])
            if ($err2 -or -not $pkg) { Write-L3Log "  update failed: $err2"; [System.Windows.MessageBox]::Show((T "Update failed: $err2"), 'lagk3u optimizer') | Out-Null; return }
            Write-L3Log "  v$($script:PendingRelease.Version) downloaded and checked. lagk3u closes, updates and opens again..."
            Start-L3UpdateApply $pkg (Split-Path $Root) $PID
            $win.Close()
        }
    }
}

# ------------------------------------------------------------------ system page
function Add-L3KV([string]$k, [string]$v) {
    $g = New-Object System.Windows.Controls.Grid
    $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = '150'
    $c2 = New-Object System.Windows.Controls.ColumnDefinition; $c2.Width = '*'
    $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2)
    $a = New-L3Text $k $C.Dim 12.5; $b = New-L3Text $v $C.Text 12.5
    [System.Windows.Controls.Grid]::SetColumn($b, 1)
    [void]$g.Children.Add($a); [void]$g.Children.Add($b)
    $g.Margin = '0,1,0,1'
    [void]$Page.Children.Add($g)
}

function Build-System {
    if (-not $script:SysCache) {
        $script:SysCache = @{ Os = Get-L3OsInfo; Specs = Get-L3Specs }
        $script:SysCache.Checks = Get-L3Checks $script:SysCache.Specs
        $script:SysCache.Drivers = @(Get-L3Drivers)
    }
    $os = $script:SysCache.Os; $sp = $script:SysCache.Specs

    Add-L3Section '## WINDOWS' '' $C.Green
    Add-L3KV 'System' ("{0} {1} {2}  (build {3}, installed {4})" -f $os.Name, $os.Edition, $os.Version, $os.Build, $os.Installed)
    if ($os.Custom.Count) {
        foreach ($co in $os.Custom) { Add-L3KV 'Custom OS' ("{0}  -  {1}" -f $co.Name, $co.Detail) }
    } else { Add-L3KV 'Custom OS' 'none detected (stock Windows)' }

    Add-L3Section '## HARDWARE' '' $C.Green
    Add-L3KV 'Model' ("{0}{1}" -f $sp.Model, $(if ($sp.IsLaptop) { '   [LAPTOP]' } else { '' }))
    Add-L3KV 'CPU' ("{0}  -  {1}" -f $sp.Cpu, $sp.CpuCores)
    foreach ($g in $sp.Gpus) { Add-L3KV 'GPU' ("{0}{1}  -  driver {2}" -f $g.Name, $(if ($g.VramGB) { " ($($g.VramGB) GB)" } else { '' }), $g.Driver) }
    Add-L3KV 'RAM' ("{0} GB, {1} module(s), {2} MT/s, {3}  -  {4}" -f $sp.RamGB, $sp.RamModules, $sp.RamSpeed, $(if ($sp.RamChannels -ge 2) { 'dual channel' } else { 'single channel' }), $sp.RamParts)
    foreach ($d in $sp.Disks) { Add-L3KV 'Disk' ("{0}  -  {1} GB" -f $d.Model, $d.SizeGB) }
    Add-L3KV 'Board / BIOS' ("{0}  -  BIOS {1}" -f $sp.Board, $sp.Bios)
    if ($sp.Display) { Add-L3KV 'Screen' ("{0}x{1} @ {2} Hz (max {3} Hz)" -f $sp.Display[0], $sp.Display[1], $sp.Display[2], $sp.Display[3]) }
    if ($sp.Battery) {
        $bt = "{0:N1} Wh full charge" -f ($sp.Battery.FullmWh / 1000)
        if ($sp.Battery.HealthPct) { $bt += ("  -  health {0}% of {1:N1} Wh original" -f $sp.Battery.HealthPct, ($sp.Battery.DesignmWh / 1000)) }
        Add-L3KV 'Battery' $bt
    }

    Add-L3Section '## CHECKS' 'Things that cost performance and are easy to miss.' $C.Green
    foreach ($ck in $script:SysCache.Checks) {
        $mark = @{ ok = '[ OK ]'; warn = '[ !! ]'; info = '[ -- ]' }[$ck.Status]
        $br = @{ ok = $C.Green; warn = $C.Amber; info = $C.Gray }[$ck.Status]
        $t = New-L3Text ("$mark  " + $ck.Title) $br 12.5 'Bold'; $t.Margin = '0,3,0,0'
        [void]$Page.Children.Add($t)
        if ($ck.Detail) { $d = New-L3Text ('        ' + $ck.Detail) $C.Gray 11.5; [void]$Page.Children.Add($d) }
    }

    Add-L3Section '## THIS PROGRAM' "lagk3u v$script:Version - data, backups and log: $script:L3Data" $C.Green
    $pb = New-Object System.Windows.Controls.WrapPanel; $pb.Margin = '0,0,0,6'
    [void]$pb.Children.Add((New-L3Button '[ CREATE DESKTOP + START MENU SHORTCUTS ]' { foreach ($l in (New-L3Shortcuts $Root)) { Write-L3Log "  shortcut: $l" } }))
    [void]$pb.Children.Add((New-L3Button '[ OPEN DATA FOLDER ]' { Start-Process explorer.exe $script:L3Data }))
    [void]$Page.Children.Add($pb)
    $gp = New-Object System.Windows.Controls.DockPanel; $gp.Margin = '0,4,0,10'
    $gcb = New-Object System.Windows.Controls.CheckBox; $gcb.Style = $win.Resources['L3Switch']; $gcb.IsChecked = (Test-L3GuardTask); $gcb.IsEnabled = $IsAdmin; $gcb.Margin = '0,0,12,0'
    $gcb.Add_Click({ param($s, $e) Set-L3GuardTask ([bool]$s.IsChecked) $Root; $s.IsChecked = (Test-L3GuardTask) })
    [void]$gp.Children.Add($gcb)
    [void]$gp.Children.Add((New-L3Text 'GUARD: at every sign-in, re-apply the tweaks you chose if Windows updates, drivers or apps undid them.' $C.Text 12.5))
    [void]$Page.Children.Add($gp)
    $up = New-Object System.Windows.Controls.DockPanel; $up.Margin = '0,0,0,10'
    $ucb = New-Object System.Windows.Controls.CheckBox; $ucb.Style = $win.Resources['L3Switch']; $ucb.IsChecked = [bool](Get-L3Setting 'AutoUpdate' $true); $ucb.Margin = '0,0,12,0'
    $ucb.Add_Click({ param($s, $e) Set-L3Setting 'AutoUpdate' ([bool]$s.IsChecked) })
    [void]$up.Children.Add($ucb)
    $ub = New-L3Button '[ CHECK FOR UPDATES ]' { Start-L3UpdateCheck $false }; $ub.Margin = '0,0,12,0'; $ub.IsEnabled = $IsAdmin
    [void]$up.Children.Add($ub)
    [void]$up.Children.Add((New-L3Text 'UPDATES: check for a new lagk3u version every time it starts.' $C.Text 12.5))
    [void]$Page.Children.Add($up)

    Add-L3Section '## DRIVERS' 'Installed version and date. An old date does NOT mean a newer driver exists: laptop makers often keep the same one for years. CHECK DRIVER UPDATES (HOME) finds real updates.' $C.Green
    $bar = New-Object System.Windows.Controls.WrapPanel; $bar.Margin = '0,0,0,8'
    [void]$bar.Children.Add((New-L3Button '[ CHECK NVIDIA DRIVER ]' { Start-L3NvidiaCheck }))
    [void]$bar.Children.Add((New-L3Button '[ SEARCH WINDOWS UPDATE FOR DRIVERS ]' { Start-L3WUDriverSearch }))
    [void]$bar.Children.Add((New-L3Button '[ RESCAN ]' { $script:SysCache = $null; Show-L3Page 'system' }))
    [void]$Page.Children.Add($bar)
    $script:DrvStatus = New-L3Text $script:DrvStatusText $C.Green 12.5 'Bold'
    $script:DrvStatus.Margin = '0,0,0,8'
    [void]$Page.Children.Add($script:DrvStatus)
    foreach ($d in $script:SysCache.Drivers) {
        $age = ''; $br = $C.Text
        if ($d.Date) {
            $months = [math]::Floor(((Get-Date) - $d.Date).TotalDays / 30)
            $age = $d.Date.ToString('yyyy-MM-dd')
            if ($months -ge 24) { $br = $C.Gray }
        }
        Add-L3KV $d.Class ("{0}  -  {1}  -  {2}" -f $d.Device, $d.Version, $age)
        $Page.Children[$Page.Children.Count - 1].Children[1].Foreground = $br
    }
}

function Set-L3DrvStatus([string]$text) {
    $script:DrvStatusText = $text
    if ($script:DrvStatus) { $script:DrvStatus.Text = $text }
}

function Start-L3NvidiaCheck {
    Set-L3DrvStatus 'asking nvidia.com for the latest driver...'
    Write-L3Log '> checking the latest NVIDIA driver on nvidia.com'
    Start-L3Async 'param($r) . (Join-Path $r "core\SystemInfo.ps1"); Get-L3NvidiaLatest' @($Root) {
        param($res, $err)
        $n = @($res)[0]
        if ($err) { $m = "NVIDIA check failed: $err" }
        elseif (-not $n) { $m = 'No NVIDIA graphics card found.' }
        elseif (-not $n.Latest) { $m = "NVIDIA: installed $($n.Installed). $($n.Note)" }
        elseif ($n.UpToDate) { $m = "NVIDIA $($n.Installed) = latest ($($n.Released)). Up to date." }
        else {
            $m = "NVIDIA UPDATE AVAILABLE: $($n.Latest) ($($n.Released)), you have $($n.Installed). Opening the official download page..."
            Start-Process "https://www.nvidia.com/en-us/geforce/drivers/"
        }
        Set-L3DrvStatus $m
        Write-L3Log "  $m"
    }
}

function Start-L3WUDriverSearch {
    Set-L3DrvStatus 'searching Windows Update for driver updates (can take 1-2 minutes)...'
    Write-L3Log '> searching Windows Update for drivers'
    Start-L3Async 'param($r) . (Join-Path $r "core\Drivers.ps1"); (Find-L3DriverUpdates $r).WU' @($Root) {
        param($res, $err)
        if ($err) { $m = "Windows Update search failed: $err" }
        elseif (-not $res -or @($res).Count -eq 0) { $m = 'Windows Update: no driver updates available.' }
        else {
            $m = "Windows Update has $(@($res).Count) driver update(s). Install them from Settings > Windows Update > Advanced > Optional updates."
            foreach ($u in $res) { Write-L3Log "  - $($u.Title)" }
        }
        Set-L3DrvStatus $m
        Write-L3Log "  $m"
    }
}

# ------------------------------------------------------------------ wallpaper tweak
$script:WallFile = Join-Path $script:L3Data 'lagk3u-wallpaper.png'
Register-L3Tweak @{
    Id = 'extra.wallpaper'; Category = 'extra'; Type = 'Tweak'; Level = $null
    Name = 'lagk3u wallpaper'
    Desc = '"optimized by lagk3u" wallpaper, drawn at your screen resolution. Pick the style and colour below. Turning it off brings your old wallpaper back.'
    Changes = @("creates $script:WallFile", 'HKCU\Control Panel\Desktop\WallPaper (+ style = fill)')
    IsOn = { ([string](Get-L3RegValue 'HKCU:\Control Panel\Desktop' 'WallPaper')) -eq $script:WallFile }
    Apply = {
        param($Id)
        [void](New-L3BrandWallpaper -OutFile $script:WallFile)
        Set-L3Wallpaper $Id $script:WallFile
    }
}

# ------------------------------------------------------------------ presets
$LevelRank = @{ safe = 1; gaming = 2; extreme = 3 }
$PresetFile = Join-Path $script:L3Data 'preset.json'

function Get-L3PresetTweaks([string]$level) {
    $isLaptop = $false
    try { $isLaptop = @(Get-CimInstance Win32_Battery).Count -gt 0 } catch {}
    $script:L3Tweaks | Where-Object {
        $_.Type -eq 'Tweak' -and $_.Level -and $LevelRank[$_.Level] -le $LevelRank[$level] -and
        ($_.Category -ne 'laptop' -or $isLaptop) -and -not (Get-L3SkipReason $_)
    }
}

function Get-L3PresetLog {
    if (Test-Path $PresetFile) { @(Get-Content $PresetFile -Raw | ConvertFrom-Json) } else { @() }
}

function Invoke-L3Preset([string]$level) {
    $list = @(Get-L3PresetTweaks $level)
    $todo = @($list | Where-Object { -not [bool](& $_.IsOn) })
    if (-not $todo.Count -and -not $script:PresetWall.IsChecked) {
        [System.Windows.MessageBox]::Show("Everything in $($level.ToUpper()) is already applied on this PC.", 'lagk3u optimizer') | Out-Null
        return
    }
    $warn = ($todo | Where-Object Warning | ForEach-Object { " - $($_.Name): $($_.Warning)" }) -join "`n"
    $msg = "Apply $($todo.Count) tweak(s) of the $($level.ToUpper()) preset?`n($($list.Count - $todo.Count) already applied, skipped)`n`n" +
           (($todo | ForEach-Object { " + $($_.Name)" }) -join "`n")
    if ($warn) { $msg += "`n`nWARNINGS:`n$warn" }
    $msg += "`n`nTip: make a restore point first (DASHBOARD). Everything can be undone with UNDO PRESET."
    if (-not (Test-L3GuardTask)) { $msg += "`nlagk3u will also check at every sign-in that Windows did not undo them (GUARD, can be turned off in SYSTEM)." }
    # broken RAM: whatever is applied now, this PC keeps crashing and lagk3u would get the blame
    if ((Test-L3BadRam) -and [System.Windows.MessageBox]::Show((T "WARNING: Windows found FAULTY RAM on this PC.`n`nIt will keep crashing (browsers, games, blue screens) with or without tweaks. Test and replace the RAM first.`n`nContinue anyway?"), 'lagk3u optimizer', 'YesNo', 'Warning', 'No') -ne 'Yes') { return }
    if ([System.Windows.MessageBox]::Show($msg, 'lagk3u optimizer', 'YesNo', 'Question') -ne 'Yes') { return }

    Write-L3Log "> PRESET $($level.ToUpper()): $($todo.Count) tweak(s)"
    $done = New-Object System.Collections.ArrayList
    foreach ($id in (Get-L3PresetLog)) { [void]$done.Add($id) }
    foreach ($t in $todo) {
        Write-L3Log "> $($t.Name)"
        try { if ((Invoke-L3Apply $t) -and -not $done.Contains($t.Id)) { [void]$done.Add($t.Id) } }
        catch { Write-L3Log "  ERROR: $($_.Exception.Message)" }
    }
    Complete-L3Pending
    if ($script:PresetWall.IsChecked) {
        Write-L3Log '> lagk3u wallpaper'
        $w = $script:L3Tweaks | Where-Object Id -eq 'extra.wallpaper'
        try { & $w.Apply $w.Id; if (-not $done.Contains($w.Id)) { [void]$done.Add($w.Id) } } catch { Write-L3Log "  ERROR: $($_.Exception.Message)" }
    }
    ConvertTo-Json @($done) | Set-Content $PresetFile -Encoding UTF8
    if (-not (Test-L3GuardTask)) { Set-L3GuardTask $true $Root }
    $ok = @($todo | Where-Object { [bool](& $_.IsOn) }).Count
    Write-L3Log "  PRESET DONE: $ok of $($todo.Count) verified applied. Restart Windows to activate everything."
    Show-L3Page $(if ($script:Mode -eq 'easy') { 'home' } else { 'presets' })
    # some tweaks (HAGS, timer, network stack...) only work after a restart: ask, never force it
    if ([System.Windows.MessageBox]::Show((T "Done: $ok of $($todo.Count) tweak(s) applied.`n`nSome of them only start working after a restart.`nRestart now?`n(Save your work first. 'No' = restart later yourself.)"), 'lagk3u optimizer', 'YesNo', 'Question') -eq 'Yes') {
        Write-L3Log '  restarting Windows...'
        Restart-Computer -Force
    }
}

function Undo-L3Preset {
    $ids = Get-L3PresetLog
    if (-not $ids.Count) { [System.Windows.MessageBox]::Show('No preset has been applied yet.', 'lagk3u optimizer') | Out-Null; return }
    if ([System.Windows.MessageBox]::Show("Undo $($ids.Count) change(s) made by presets and restore the original values?", 'lagk3u optimizer', 'YesNo', 'Question') -ne 'Yes') { return }
    Write-L3Log "> UNDO PRESET ($($ids.Count))"
    foreach ($id in $ids) { if (Undo-L3Tweak $id) { Write-L3Log "  reverted $id" } }
    Complete-L3Pending
    Remove-Item $PresetFile -ErrorAction SilentlyContinue
    Write-L3Log '  done. Restart Windows to finish.'
    Show-L3Page 'presets'
}

function Build-Presets {
    $desc = [ordered]@{
        safe    = @('SAFE', $C.Sky, 'For everyone. Removes Windows waste without side effects: throttling, TCP profile, sleeping network card, Game Bar recording, taskbar weather/widgets, ads, telemetry, USB suspend, battery profile.')
        gaming  = @('GAMING', $C.Amber, 'SAFE + lower latency: Nagle off, CPU scheduler, MMCSS, timer resolution, HAGS, core parking, Wi-Fi/Ethernet latency settings, charger = full power.')
        extreme = @('EXTREME', $C.Red, 'GAMING + aggressive options with real trade-offs (e.g. removes the Game Bar app). Read the warnings.')
    }
    $script:PresetCount = @{}
    foreach ($lv in $desc.Keys) {
        $card = New-Object System.Windows.Controls.Border
        $card.Background = $C.Card; $card.BorderThickness = 0
        $card.CornerRadius = 14; $card.Padding = '18,14'; $card.Margin = '0,0,0,12'
        $sp = New-Object System.Windows.Controls.StackPanel
        $bar = New-Object System.Windows.Controls.Border; $bar.Width = 28; $bar.Height = 4; $bar.CornerRadius = 2; $bar.Background = $desc[$lv][1]; $bar.HorizontalAlignment = 'Left'; $bar.Margin = '0,0,0,10'
        [void]$sp.Children.Add($bar)
        [void]$sp.Children.Add((New-L3Text $desc[$lv][0] $C.White 20 'SemiBold'))
        $d = New-L3Text $desc[$lv][2] $C.Text 12.5; $d.Margin = '0,4,0,6'; [void]$sp.Children.Add($d)
        # filled in by the background scan (reading every tweak takes a few seconds)
        $cnt = New-L3Text 'checking this PC...' $C.Gray 12
        $script:PresetCount[$lv] = $cnt
        [void]$sp.Children.Add($cnt)
        $b = New-L3Button ("[ APPLY " + $desc[$lv][0] + " ]") { param($s, $e) Invoke-L3Preset $s.Tag }
        $b.Tag = $lv; $b.Margin = '0,10,0,0'; $b.HorizontalAlignment = 'Left'; $b.IsEnabled = $IsAdmin
        $b.HorizontalAlignment = 'Left'
        [void]$sp.Children.Add($b)
        $card.Child = $sp
        [void]$Page.Children.Add($card)
    }
    $script:PresetWall = New-Object System.Windows.Controls.CheckBox
    $script:PresetWall.Content = (T 'Set the lagk3u wallpaper when a preset finishes')
    $script:PresetWall.Foreground = $C.Text; $script:PresetWall.IsChecked = $true; $script:PresetWall.Margin = '0,4,0,10'
    [void]$Page.Children.Add($script:PresetWall)
    $bar = New-Object System.Windows.Controls.WrapPanel
    $u = New-L3Button '[ UNDO PRESET ]' { Undo-L3Preset }; $u.IsEnabled = $IsAdmin
    [void]$bar.Children.Add($u)
    $ua = New-L3Button '[ UNDO EVERYTHING ]' { Invoke-L3UndoAllUI }; $ua.IsEnabled = $IsAdmin; $ua.Background = $C.Line; $ua.BorderBrush = $C.Line; $ua.Foreground = $C.Red
    [void]$bar.Children.Add($ua)
    [void]$bar.Children.Add((New-L3Button '[ PREVIEW WALLPAPER ]' {
        $f = Join-Path $env:TEMP 'lagk3u-wallpaper-preview.png'
        [void](New-L3BrandWallpaper -OutFile $f); Start-Process $f }))
    [void]$Page.Children.Add($bar)
    $n = @(Get-L3PresetLog).Count
    if ($n) { $t = New-L3Text "$n change(s) from presets can be undone." $C.Gray 12; $t.Margin = '0,8,0,0'; [void]$Page.Children.Add($t) }
    Add-L3Section '## WALLPAPER' '' $C.Green
    Add-L3Tweaks ($script:L3Tweaks | Where-Object Id -eq 'extra.wallpaper')
    $ws = New-Object System.Windows.Controls.WrapPanel; $ws.Margin = '0,0,0,6'
    $curS = [string](Get-L3Setting 'WallStyle' 'terminal')
    foreach ($st in $script:L3WallStyles.Keys) {
        $sb = New-L3Button ('[ ' + $st.ToUpper() + ' ]') {
            param($s, $e)
            Set-L3Setting 'WallStyle' $s.Tag
            Write-L3Log "> wallpaper style: $($s.Tag)"
            $w = $script:L3Tweaks | Where-Object Id -eq 'extra.wallpaper'
            if ([bool](& $w.IsOn)) { [void](New-L3BrandWallpaper -OutFile $script:WallFile); [void][L3W.Wall]::SystemParametersInfo(20, 0, $script:WallFile, 3) }
            Show-L3Page 'presets'
        }
        $sb.Tag = $st; $sb.Margin = '0,0,6,6'
        if ($st -eq $curS) { $sb.Background = $C.Line }
        [void]$ws.Children.Add($sb)
    }
    [void]$Page.Children.Add($ws)
    $wc = New-Object System.Windows.Controls.WrapPanel; $wc.Margin = '0,0,0,8'
    $cur = [string](Get-L3Setting 'WallColor' 'green')
    foreach ($col in 'green', 'red') {
        $btn = New-L3Button $(if ($col -eq 'green') { '[ GREEN ]' } else { '[ RED ]' }) {
            param($s, $e)
            Set-L3Setting 'WallColor' $s.Tag
            Write-L3Log "> wallpaper color: $($s.Tag)"
            $w = $script:L3Tweaks | Where-Object Id -eq 'extra.wallpaper'
            if ([bool](& $w.IsOn)) { [void](New-L3BrandWallpaper -OutFile $script:WallFile); [void][L3W.Wall]::SystemParametersInfo(20, 0, $script:WallFile, 3) }
            Show-L3Page 'presets'
        }
        $btn.Tag = $col
        if ($col -eq 'red') { $btn.Foreground = $C.Red; $btn.BorderBrush = $C.Red }
        if ($col -eq $cur) { $btn.Background = $C.Line }
        [void]$wc.Children.Add($btn)
    }
    [void]$Page.Children.Add($wc)

    Start-L3Async 'param($r) . (Join-Path $r "core\Health.ps1"); Get-L3Health $r' @($Root) {
        param($res, $err)
        $h = @($res)[0]
        if (-not $h -or $script:CurrentPage -ne 'presets') { return }
        foreach ($lv in 'safe', 'gaming', 'extreme') {
            $p = $h.Presets[$lv]; $t = $script:PresetCount[$lv]
            if (-not $p -or -not $t) { continue }
            $t.Text = T ("{0} tweaks  -  {1} already applied on this PC  -  {2} to apply" -f $p.Total, ($p.Total - $p.Count), $p.Count)
            $t.Foreground = if ($p.Count) { $C.Text } else { $C.Green }
        }
    }
}

# ------------------------------------------------------------------ laptop page
function Build-Laptop {
    $bat = @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)
    if (-not $bat.Count) {
        [void]$Page.Children.Add((New-L3Text 'No battery found: this is a desktop. Nothing to do here.' $C.Gray 13))
        return
    }
    $b = $bat[0]
    $plug = if ($b.BatteryStatus -eq 2 -or $b.BatteryStatus -ge 6) { 'on the charger' } else { 'on battery' }
    $PageSub.Text = "Battery $($b.EstimatedChargeRemaining)%, $plug.  These settings live in the active power plan: if you switch plan, apply them again."
    Build-TweakList 'laptop'

    $gpus = @(Get-CimInstance Win32_VideoController)
    Add-L3Section '## GAMES ON THE POWERFUL GPU' $(if ($gpus.Count -gt 1) { "This PC has $($gpus.Count) GPUs ($((($gpus | ForEach-Object Name) -join ' + ')). Games listed here always use the high-performance one (Settings > Display > Graphics)." } else { 'Only one GPU found: not needed on this PC.' }) $C.Green
    if ($gpus.Count -lt 2) { return }
    $bar = New-Object System.Windows.Controls.WrapPanel; $bar.Margin = '0,0,0,8'
    $add = New-L3Button '[ ADD GAME .EXE ]' {
        $dlg = New-Object Microsoft.Win32.OpenFileDialog
        $dlg.Filter = 'Programs (*.exe)|*.exe'; $dlg.Title = 'Choose the game .exe'
        if ($dlg.ShowDialog()) { Write-L3Log "> game on high-performance GPU: $($dlg.FileName)"; Add-L3GpuGame $dlg.FileName; Show-L3Page 'laptop' }
    }
    $find = New-L3Button '[ FIND MY GAMES ]' {
        Write-L3Log '> searching Steam / Xbox / Epic / Battle.net / EA / Riot folders...'
        $script:FoundGames = @(Find-L3Games)
        Write-L3Log "  found $($script:FoundGames.Count) game(s)"
        Show-L3Page 'laptop'
    }
    $add.IsEnabled = $IsAdmin; $find.IsEnabled = $IsAdmin
    [void]$bar.Children.Add($add); [void]$bar.Children.Add($find)
    [void]$Page.Children.Add($bar)

    $prefName = @{ 0 = 'Windows decides'; 1 = 'power saving GPU'; 2 = 'HIGH PERFORMANCE GPU' }
    $set = @(Get-L3GpuGames)
    foreach ($gm in $set) {
        $row = New-Object System.Windows.Controls.DockPanel; $row.Margin = '0,2,0,2'
        $x = New-L3Button 'x' { param($s, $e) Write-L3Log "> remove GPU preference: $($s.Tag)"; Remove-L3GpuGame $s.Tag; Show-L3Page 'laptop' }
        $x.Tag = $gm.Exe; $x.Padding = '8,1'; $x.Margin = '0,0,10,0'; $x.IsEnabled = $IsAdmin
        [void]$row.Children.Add($x)
        $br = if ($gm.Pref -eq 2) { $C.Green } else { $C.Gray }
        [void]$row.Children.Add((New-L3Text ("{0}   ->  {1}{2}" -f $gm.Exe, $prefName[$gm.Pref], $(if (-not $gm.Exists) { '  (file not found)' } else { '' })) $br 12))
        [void]$Page.Children.Add($row)
    }
    if (-not $set.Count) { [void]$Page.Children.Add((New-L3Text '(no games set yet)' $C.Gray 12)) }

    if ($script:FoundGames) {
        $known = $set | ForEach-Object Exe
        $new = @($script:FoundGames | Where-Object { $known -notcontains $_.Exe })
        if ($new.Count) {
            $h = New-L3Text 'Found on this PC (click + to add):' $C.Dim 12 'Bold'; $h.Margin = '0,10,0,4'
            [void]$Page.Children.Add($h)
            $all = New-L3Button '[ + ADD ALL ]' { foreach ($fg in $script:FoundGames) { Add-L3GpuGame $fg.Exe }; Write-L3Log '  all found games added'; Show-L3Page 'laptop' }
            $all.HorizontalAlignment = 'Left'; $all.Margin = '0,0,0,6'
            [void]$Page.Children.Add($all)
            foreach ($fg in $new) {
                $row = New-Object System.Windows.Controls.DockPanel; $row.Margin = '0,2,0,2'
                $p = New-L3Button '+' { param($s, $e) Write-L3Log "> game on high-performance GPU: $($s.Tag)"; Add-L3GpuGame $s.Tag; Show-L3Page 'laptop' }
                $p.Tag = $fg.Exe; $p.Padding = '8,1'; $p.Margin = '0,0,10,0'
                [void]$row.Children.Add($p)
                [void]$row.Children.Add((New-L3Text ("{0}  -  {1}" -f $fg.Game, $fg.Exe) $C.Text 12))
                [void]$Page.Children.Add($row)
            }
        }
    }
}

# ------------------------------------------------------------------ background jobs
$script:Jobs = New-Object System.Collections.ArrayList
$jobTimer = New-Object System.Windows.Threading.DispatcherTimer
$jobTimer.Interval = [TimeSpan]::FromMilliseconds(300)
$jobTimer.Add_Tick({
    foreach ($j in @($script:Jobs)) {
        if (-not $j.H.IsCompleted) { continue }
        $res = $null; $err = $null
        try { $res = $j.PS.EndInvoke($j.H) } catch { $err = $_.Exception.Message }
        if (-not $err -and $j.PS.Streams.Error.Count) { $err = $j.PS.Streams.Error[0].ToString() }
        $j.PS.Dispose()
        [void]$script:Jobs.Remove($j)
        & $j.Done $res $err
    }
    if ($script:Jobs.Count -eq 0) { $jobTimer.Stop() }
})
function Start-L3Async([string]$Script, [object[]]$Arguments, [scriptblock]$OnDone) {
    $ps = [powershell]::Create()
    [void]$ps.AddScript($Script)
    foreach ($a in $Arguments) { [void]$ps.AddArgument($a) }
    [void]$script:Jobs.Add(@{ PS = $ps; H = $ps.BeginInvoke(); Done = $OnDone })
    $jobTimer.Start()
}

# ------------------------------------------------------------------ dashboard
$Metrics = @(
    @('CpuAvg', 'CPU usage (idle)', '%'), @('DpcPct', 'DPC time', '%'), @('InterruptPct', 'Interrupt time', '%'),
    @('InterruptsPs', 'Interrupts', '/s'), @('RamUsedGB', 'RAM in use', 'GB'), @('Processes', 'Processes', ''),
    @('Threads', 'Threads', ''), @('Handles', 'Handles', ''), @('Services', 'Running services', ''),
    @('StartupApps', 'Startup apps', ''), @('PingMs', 'Ping 1.1.1.1', 'ms'), @('JitterMs', 'Jitter', 'ms'),
    @('PacketLoss', 'Packet loss', '%')
)

function Read-L3Snap([string]$label) {
    $f = Join-Path $BenchDir "$label.json"
    if (Test-Path $f) { Get-Content $f -Raw -Encoding UTF8 | ConvertFrom-Json } else { $null }
}
function Get-L3Image([string]$path) {
    if (-not $path -or -not (Test-Path $path)) { return $null }
    $bi = New-Object System.Windows.Media.Imaging.BitmapImage
    $bi.BeginInit(); $bi.CacheOption = 'OnLoad'; $bi.CreateOptions = 'IgnoreImageCache'
    $bi.UriSource = New-Object System.Uri $path
    $bi.EndInit(); $bi
}

function Start-L3Snapshot([string]$label) {
    if ($script:SnapBusy) { return }
    $script:SnapBusy = $true
    $script:RainWasOn = $rainTimer.IsEnabled
    Set-Rain $false           # the animation must not count in the measurement
    Write-L3Log "> snapshot [$label] running (~35 s). Task Manager will open - leave it on the Performance tab."
    $script:DashStatus.Text = "measuring [$label] ... don't use the PC for ~35 seconds"
    Start-L3Async 'param($r, $l, $o) . (Join-Path $r "core\Benchmark.ps1"); Invoke-L3Snapshot -Label $l -OutDir $o' @($Root, $label, $BenchDir) {
        param($res, $err)
        $script:SnapBusy = $false
        if ($script:RainWasOn) { Set-Rain $true }
        $win.Activate() | Out-Null
        if ($err) { Write-L3Log "  snapshot ERROR: $err" } else { Write-L3Log '  snapshot saved.' }
        if ($script:CurrentPage -eq 'dashboard') { Show-L3Page 'dashboard' }
    }
}

function Start-L3RestorePoint {
    Write-L3Log '> creating a Windows restore point...'
    $RestoreBtn.IsEnabled = $false
    $script:RestoreBtnRef = $RestoreBtn
    Start-L3Async @'
try { Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop } catch {}
New-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' -Name SystemRestorePointCreationFrequency -Value 0 -PropertyType DWord -Force | Out-Null
try { Checkpoint-Computer -Description 'lagk3u optimizer' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop; 'OK' }
catch { 'FAIL: ' + $_.Exception.Message }
'@ @() {
        param($res, $err)
        $script:RestoreBtnRef.IsEnabled = $true
        $msg = "$res"
        if ($err) { $msg = "FAIL: $err" }
        if ($msg -like 'OK*') { Write-L3Log '  restore point created.' }
        else { Write-L3Log "  restore point not created ($msg). lagk3u still keeps its own backup of every change." }
    }
}

function Build-Dashboard {
    # --- live temperatures / clocks
    $live = New-Object System.Windows.Controls.Border
    $live.Background = $C.Card; $live.BorderBrush = $C.Line; $live.BorderThickness = 0; $live.CornerRadius = 14
    $live.Padding = '14,10'; $live.Margin = '0,0,0,12'
    $lsp = New-Object System.Windows.Controls.StackPanel
    [void]$lsp.Children.Add((New-L3Text '## LIVE  //  temperatures + clocks (updates every 2 s)' $C.Green 13 'Bold'))
    $script:LiveText = New-L3Text 'reading sensors...' $C.Text 13; $script:LiveText.Margin = '0,6,0,0'
    $script:LiveWarn = New-L3Text '' $C.Amber 12.5 'Bold'
    [void]$lsp.Children.Add($script:LiveText); [void]$lsp.Children.Add($script:LiveWarn)
    $live.Child = $lsp
    [void]$Page.Children.Add($live)
    $monTimer.Start()

    $bar = New-Object System.Windows.Controls.WrapPanel
    [void]$bar.Children.Add((New-L3Button '[ SNAPSHOT // BEFORE ]' { Start-L3Snapshot 'before' }))
    [void]$bar.Children.Add((New-L3Button '[ SNAPSHOT // AFTER ]' { Start-L3Snapshot 'after' }))
    $script:RestoreBtn = New-L3Button '[ RESTORE POINT ]' { Start-L3RestorePoint }
    $script:RestoreBtn.IsEnabled = $IsAdmin
    [void]$bar.Children.Add($script:RestoreBtn)
    [void]$bar.Children.Add((New-L3Button '[ OPEN DATA FOLDER ]' { Start-Process explorer.exe $script:L3Data }))
    [void]$bar.Children.Add((New-L3Button '[ EXPORT REPORT ]' {
        $f = Join-Path ([Environment]::GetFolderPath('Desktop')) "lagk3u-report-$(Get-Date -Format 'yyyy-MM-dd_HHmm').html"
        Write-L3Log '> building report...'
        try { [void](New-L3Report -OutFile $f -BenchDir $BenchDir); Write-L3Log "  report saved on the Desktop: $(Split-Path $f -Leaf)"; Start-Process $f }
        catch { Write-L3Log "  report ERROR: $($_.Exception.Message)" }
    }))
    if (-not $IsAdmin) { foreach ($b in $bar.Children) { $b.IsEnabled = $false } }
    [void]$Page.Children.Add($bar)

    $script:DashStatus = New-L3Text '1) BEFORE  ->  2) apply tweaks + restart  ->  3) AFTER' $C.Gray 12
    $script:DashStatus.Margin = '0,10,0,12'
    [void]$Page.Children.Add($script:DashStatus)

    $before = Read-L3Snap 'before'
    $after = Read-L3Snap 'after'
    if ($before -or $after) {
        $m = $before; if (-not $m) { $m = $after }
        $info = New-L3Text ("{0}  |  {1}  |  {2}" -f $m.Machine.Cpu, $m.Machine.Gpu, $m.Machine.Os) $C.Dim 11.5
        $info.Margin = '0,0,0,8'
        [void]$Page.Children.Add($info)
    }

    # comparison table
    $grid = New-Object System.Windows.Controls.Grid
    foreach ($w in '230', '150', '150', '*') {
        $cd = New-Object System.Windows.Controls.ColumnDefinition; $cd.Width = $w; $grid.ColumnDefinitions.Add($cd)
    }
    $row = 0
    $addRow = {
        param($cells, $brushes, [string]$weight)
        $rd = New-Object System.Windows.Controls.RowDefinition; $rd.Height = 'Auto'; $grid.RowDefinitions.Add($rd)
        for ($i = 0; $i -lt 4; $i++) {
            $t = New-L3Text $cells[$i] $brushes[$i] 13 $weight
            $t.Margin = '0,3,0,3'
            [System.Windows.Controls.Grid]::SetRow($t, $row); [System.Windows.Controls.Grid]::SetColumn($t, $i)
            [void]$grid.Children.Add($t)
        }
    }
    $bT = '-'; $aT = '-'
    if ($before) { $bT = $before.Time }
    if ($after) { $aT = $after.Time }
    & $addRow @('METRIC', "BEFORE", "AFTER", 'CHANGE') @($C.Dim, $C.Dim, $C.Dim, $C.Dim) 'Bold'; $row++
    & $addRow @('', $bT, $aT, '') @($C.Gray, $C.Gray, $C.Gray, $C.Gray) 'Normal'; $row++
    foreach ($mt in $Metrics) {
        $k = $mt[0]; $unit = $mt[2]
        $bv = $null; $av = $null
        if ($before) { $bv = $before.Metrics.$k }
        if ($after) { $av = $after.Metrics.$k }
        $bs = '-'; $as = '-'
        if ($null -ne $bv) { $bs = "$bv $unit" }
        if ($null -ne $av) { $as = "$av $unit" }
        $chg = ''; $cb = $C.Gray
        if ($null -ne $bv -and $null -ne $av) {
            $diff = [double]$av - [double]$bv
            if ([double]$bv -ne 0) { $pct = [math]::Round($diff / [double]$bv * 100, 1); $chg = ('{0:+0.##;-0.##;0} {1} ({2:+0.#;-0.#;0}%)' -f $diff, $unit, $pct) }
            else { $chg = ('{0:+0.##;-0.##;0} {1}' -f $diff, $unit) }
            if ($diff -lt 0) { $cb = $C.Green } elseif ($diff -gt 0) { $cb = $C.Red }
        }
        & $addRow @($mt[1], $bs, $as, $chg) @($C.Text, $C.Text, $C.Text, $cb) 'Normal'; $row++
    }
    [void]$Page.Children.Add($grid)
    $note = New-L3Text 'Lower is better for every line (green = improved). Measured at idle: close games and browsers for a fair result.' $C.Gray 11.5
    $note.Margin = '0,8,0,14'
    [void]$Page.Children.Add($note)

    # task manager screenshots
    $shots = New-Object System.Windows.Controls.Grid
    foreach ($i in 0, 1) { $cd = New-Object System.Windows.Controls.ColumnDefinition; $cd.Width = '*'; $shots.ColumnDefinitions.Add($cd) }
    $i = 0
    foreach ($snap in @(@('BEFORE', $before), @('AFTER', $after))) {
        $sp = New-Object System.Windows.Controls.StackPanel
        $sp.Margin = '0,0,10,0'
        [void]$sp.Children.Add((New-L3Text ("TASK MANAGER // " + $snap[0]) $C.Dim 12 'Bold'))
        $img = $null
        if ($snap[1]) { $img = Get-L3Image $snap[1].Screenshot }
        if ($img) {
            $ic = New-Object System.Windows.Controls.Image
            $ic.Source = $img; $ic.MaxHeight = 300; $ic.Stretch = 'Uniform'; $ic.Margin = '0,6,0,0'
            $ic.HorizontalAlignment = 'Left'; $ic.Cursor = 'Hand'
            $ic.Tag = $snap[1].Screenshot
            $ic.Add_MouseLeftButtonUp({ param($s, $e) Start-Process $s.Tag })
            [void]$sp.Children.Add($ic)
        } else {
            [void]$sp.Children.Add((New-L3Text '(no screenshot yet)' $C.Gray 12))
        }
        [System.Windows.Controls.Grid]::SetColumn($sp, $i); $i++
        [void]$shots.Children.Add($sp)
    }
    [void]$Page.Children.Add($shots)
}

# ------------------------------------------------------------------ undo everything
function Invoke-L3UndoAllUI {
    $n = (Get-L3Backup).Count
    if (-not $n) { [System.Windows.MessageBox]::Show('lagk3u has not changed anything on this PC (or it was all undone already).', 'lagk3u optimizer') | Out-Null; return }
    $msg = "Put back the original Windows values for ALL $n change(s) lagk3u made on this PC?`n`n(Startup apps you switched off and apps removed in DEBLOAT are not included: switch them back in STARTUP, reinstall from the Store links in DEBLOAT.)"
    if ([System.Windows.MessageBox]::Show($msg, 'lagk3u optimizer', 'YesNo', 'Warning') -ne 'Yes') { return }
    Write-L3Log "> UNDO EVERYTHING ($n)"
    $done = Undo-L3All
    Write-L3Log "  $done change(s) reverted. Restart Windows to finish."
    Show-L3Page $script:CurrentPage
}

# ------------------------------------------------------------------ EASY home
function Set-L3Mode([string]$mode) {
    $script:Mode = $mode
    Set-L3Setting 'Mode' $mode
    if ($mode -eq 'easy') { $SideCol.Width = 0; $LogRow.Height = 86; $BtnMode.Content = (T 'ADVANCED  >'); Show-L3Page 'home' }
    else { $SideCol.Width = 230; $LogRow.Height = 132; $BtnMode.Content = (T '<  EASY MODE'); if (-not $script:CurrentPage -or $script:CurrentPage -eq 'home') { Show-L3Page 'system' } }
}
$BtnMode.Add_Click({ if ($script:Mode -eq 'easy') { Set-L3Mode 'advanced' } else { Set-L3Mode 'easy' } })

function Get-L3ScoreBrush([int]$v) { if ($v -ge 80) { $C.Accent } elseif ($v -ge 55) { $C.Amber } else { $C.Red } }

# ring arc from 12 o'clock, clockwise, $v = 0..100
function Set-L3Ring([double]$v) {
    $r = 92; $cx = 105; $cy = 105
    $a = [math]::Min(359.99, [math]::Max(0.01, $v / 100 * 360)) * [math]::PI / 180
    $fig = New-Object System.Windows.Media.PathFigure
    $fig.StartPoint = New-Object System.Windows.Point($cx, ($cy - $r))
    $end = New-Object System.Windows.Point(($cx + $r * [math]::Sin($a)), ($cy - $r * [math]::Cos($a)))
    $seg = New-Object System.Windows.Media.ArcSegment($end, (New-Object System.Windows.Size($r, $r)), 0, ($a -gt [math]::PI), 'Clockwise', $true)
    $fig.Segments.Add($seg)
    $geo = New-Object System.Windows.Media.PathGeometry; $geo.Figures.Add($fig)
    $script:RingArc.Data = $geo
    $br = Get-L3ScoreBrush ([int]$v)
    $script:RingArc.Stroke = $br; $script:RingNum.Text = [string][int]$v
    $script:RingGlow.Color = $br.Color
}

$ringTimer = New-Object System.Windows.Threading.DispatcherTimer
$ringTimer.Interval = [TimeSpan]::FromMilliseconds(16)
$ringTimer.Add_Tick({
    $script:RingVal += [math]::Max(0.4, ($script:RingTarget - $script:RingVal) * 0.08)
    if ($script:RingVal -ge $script:RingTarget) { $script:RingVal = $script:RingTarget; $ringTimer.Stop() }
    Set-L3Ring $script:RingVal
})

function New-L3BigCard([string]$title, [string]$sub, $brush, [scriptblock]$onClick, $tag) {
    $b = New-Object System.Windows.Controls.Border
    $b.Background = $C.Card; $b.BorderThickness = 0; $b.CornerRadius = 14
    $b.Padding = '18,16'; $b.Margin = '6'; $b.Cursor = 'Hand'; $b.Tag = $tag
    $sp = New-Object System.Windows.Controls.StackPanel
    $bar = New-Object System.Windows.Controls.Border; $bar.Width = 28; $bar.Height = 4; $bar.CornerRadius = 2; $bar.Background = $brush; $bar.Margin = '0,0,0,10'
    [void]$sp.Children.Add($bar)
    $t = New-L3Text $title $C.White 18 'SemiBold'; $t.HorizontalAlignment = 'Center'; [void]$sp.Children.Add($t)
    $s = New-L3Text $sub $C.Text 12; $s.HorizontalAlignment = 'Center'; $s.TextAlignment = 'Center'; $s.Margin = '0,4,0,0'; [void]$sp.Children.Add($s)
    # filled in when the health scan finishes: what this preset would change here + its warnings
    $info = New-L3Text '...' $C.Gray 11.5; $info.HorizontalAlignment = 'Center'; $info.TextAlignment = 'Center'; $info.Margin = '0,8,0,0'
    [void]$sp.Children.Add($info)
    if (-not $script:CardInfo) { $script:CardInfo = @{} }
    $script:CardInfo[$tag] = @{ Text = $info; Card = $b }
    $b.Child = $sp
    $b.Add_MouseEnter({ param($s, $e) $s.Background = $C.Line })
    $b.Add_MouseLeave({ param($s, $e) $s.Background = $C.Card })
    $b.Add_MouseLeftButtonUp($onClick)
    $b
}

function Build-Home {
    $PageTitle.Text = ''; $PageSub.Text = ''
    $top = New-Object System.Windows.Controls.Grid
    $top.Margin = '10,0,10,6'
    $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = 'Auto'
    $c2 = New-Object System.Windows.Controls.ColumnDefinition; $c2.Width = '*'
    $top.ColumnDefinitions.Add($c1); $top.ColumnDefinitions.Add($c2)

    # --- score ring
    $ringBox = New-Object System.Windows.Controls.StackPanel
    $cv = New-Object System.Windows.Controls.Grid; $cv.Width = 210; $cv.Height = 210
    $bg = New-Object System.Windows.Shapes.Ellipse; $bg.Width = 184; $bg.Height = 184; $bg.StrokeThickness = 14; $bg.Stroke = $C.Line
    [void]$cv.Children.Add($bg)
    $script:RingArc = New-Object System.Windows.Shapes.Path
    $script:RingArc.StrokeThickness = 14; $script:RingArc.StrokeStartLineCap = 'Round'; $script:RingArc.StrokeEndLineCap = 'Round'
    $script:RingGlow = New-Object System.Windows.Media.Effects.DropShadowEffect
    $script:RingGlow.BlurRadius = 18; $script:RingGlow.ShadowDepth = 0; $script:RingGlow.Opacity = 0.35
    $script:RingArc.Effect = $script:RingGlow
    [void]$cv.Children.Add($script:RingArc)
    $mid = New-Object System.Windows.Controls.StackPanel; $mid.VerticalAlignment = 'Center'; $mid.HorizontalAlignment = 'Center'
    $script:RingNum = New-L3Text '--' $C.White 56 'SemiBold'; $script:RingNum.HorizontalAlignment = 'Center'
    $of = New-L3Text '/ 100' $C.Gray 13; $of.HorizontalAlignment = 'Center'
    [void]$mid.Children.Add($script:RingNum); [void]$mid.Children.Add($of)
    [void]$cv.Children.Add($mid)
    [void]$ringBox.Children.Add($cv)
    $lbl = New-L3Text 'PC HEALTH SCORE' $C.Dim 13 'SemiBold'; $lbl.Text = Format-L3Caps $lbl.Text; $lbl.HorizontalAlignment = 'Center'; [void]$ringBox.Children.Add($lbl)
    [void]$top.Children.Add($ringBox)

    # --- live stats
    $stats = New-Object System.Windows.Controls.StackPanel; $stats.VerticalAlignment = 'Center'; $stats.Margin = '36,0,0,0'
    $script:HomeStat = New-L3Text "CPU  --`nGPU  --`nRAM  --" $C.Text 20; $script:HomeStat.LineHeight = 34
    $script:HomeInfo = New-L3Text 'scanning your PC...' $C.Gray 13; $script:HomeInfo.Margin = '0,10,0,0'
    $script:HomeFix = New-Object System.Windows.Controls.StackPanel
    [void]$stats.Children.Add($script:HomeStat); [void]$stats.Children.Add($script:HomeInfo); [void]$stats.Children.Add($script:HomeFix)
    [System.Windows.Controls.Grid]::SetColumn($stats, 1); [void]$top.Children.Add($stats)
    [void]$Page.Children.Add($top)

    # --- the big button
    $opt = New-Object System.Windows.Controls.Border
    $opt.Height = 60; $opt.Margin = '16,10,16,8'; $opt.CornerRadius = 16; $opt.Cursor = 'Hand'
    $opt.Background = $C.Accent; $opt.MaxWidth = 520
    $glow = New-Object System.Windows.Media.Effects.DropShadowEffect
    $glow.Color = $C.Accent.Color; $glow.ShadowDepth = 0; $glow.BlurRadius = 26; $glow.Opacity = 0.45
    $opt.Effect = $glow
    $ot = New-L3Text '>>  OPTIMIZE  <<' $C.White 22 'SemiBold'; $ot.Text = Format-L3Caps $ot.Text; $ot.HorizontalAlignment = 'Center'; $ot.VerticalAlignment = 'Center'
    $opt.Child = $ot
    $opt.Add_MouseEnter({ param($s, $e) $s.Opacity = 0.88 })
    $opt.Add_MouseLeave({ param($s, $e) $s.Opacity = 1 })
    $opt.Add_MouseLeftButtonUp({ if ($IsAdmin) { Invoke-L3Preset 'gaming'; $script:HealthBusy = $false; Show-L3Page 'home' } })
    [void]$Page.Children.Add($opt)
    $hint = New-L3Text 'One click = the recommended GAMING set. You see the list first, and everything can be undone.' $C.Gray 12
    $hint.HorizontalAlignment = 'Center'; [void]$Page.Children.Add($hint)

    # --- the three presets in plain words
    $row = New-Object System.Windows.Controls.Primitives.UniformGrid; $row.Columns = 3; $row.Margin = '10,14,10,0'
    $pick = { param($s, $e) if ($IsAdmin) { Invoke-L3Preset $s.Tag; Show-L3Page 'home' } }
    [void]$row.Children.Add((New-L3BigCard 'SAFE' 'For everyone.' $C.Sky $pick 'safe'))
    [void]$row.Children.Add((New-L3BigCard 'GAMING' 'For gamers: lower latency, more FPS.' $C.Amber $pick 'gaming'))
    [void]$row.Children.Add((New-L3BigCard 'EXTREME' 'For experts: maximum, with trade-offs.' $C.Red $pick 'extreme'))
    [void]$Page.Children.Add($row)

    $script:HomeFoot = New-L3Text '' $C.Dim 12.5 'Bold'; $script:HomeFoot.HorizontalAlignment = 'Center'; $script:HomeFoot.Margin = '0,14,0,0'
    [void]$Page.Children.Add($script:HomeFoot)
    $btns = New-Object System.Windows.Controls.WrapPanel; $btns.HorizontalAlignment = 'Center'; $btns.Margin = '0,10,0,0'
    $drv = New-L3Button '[ CHECK DRIVER UPDATES ]' { Start-L3DriverCheck }; $drv.IsEnabled = $IsAdmin
    [void]$btns.Children.Add($drv)
    [void]$btns.Children.Add((New-L3Button '[ SEE EVERYTHING  -  ADVANCED MODE ]' { Set-L3Mode 'advanced' }))
    $ua = New-L3Button '[ UNDO EVERYTHING ]' { Invoke-L3UndoAllUI }; $ua.IsEnabled = $IsAdmin; $ua.Background = $C.Line; $ua.BorderBrush = $C.Line; $ua.Foreground = $C.Red
    [void]$btns.Children.Add($ua)
    [void]$Page.Children.Add($btns)
    $script:DrvPanel = New-Object System.Windows.Controls.StackPanel; $script:DrvPanel.Margin = '16,12,16,0'
    [void]$Page.Children.Add($script:DrvPanel)
    if ($script:DrvResult) { Show-L3DriverResult $script:DrvResult }

    Set-L3Ring 0.01; $script:RingNum.Text = '--'
    $monTimer.Start()
    Start-L3Async 'param($r) . (Join-Path $r "core\Health.ps1"); Get-L3Health $r' @($Root) {
        param($res, $err)
        $h = @($res)[0]
        if (-not $h -or $script:CurrentPage -ne 'home') { if ($err) { Write-L3Log "  health error: $err" }; return }
        $script:RingVal = 0; $script:RingTarget = $h.Score; $ringTimer.Start()
        $script:HomeRam = "RAM  $($h.RamUsed) / $($h.RamTotal) GB"
        $script:HomeInfo.Text = T $(if ($h.Missing.Count) { "$($h.Missing.Count) recommended tweak(s) not applied yet." } else { 'All recommended tweaks are applied.' })
        $w = if ($h.Warnings.Count) { "   !  " + ($h.Warnings -join '  |  ') } else { '' }
        $script:HomeFoot.Text = (T "+ $($h.Applied) of $($h.Total) optimizations active") + $(if ($h.Warnings.Count) { "   !  " + (($h.Warnings | ForEach-Object { T $_ }) -join '  |  ') } else { '' })
        $script:HomeFoot.Foreground = if ($h.Warnings.Count) { $C.Amber } else { $C.Dim }
        if ($h.Reverted.Count -and $script:HomeFix) {
            $rv = New-L3Text ("! {0} of your tweaks were undone by Windows or an app: {1}" -f $h.Reverted.Count, ($h.Reverted -join ', ')) $C.Amber 12.5 'Bold'
            $rv.Margin = '0,8,0,4'; [void]$script:HomeFix.Children.Add($rv)
            $fb = New-L3Button '[ RE-APPLY THEM ]' { Write-L3Log '> re-applying tweaks that were undone'; [void](Invoke-L3Guard); Show-L3Page 'home' }
            $fb.HorizontalAlignment = 'Left'; $fb.IsEnabled = $IsAdmin; [void]$script:HomeFix.Children.Add($fb)
        }

        foreach ($lv in 'safe', 'gaming', 'extreme') {
            $ci = $script:CardInfo[$lv]; $p = $h.Presets[$lv]
            if (-not $ci -or -not $p) { continue }
            if ($p.Count -eq 0) { $ci.Text.Text = (T 'Already applied on this PC'); $ci.Text.Foreground = $C.Green; continue }
            $lines = @((T "$($p.Count) change(s) on this PC"))
            $warns = @($p.Warn)
            if (-not $warns.Count) { $lines += (T '+ no side effects') }
            else {
                $lines += @($warns | Select-Object -First 3 | ForEach-Object { '! ' + (T $_.Short) })
                if ($warns.Count -gt 3) { $lines += (T "+$($warns.Count - 3) more (hover)") }
            }
            $ci.Text.Text = $lines -join "`n"
            $ci.Text.Foreground = if ($warns.Count) { $C.Amber } else { $C.Green }
            # full explanation on hover
            $tip = if ($warns.Count) { (T "Before you apply $($lv.ToUpper()):") + "`n`n" + (($warns | ForEach-Object { "! $(T $_.Name)`n   $(T $_.Full)" }) -join "`n`n") } else { T "$($lv.ToUpper()): $($p.Count) change(s), no side effects." }
            $tt = New-Object System.Windows.Controls.ToolTip
            $tb = New-Object System.Windows.Controls.TextBlock
            $tb.Text = $tip; $tb.TextWrapping = 'Wrap'; $tb.MaxWidth = 480; $tb.Foreground = $C.Text; $tb.FontFamily = 'Segoe UI'; $tb.FontSize = 12.5
            $tt.Content = $tb; $tt.Background = New-L3Brush '#F21A1A1E'; $tt.BorderBrush = $C.Line; $tt.Padding = '12,10'
            $ci.Card.ToolTip = $tt
            [System.Windows.Controls.ToolTipService]::SetShowDuration($ci.Card, 60000)
        }
    }
}

# ------------------------------------------------------------------ driver updates (EASY home)
$script:DlState = [hashtable]::Synchronized(@{ Msg = '' })
$dlTimer = New-Object System.Windows.Threading.DispatcherTimer
$dlTimer.Interval = [TimeSpan]::FromMilliseconds(500)
$dlTimer.Add_Tick({ if ($script:DrvStatus -and $script:DlState.Msg) { $script:DrvStatus.Text = $script:DlState.Msg } })

function Add-L3DrvLine([string]$text, $brush, [double]$size = 13, [string]$weight = 'Normal') {
    $t = New-L3Text $text $brush $size $weight; $t.Margin = '0,2,0,2'
    [void]$script:DrvPanel.Children.Add($t); $t
}

function Start-L3DriverCheck {
    $script:DrvResult = $null
    $script:DrvPanel.Children.Clear()
    [void](Add-L3DrvLine '## DRIVER UPDATES  -  checking nvidia.com and Windows Update (10-60 s)...' $C.Green 14 'Bold')
    $PageScroll.ScrollToBottom()
    Write-L3Log '> checking for driver updates...'
    Start-L3Async 'param($r) . (Join-Path $r "core\Drivers.ps1"); Find-L3DriverUpdates $r' @($Root) {
        param($res, $err)
        if ($err) { Write-L3Log "  driver check error: $err" }
        $script:DrvResult = @($res)[0]
        if ($script:CurrentPage -eq 'home' -and $script:DrvResult) { Show-L3DriverResult $script:DrvResult; $PageScroll.ScrollToBottom() }
    }
}

function Show-L3DriverResult($d) {
    $script:DrvPanel.Children.Clear()
    [void](Add-L3DrvLine '## DRIVER UPDATES' $C.Green 14 'Bold')
    $script:DrvStatus = Add-L3DrvLine '' $C.Dim 12

    # NVIDIA
    $n = $d.Nvidia
    if ($n -and $n.Latest) {
        if ($n.UpToDate) { [void](Add-L3DrvLine "[ OK ]  $($n.Gpu): driver $($n.Installed) is the latest ($($n.Released))" $C.Green) }
        else {
            [void](Add-L3DrvLine "[ !! ]  $($n.Gpu): $($n.Installed) installed, NEW $($n.Latest) available ($($n.Released))" $C.Amber 13 'Bold')
            $b = New-L3Button "[ UPDATE NVIDIA DRIVER $($n.Latest) (official, signature checked) ]" {
                param($s, $e)
                $s.IsEnabled = $false
                Write-L3Log "> NVIDIA driver $($s.Tag.Latest): downloading from nvidia.com..."
                $dlTimer.Start()
                Start-L3Async 'param($r, $u, $st) . (Join-Path $r "core\Drivers.ps1"); Install-L3NvidiaDriver $u $st' @($Root, $s.Tag.Url, $script:DlState) {
                    param($res, $err)
                    $dlTimer.Stop()
                    if ($err) { Write-L3Log "  NVIDIA update error: $err"; if ($script:DrvStatus) { $script:DrvStatus.Text = "NVIDIA: $err" } }
                    foreach ($l in @($res)) { Write-L3Log $l }
                }
            }
            $b.Tag = $n; $b.HorizontalAlignment = 'Left'; $b.Margin = '0,4,0,8'
            [void]$script:DrvPanel.Children.Add($b)
        }
    } elseif ($n) { [void](Add-L3DrvLine "[ -- ]  $($n.Gpu): installed $($n.Installed). $($n.Note)" $C.Gray) }

    # Windows Update drivers
    if ($d.WUError) { [void](Add-L3DrvLine "[ -- ]  $($d.WUError)" $C.Amber) }
    elseif (-not $d.WU.Count) { [void](Add-L3DrvLine '[ OK ]  Windows Update: no driver updates for this PC.' $C.Green) }
    else {
        [void](Add-L3DrvLine "Windows Update has $($d.WU.Count) driver update(s) for this PC:" $C.Text 13 'Bold')
        $script:WUChecks = New-Object System.Collections.ArrayList
        foreach ($u in $d.WU) {
            $cb = New-Object System.Windows.Controls.CheckBox
            $cb.Content = "$($u.Title)   ($($u.Class), $($u.Date), $($u.SizeMB) MB)"
            $cb.Foreground = $(if ($u.Firmware) { $C.Amber } else { $C.Text }); $cb.Margin = '0,3,0,0'
            $cb.IsChecked = (-not $u.Firmware -and -not $u.Network); $cb.Tag = $u.Id
            [void]$script:WUChecks.Add($cb); [void]$script:DrvPanel.Children.Add($cb)
            if ($u.Firmware) { [void](Add-L3DrvLine '      ! FIRMWARE / BIOS update: only with the charger plugged in, never turn the PC off during it. Not selected by default.' $C.Amber 11.5) }
            elseif ($u.Network) { [void](Add-L3DrvLine '      Network driver: not selected by default. If your internet works, leave it.' $C.Amber 11.5) }
        }
        $ib = New-L3Button '[ INSTALL SELECTED DRIVERS ]' {
            param($s, $e)
            $ids = @($script:WUChecks | Where-Object IsChecked | ForEach-Object Tag)
            if (-not $ids.Count) { return }
            if ([System.Windows.MessageBox]::Show("Install $($ids.Count) driver(s) from Windows Update?`nThey come from the hardware makers, signed by Microsoft. A restart may be needed.", 'lagk3u optimizer', 'YesNo', 'Question') -ne 'Yes') { return }
            $s.IsEnabled = $false
            Write-L3Log "> installing $($ids.Count) driver(s) from Windows Update..."
            $dlTimer.Start()
            Start-L3Async 'param($r, $i, $st) . (Join-Path $r "core\Drivers.ps1"); Install-L3WUDrivers $i $st' @($Root, $ids, $script:DlState) {
                param($res, $err)
                $dlTimer.Stop()
                if ($err) { Write-L3Log "  driver install error: $err" }
                foreach ($l in @($res)) { Write-L3Log $l }
                if ($script:DrvStatus) { $script:DrvStatus.Text = 'Driver install finished - see the log.' }
            }
        }
        $ib.HorizontalAlignment = 'Left'; $ib.Margin = '0,8,0,0'
        [void]$script:DrvPanel.Children.Add($ib)
    }
    foreach ($note in $d.Notes) { [void](Add-L3DrvLine "[ -- ]  $note" $C.Gray 12) }
}

# ------------------------------------------------------------------ live monitor
$monTimer = New-Object System.Windows.Threading.DispatcherTimer
$monTimer.Interval = [TimeSpan]::FromSeconds(2)
$monTimer.Add_Tick({
    if ($script:CurrentPage -notin 'dashboard', 'home') { $monTimer.Stop(); return }
    if ($script:MonBusy -or $script:SnapBusy) { return }      # never measure while a snapshot runs
    $script:MonBusy = $true
    Start-L3Async 'param($r) . (Join-Path $r "core\Monitor.ps1"); Get-L3Sensors' @($Root) {
        param($res, $err)
        $script:MonBusy = $false
        $m = @($res)[0]
        if ($m -and $script:CurrentPage -eq 'home' -and $script:HomeStat) {
            $cpu = if ($null -ne $m.CpuTemp) { "CPU  $($m.CpuTemp) C" } else { 'CPU  --' }
            $gpu = if ($m.GpuName) { "GPU  $($m.GpuTemp) C   $($m.GpuUtil)% load" } else { 'GPU  --' }
            $ram = if ($script:HomeRam) { $script:HomeRam } else { 'RAM  --' }
            $script:HomeStat.Text = "$cpu`n$gpu`n$ram"
            return
        }
        if (-not $m -or -not $script:LiveText) { return }
        $parts = @()
        if ($null -ne $m.CpuTemp) { $parts += "CPU $($m.CpuTemp) C" }
        if ($m.CpuMax -and $m.CpuLimit) { $parts += ("CPU speed limit {0}%" -f [math]::Min(100, [math]::Round($m.CpuLimit / $m.CpuMax * 100))) }
        if ($m.GpuName) {
            $parts += "GPU $($m.GpuTemp) C"; $parts += "GPU $($m.GpuClock)/$($m.GpuClockMax) MHz"; $parts += "GPU load $($m.GpuUtil)%"; $parts += "GPU power $($m.GpuPower) W"
        }
        $script:LiveText.Text = if ($parts) { $parts -join '    ' } else { 'no readable sensors on this PC' }
        $w = @($m.Warnings)
        if ($m.GpuReasons.Count) { $w += 'GPU limited by: ' + ($m.GpuReasons -join ', ') }
        $script:LiveWarn.Text = if ($w) { '! ' + ($w -join "`n! ") } else { '' }
    }
})

# ------------------------------------------------------------------ startup page
function Build-Startup {
    $items = @(Get-L3StartupItems | Sort-Object Name)
    if (-not $items.Count) { [void]$Page.Children.Add((New-L3Text 'Nothing starts with Windows. Clean!' $C.Green 13 'Bold')); return }
    $on = @($items | Where-Object Enabled).Count
    $t = New-L3Text "$($items.Count) startup entries, $on enabled. Fewer = faster boot and less running in the background." $C.Text 13; $t.Margin = '0,0,0,10'
    [void]$Page.Children.Add($t)
    foreach ($it in $items) {
        $card = New-Object System.Windows.Controls.Border
        $card.Background = $C.Card; $card.BorderThickness = 0; $card.CornerRadius = 14
        $card.Padding = '14,8'; $card.Margin = '0,0,0,6'
        $g = New-Object System.Windows.Controls.Grid
        $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = '*'
        $c2 = New-Object System.Windows.Controls.ColumnDefinition; $c2.Width = 'Auto'
        $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2)
        $left = New-Object System.Windows.Controls.StackPanel
        [void]$left.Children.Add((New-L3Text $it.Name $(if ($it.Enabled) { $C.Green } else { $C.Gray }) 14 'Bold'))
        $cmd = New-L3Text "$($it.Command)" $C.Gray 11; $cmd.TextTrimming = 'CharacterEllipsis'; $cmd.TextWrapping = 'NoWrap'
        [void]$left.Children.Add($cmd)
        [void]$left.Children.Add((New-L3Text $it.Where $C.Dim 11))
        [void]$g.Children.Add($left)
        $cb = New-Object System.Windows.Controls.CheckBox
        $cb.Style = $win.Resources['L3Switch']; $cb.IsChecked = $it.Enabled; $cb.Tag = $it; $cb.IsEnabled = $IsAdmin
        $cb.VerticalAlignment = 'Center'; $cb.Margin = '16,0,0,0'
        $cb.Add_Click({ param($s, $e)
            Write-L3Log ("> startup: {0} -> {1}" -f $s.Tag.Name, $(if ($s.IsChecked) { 'ON' } else { 'OFF' }))
            Set-L3StartupItem $s.Tag ([bool]$s.IsChecked)
            Show-L3Page 'startup'
        })
        [System.Windows.Controls.Grid]::SetColumn($cb, 1); [void]$g.Children.Add($cb)
        $card.Child = $g
        [void]$Page.Children.Add($card)
    }
}

# ------------------------------------------------------------------ deep clean page
function Start-L3CleanScan {
    $script:CleanScan = 'scanning'
    Write-L3Log '> scanning for junk...'
    Start-L3Async 'param($r) . (Join-Path $r "core\Clean.ps1"); Measure-L3Clean' @($Root) {
        param($res, $err)
        if ($err) { Write-L3Log "  scan error: $err"; $script:CleanScan = $null }
        else { $script:CleanScan = @($res); Write-L3Log ("  found {0:N2} GB" -f ((@($res) | Measure-Object Bytes -Sum).Sum / 1GB)) }
        if ($script:CurrentPage -eq 'clean') { Show-L3Page 'clean' }
    }
}

function Build-Clean {
    $free = (Get-PSDrive ($env:SystemDrive.TrimEnd(':'))).Free
    $PageSub.Text = ("{0} has {1:N1} GB free.  Never touched: your files, game saves, browser passwords/cookies/history, GPU shader caches (deleting them causes stutter)." -f $env:SystemDrive, ($free / 1GB))
    if ($null -eq $script:CleanScan) { Start-L3CleanScan }
    if ($script:CleanScan -eq 'scanning') { [void]$Page.Children.Add((New-L3Text '[ SCANNING... ]' $C.Dim 14 'Bold')); return }

    $script:CleanChecks = New-Object System.Collections.ArrayList
    foreach ($it in $script:CleanScan) {
        $row = New-Object System.Windows.Controls.StackPanel; $row.Margin = '0,3,0,3'
        $cb = New-Object System.Windows.Controls.CheckBox
        $cb.Content = ("{0,-52} {1,10}" -f $it.Name, $(if ($it.Bytes -ge 1GB) { '{0:N2} GB' -f ($it.Bytes / 1GB) } else { '{0:N0} MB' -f ($it.Bytes / 1MB) }))
        $cb.FontFamily = 'Consolas'; $cb.Foreground = $(if ($it.Bytes -gt 0) { $C.Text } else { $C.Gray })
        $cb.IsChecked = ($it.Default -and $it.Bytes -gt 0); $cb.Tag = $it.Key; $cb.IsEnabled = ($it.Bytes -gt 0)
        [void]$script:CleanChecks.Add($cb); [void]$row.Children.Add($cb)
        if ($it.Warn -and $it.Bytes -gt 0) { $w = New-L3Text ('     ! ' + $it.Warn) $C.Amber 11.5; [void]$row.Children.Add($w) }
        [void]$Page.Children.Add($row)
    }
    $total = ($script:CleanScan | Where-Object { $_.Default } | Measure-Object Bytes -Sum).Sum
    $t = New-L3Text ("Recommended clean: {0:N2} GB" -f ($total / 1GB)) $C.Green 14 'Bold'; $t.Margin = '0,10,0,8'
    [void]$Page.Children.Add($t)

    $bar = New-Object System.Windows.Controls.WrapPanel
    $go = New-L3Button '[ CLEAN SELECTED ]' {
        $keys = @($script:CleanChecks | Where-Object IsChecked | ForEach-Object Tag)
        if (-not $keys.Count) { return }
        if ($keys -contains 'recycle' -or $keys -contains 'winold') {
            if ([System.Windows.MessageBox]::Show('Recycle Bin / Windows.old are selected: they are deleted for good. Continue?', 'lagk3u optimizer', 'YesNo', 'Warning') -ne 'Yes') { return }
        }
        $script:CleanScan = 'scanning'; Show-L3Page 'clean'
        Write-L3Log "> deep clean: $($keys -join ', ')"
        Start-L3Async 'param($r, $k) . (Join-Path $r "core\Clean.ps1"); Invoke-L3Clean $k' @($Root, $keys) {
            param($res, $err)
            if ($err) { Write-L3Log "  clean error: $err" }
            foreach ($l in $res) { Write-L3Log $l }
            $script:CleanScan = $null
            if ($script:CurrentPage -eq 'clean') { Show-L3Page 'clean' }
        }
    }
    $go.IsEnabled = $IsAdmin
    $dism = New-L3Button '[ + WINDOWS COMPONENT CLEANUP (5-15 min) ]' {
        Write-L3Log '> component store cleanup (DISM) started, this takes a few minutes...'
        Start-L3Async 'param($r) . (Join-Path $r "core\Clean.ps1"); Invoke-L3ComponentCleanup' @($Root) {
            param($res, $err) if ($err) { Write-L3Log "  error: $err" } else { foreach ($l in $res) { Write-L3Log $l } }
        }
    }
    $dism.IsEnabled = $IsAdmin
    $rescan = New-L3Button '[ RESCAN ]' { $script:CleanScan = $null; Show-L3Page 'clean' }
    [void]$bar.Children.Add($go); [void]$bar.Children.Add($dism); [void]$bar.Children.Add($rescan)
    [void]$Page.Children.Add($bar)
    $n = New-L3Text 'Component cleanup removes old copies of updated Windows files (often 1-5 GB). Not included above because it takes minutes.' $C.Gray 11.5; $n.Margin = '0,8,0,0'
    [void]$Page.Children.Add($n)
}

# ------------------------------------------------------------------ search
# Finds tweaks, repairs and tabs in English and in Greek, whatever the app language is.
# Capitals and accents do not matter; with several words, all of them must match.
function ConvertTo-L3SearchKey([string]$s) {
    if (-not $s) { return '' }
    $d = $s.Normalize([Text.NormalizationForm]::FormD) -replace '[\p{Mn}\p{Pd}]', ''      # accents and hyphens: "wifi" also finds "Wi-Fi"
    $d.ToLowerInvariant().Replace([char]0x03C2, [char]0x03C3)      # final sigma = sigma
}
function Get-L3SearchText([string]$s) {
    if (-not $s) { return '' }
    $el = if ($script:L3Dict.ContainsKey($s)) { $script:L3Dict[$s] } else { '' }
    ConvertTo-L3SearchKey "$s $el"
}
function Get-L3SearchScore([string]$Name, [string]$More, [string[]]$Words) {
    # 2 = every word is in the name, 1 = found with the description, 0 = no match
    $inName = $true
    foreach ($w in $Words) {
        if ($Name.Contains($w)) { continue }
        $inName = $false
        if (-not $More.Contains($w)) { return 0 }
    }
    if ($inName) { 2 } else { 1 }
}
function Find-L3Search([string]$Query) {
    $words = @((ConvertTo-L3SearchKey $Query) -split '\s+' | Where-Object { $_ })
    if (-not $words.Count) { return @{ Pages = @(); Tweaks = @(); Repairs = @() } }
    $noAdapter = @(foreach ($a in 'wifi', 'ethernet') { if (-not (Get-L3Adapter $a)) { $a } })
    $pagesHit = @($Pages.Keys | Where-Object { (Get-L3SearchScore (Get-L3SearchText $NavLabel[$_]) '' $words) -eq 2 })
    $scored = foreach ($t in $script:L3Tweaks) {
        if ($t.Retired -or ($t.Category -eq 'network' -and $t.Section -in $noAdapter)) { continue }
        $more = (Get-L3SearchText $t.Desc) + ' ' + (Get-L3SearchText $NavLabel[$t.Category]) + ' ' + (ConvertTo-L3SearchKey ($t.Changes -join ' '))
        $s = Get-L3SearchScore (Get-L3SearchText $t.Name) $more $words
        if ($s) { [pscustomobject]@{ Score = $s; T = $t } }
    }
    $tweaks = @($scored | Where-Object Score -eq 2 | ForEach-Object T) + @($scored | Where-Object Score -eq 1 | ForEach-Object T)
    $repairs = @($script:L3Repairs | Where-Object { Get-L3SearchScore (Get-L3SearchText $_.Name) (Get-L3SearchText $_.Desc) $words })
    @{ Pages = $pagesHit; Tweaks = $tweaks; Repairs = $repairs }
}
function Build-Search {
    $q = $SearchBox.Text.Trim()
    $r = Find-L3Search $q
    $n = $r.Pages.Count + $r.Tweaks.Count + $r.Repairs.Count
    if (-not $n) {
        $PageSub.Text = (T 'Nothing found for') + " `"$q`""
        [void]$Page.Children.Add((New-L3Text 'Try one word, for example: mouse, wifi, telemetry.' $C.Gray 13))
        return
    }
    $PageSub.Text = "$n " + (T 'result(s) for') + " `"$q`""
    if ($r.Pages.Count -or $r.Repairs.Count) {
        $wp = New-Object System.Windows.Controls.WrapPanel; $wp.Margin = '0,0,0,8'
        $go = { param($s, $e) Show-L3Page $s.Tag }
        foreach ($k in $r.Pages) { $b = New-L3Button '' $go; $b.Content = (T 'Open') + ': ' + (T $NavLabel[$k]); $b.Tag = $k; [void]$wp.Children.Add($b) }
        foreach ($rp in $r.Repairs) {
            $b = New-L3Button '' $go; $b.Content = (T $NavLabel['repair']) + ': ' + (T $rp.Name); $b.Tag = 'repair'
            $b.Background = $C.Line; $b.BorderBrush = $C.Line; [void]$wp.Children.Add($b)
        }
        [void]$Page.Children.Add($wp)
    }
    Add-L3Tweaks $r.Tweaks
}
function Clear-L3SearchBox {      # empty the box without opening a page
    $searchTimer.Stop()
    if ($SearchBox.Text) { $script:SearchQuiet = $true; try { $SearchBox.Text = '' } finally { $script:SearchQuiet = $false } }
}
function Close-L3Search {
    $was = $script:CurrentPage
    Clear-L3SearchBox
    if ($was -eq 'search') { Show-L3Page $(if ($script:PageBeforeSearch) { $script:PageBeforeSearch } else { 'home' }) }
}
$searchTimer = New-Object System.Windows.Threading.DispatcherTimer      # search when typing pauses, not on every key
$searchTimer.Interval = [TimeSpan]::FromMilliseconds(250)
$searchTimer.Add_Tick({ $searchTimer.Stop(); if ($SearchBox.Text.Trim()) { Show-L3Page 'search' } else { Close-L3Search } })
$SearchBox.Add_TextChanged({
    $vis = if ($SearchBox.Text) { 'Visible', 'Collapsed' } else { 'Collapsed', 'Visible' }
    $BtnSearchClear.Visibility = $vis[0]; $SearchHint.Visibility = $vis[1]
    if (-not $script:SearchQuiet) { $searchTimer.Stop(); $searchTimer.Start() }
})
$BtnSearchClear.Add_Click({ Close-L3Search; [void]$SearchBox.Focus() })
$win.Add_PreviewKeyDown({
    param($s, $e)
    if ($e.Key -eq 'F' -and [System.Windows.Input.Keyboard]::Modifiers -eq 'Control') { [void]$SearchBox.Focus(); $SearchBox.SelectAll(); $e.Handled = $true }
    elseif ($e.Key -eq 'Escape' -and $SearchBox.IsKeyboardFocused) { Close-L3Search; $e.Handled = $true }
})

# ------------------------------------------------------------------ repair page
function Build-Repair {
    foreach ($r in $script:L3Repairs) {
        $card = New-Object System.Windows.Controls.Border
        $card.Background = $C.Card; $card.BorderThickness = 0
        $card.CornerRadius = 14; $card.Padding = '16,12'; $card.Margin = '0,0,0,10'
        $g = New-Object System.Windows.Controls.Grid
        $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = '*'
        $c2 = New-Object System.Windows.Controls.ColumnDefinition; $c2.Width = 'Auto'
        $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2)
        $left = New-Object System.Windows.Controls.StackPanel
        $hd = New-Object System.Windows.Controls.WrapPanel
        [void]$hd.Children.Add((New-L3Text $r.Name $C.Green 15 'Bold'))
        $tm = New-L3Text ("   [$($r.Time)]") $C.Dim 11 'Bold'; $tm.VerticalAlignment = 'Center'; [void]$hd.Children.Add($tm)
        [void]$left.Children.Add($hd)
        $d = New-L3Text $r.Desc $C.Text 12.5; $d.Margin = '0,4,0,0'; [void]$left.Children.Add($d)
        $rn = New-L3Text ('runs: ' + $r.Runs) $C.Gray 11.5; $rn.Margin = '0,4,0,0'; [void]$left.Children.Add($rn)
        [void]$g.Children.Add($left)
        $b = New-L3Button '[ RUN ]' {
            param($s, $e)
            $rp = $s.Tag
            if ($rp.Key -in 'net', 'explorer') {
                $q = if ($rp.Key -eq 'net') { 'Internet drops for a moment and Windows needs a restart afterwards. Continue?' } else { 'The taskbar and open folders will close and come back. Continue?' }
                if ([System.Windows.MessageBox]::Show($q, 'lagk3u optimizer', 'YesNo', 'Question') -ne 'Yes') { return }
            }
            $s.IsEnabled = $false; $s.Content = '[ RUNNING... ]'
            $script:RepairBtn = $s
            Write-L3Log "> repair: $($rp.Name) ($($rp.Time))"
            Start-L3Async $rp.Script @($Root) {
                param($res, $err)
                foreach ($l in @($res)) { if ("$l".Trim()) { Write-L3Log "  $l" } }
                if ($err) { Write-L3Log "  error: $err" }
                Write-L3Log '  repair finished.'
                if ($script:RepairBtn) { $script:RepairBtn.IsEnabled = $true; $script:RepairBtn.Content = '[ RUN ]' }
            }
        }
        $b.Tag = $r; $b.VerticalAlignment = 'Center'; $b.Margin = '16,0,0,0'; $b.IsEnabled = $IsAdmin
        [System.Windows.Controls.Grid]::SetColumn($b, 1); [void]$g.Children.Add($b)
        $card.Child = $g
        [void]$Page.Children.Add($card)
    }
}

# ------------------------------------------------------------------ updates page
function Build-Updates {
    $wu = Get-Service wuauserv -ErrorAction SilentlyContinue
    $state = if ($wu.StartType -eq 'Disabled') { 'Windows Update is TURNED OFF (TOGGLES tab). No security updates!' } else { "Windows Update service: $($wu.StartType), $($wu.Status)." }
    $s = New-L3Text $state $(if ($wu.StartType -eq 'Disabled') { $C.Red } else { $C.Green }) 13 'Bold'; $s.Margin = '0,0,0,10'
    [void]$Page.Children.Add($s)
    Build-TweakList 'updates'
    [void]$Page.Children.Add((New-L3Button '[ OPEN WINDOWS UPDATE ]' { Start-Process 'ms-settings:windowsupdate' }))
}

# ------------------------------------------------------------------ gaming page
function Build-Gaming {
    Add-L3Tweaks ($script:L3Tweaks | Where-Object { $_.Category -eq 'gaming' -and $_.Section -ne 'xbox' })
    Add-L3Section '## XBOX APP / GAME PASS' 'Game Pass players: keep "Xbox app: no background activity" OFF so games keep downloading in the background; the rest helps everyone. Laptops: LAPTOP > FIND MY GAMES also finds Game Pass games (C:\XboxGames) and puts them on the powerful GPU.' $C.Green
    Add-L3Tweaks ($script:L3Tweaks | Where-Object { $_.Category -eq 'gaming' -and $_.Section -eq 'xbox' })
    $b = New-L3Button '[ FIX XBOX APP / GAME PASS PROBLEMS ]' { Show-L3Page 'repair' }
    $b.HorizontalAlignment = 'Left'; [void]$Page.Children.Add($b)
}

# ------------------------------------------------------------------ debloat page
function Build-Debloat {
    $found = @(Get-L3BloatInstalled)
    $script:DebloatChecks = New-Object System.Collections.ArrayList
    if (-not $found.Count) {
        [void]$Page.Children.Add((New-L3Text 'Clean: none of the known pre-installed apps is on this PC.' $C.Green 13 'Bold'))
    } else {
        $t = New-L3Text "$($found.Count) pre-installed app(s) found. Tick what you want gone:" $C.Text 13; $t.Margin = '0,0,0,8'
        [void]$Page.Children.Add($t)
        foreach ($f in $found) {
            $cb = New-Object System.Windows.Controls.CheckBox
            $cb.Content = "$($f.Label)   ($($f.Name))"; $cb.Foreground = $C.Text; $cb.Margin = '0,3,0,3'; $cb.Tag = $f
            $cb.IsChecked = ($f.Name -notmatch 'YourPhone|XboxGamingOverlay|Spotify|Alarms')
            [void]$script:DebloatChecks.Add($cb)
            [void]$Page.Children.Add($cb)
        }
        $b = New-L3Button '[ REMOVE SELECTED ]' {
            $sel = @($script:DebloatChecks | Where-Object IsChecked | ForEach-Object Tag)
            if (-not $sel.Count) { return }
            $msg = "Remove $($sel.Count) app(s) for all users?`n`n" + (($sel | ForEach-Object { " - $($_.Label)" }) -join "`n") + "`n`nYou can reinstall any of them later from the Microsoft Store (links kept in this tab)."
            if ([System.Windows.MessageBox]::Show($msg, 'lagk3u optimizer', 'YesNo', 'Question') -ne 'Yes') { return }
            $n = 0; foreach ($i in $sel) { if (Remove-L3Bloat $i) { $n++ } }
            Write-L3Log "  DEBLOAT DONE: $n of $($sel.Count) removed."
            Show-L3Page 'debloat'
        }
        $b.Margin = '0,10,0,0'; $b.HorizontalAlignment = 'Left'; $b.IsEnabled = $IsAdmin
        [void]$Page.Children.Add($b)
    }
    Build-L3MsApps
    $removed = @(Get-L3Removed)
    if ($removed.Count) {
        Add-L3Section '## REMOVED EARLIER' 'Want one back? REINSTALL opens its Microsoft Store page.' $C.Green
        foreach ($r in $removed) {
            $row = New-Object System.Windows.Controls.DockPanel; $row.Margin = '0,2,0,2'
            $rb = New-L3Button 'REINSTALL' { param($s, $e) Start-Process ("ms-windows-store://pdp/?PFN=" + $s.Tag) }
            $rb.Tag = $r.Family; $rb.Padding = '8,1'; $rb.Margin = '0,0,10,0'
            [void]$row.Children.Add($rb)
            [void]$row.Children.Add((New-L3Text "$($r.Label)  -  removed $($r.Date)" $C.Gray 12))
            [void]$Page.Children.Add($row)
        }
    }
}

# Copilot, OneDrive, Edge: always shown, with REMOVE when installed and REINSTALL when not
function Build-L3MsApps {
    Add-L3Section '## Copilot, OneDrive, Edge' 'Remove each one separately. Nothing here is removed by the button above or by the presets.' $C.Green
    foreach ($a in @(Get-L3MsApps)) {
        $row = New-Object System.Windows.Controls.DockPanel; $row.Margin = '0,4,0,8'
        if ($a.Installed) {
            $b = New-L3Button 'REMOVE' {
                param($s, $e)
                $it = $s.Tag
                $msg = (T "Remove this app?") + "`n`n - $($it.Label)`n`n" + (T $it.Desc)
                if ([System.Windows.MessageBox]::Show($msg, 'lagk3u optimizer', 'YesNo', 'Question', 'No') -ne 'Yes') { return }
                $why = Remove-L3MsApp $it
                if ($why) { [System.Windows.MessageBox]::Show("$($it.Label): " + (T $why), 'lagk3u optimizer', 'OK', 'Warning') | Out-Null }
                Show-L3Page 'debloat'
            }
            $b.Tag = $a; $b.IsEnabled = $IsAdmin
        } else {
            $b = New-L3Button 'REINSTALL' { param($s, $e) Start-Process $s.Tag }
            $b.Tag = if ($a.Family -like 'https://*') { $a.Family } else { "ms-windows-store://pdp/?PFN=$($a.Family)" }
        }
        $b.Padding = '8,1'; $b.Margin = '0,0,14,0'; $b.MinWidth = 110; $b.VerticalAlignment = 'Center'
        [void]$row.Children.Add($b)
        $txt = New-Object System.Windows.Controls.StackPanel
        $head = New-L3Text $a.Label $C.Text 13 'Bold'
        $head.Text = "$($a.Label)   -   " + (T $(if ($a.Installed) { 'installed' } else { 'not on this PC' }))
        [void]$txt.Children.Add($head)
        [void]$txt.Children.Add((New-L3Text $a.Desc $C.Gray 12))
        [void]$row.Children.Add($txt)
        [void]$Page.Children.Add($row)
    }
}

# ------------------------------------------------------------------ nvidia page
function Build-Nvidia {
    if (-not $script:HasNvidia) {
        [void]$Page.Children.Add((New-L3Text 'No NVIDIA graphics card (or driver) found on this PC. Nothing to do here.' $C.Gray 13))
        return
    }
    $g = Get-CimInstance Win32_VideoController | Where-Object Name -match 'NVIDIA' | Select-Object -First 1
    $PageSub.Text = "$($g.Name)  -  driver $($g.DriverVersion).  These are the Global settings in NVIDIA Control Panel; per-game profiles still win over them."
    Build-TweakList 'nvidia'
    Add-L3Section '## LEFT AS THEY ARE ON PURPOSE' 'Vertical sync: keep it app-controlled (G-Sync / FreeSync need it).  Threaded optimization: Auto is best.  Ultra low latency: use NVIDIA Reflex in games that have it.' $C.Green
    [void]$Page.Children.Add((New-L3Button '[ OPEN NVIDIA CONTROL PANEL ]' { Start-Process explorer.exe 'shell:AppsFolder\NVIDIACorp.NVIDIAControlPanel_56jybvy8sckqj!NVIDIACorp.NVIDIAControlPanel' }))
}

# ------------------------------------------------------------------ start
if ($SelfTest) { $win.WindowStartupLocation = 'Manual'; $win.Left = -4000; $win.Top = 0; $win.ShowActivated = $false }   # dev runs stay off-screen
$win.Add_Loaded({
    Initialize-Rain
    if ($SelfTest -and $env:L3_DEV_EASY) { $script:Mode = 'easy'; $SideCol.Width = 0; $LogRow.Height = 86; Show-L3Page 'home' }   # dev: screenshot of EASY home, setting untouched
    elseif ($StartPage -eq 'home') { Set-L3Mode ([string](Get-L3Setting 'Mode' 'easy')) } else { $script:Mode = 'advanced'; $BtnMode.Content = (T '<  EASY MODE'); Show-L3Page $StartPage }
    Update-L3HeaderText
    if ($SelfTest -and $env:L3_DEV_SEARCH) { $SearchBox.Text = $env:L3_DEV_SEARCH }   # dev: screenshot of a search
    Write-L3Log "lagk3u optimizer v$script:Version ready. Data + backups: $script:L3Data"
})

# The intro starts only once the window is really drawn and in front (otherwise it can play
# hidden behind other windows and only the sound is heard).
$win.Add_ContentRendered({
    # stay on top while the intro plays (Windows may not let a new window take focus), normal after
    $win.Topmost = $true; $win.Activate() | Out-Null
    if ($NoIntro -or $SelfTest) { $win.Topmost = $false }
    if ($NoIntro -or ($SelfTest -and $SelfTestAt -le 0)) { Skip-Intro }
    elseif ($SelfTest) {
        # same 0.9 s wait as a normal start: the page build above must be over, or the animation clock jumps ahead
        $it = New-Object System.Windows.Threading.DispatcherTimer; $it.Interval = [TimeSpan]::FromMilliseconds(900)
        $it.Add_Tick({ param($s, $e) $s.Stop(); try { Start-Intro } catch { Write-L3Log "intro error: $($_.Exception.Message)"; Skip-Intro } }); $it.Start()
    }
    if ($SelfTest -and $env:L3_DEV_DRIVERS) { Start-L3DriverCheck }    # dev: exercise the driver panel
    else {
        # the first frame reaches the screen a moment after ContentRendered (GPU start-up):
        # wait for it, so the whole intro is seen
        $go = New-Object System.Windows.Threading.DispatcherTimer
        $go.Interval = [TimeSpan]::FromMilliseconds(900)
        $go.Add_Tick({ param($s, $e) $s.Stop(); Start-Intro })
        if (-not $SelfTest) { $go.Start() }   # dev captures already started (or skipped) the intro
        # first start: offer a Desktop + Start menu shortcut (asked once)
        if ($IsAdmin -and -not $SelfTest) {
            Start-L3Async 'param($r) . (Join-Path $r "core\Health.ps1"); . Import-L3AllTweaks $r; Repair-L3Unsafe; if (Invoke-L3NetCheck) { "All network tweaks (no internet after the restart)" }' @($Root) {
                param($res, $err)
                $names = @($res | Where-Object { $_ -is [string] })
                if ($names.Count) {
                    Write-L3Log "  restored for safety: $($names -join ', ')"
                    [System.Windows.MessageBox]::Show((T 'lagk3u found tweaks that are not safe on this PC (applied by an older version) and put the original settings back:') + "`n`n - " + ($names -join "`n - ") + "`n`n" + (T 'Restart the PC to finish.'), 'lagk3u optimizer') | Out-Null
                }
            }
        }
        if ([bool](Get-L3Setting 'AutoUpdate' $true) -and $IsAdmin) {
            $uc = New-Object System.Windows.Threading.DispatcherTimer
            $uc.Interval = [TimeSpan]::FromSeconds(8)
            $uc.Add_Tick({ param($s, $e) $s.Stop(); Start-L3UpdateCheck $true })
            $uc.Start()
        }
        if (-not (Get-L3Setting 'ShortcutAsked' $false)) {
            $ask = New-Object System.Windows.Threading.DispatcherTimer
            $ask.Interval = [TimeSpan]::FromSeconds(5)
            $ask.Add_Tick({
                param($s, $e) $s.Stop()
                Set-L3Setting 'ShortcutAsked' $true
                if ([System.Windows.MessageBox]::Show('Create a "lagk3u optimizer" shortcut on the Desktop and in the Start menu?', 'lagk3u optimizer', 'YesNo', 'Question') -eq 'Yes') {
                    foreach ($l in (New-L3Shortcuts $Root)) { Write-L3Log "  shortcut: $l" }
                }
            })
            $ask.Start()
        }
    }

    if ($SelfTest) {
        $st = New-Object System.Windows.Threading.DispatcherTimer
        $st.Interval = [TimeSpan]::FromSeconds($(if ($SelfTestAt -gt 0) { $SelfTestAt + 0.9 } elseif ($env:L3_SHOT_WAIT) { [double]$env:L3_SHOT_WAIT } else { 2 }))   # dev: L3_SHOT_WAIT = wait longer before the capture
        $st.Add_Tick({
            param($s, $e)
            $s.Stop()
            $el = $RootGrid
            $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap ([int]$el.ActualWidth), ([int]$el.ActualHeight), 96, 96, ([System.Windows.Media.PixelFormats]::Pbgra32)
            $rtb.Render($el)
            $enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
            $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($rtb))
            $fs = [System.IO.File]::Create($SelfTest); $enc.Save($fs); $fs.Close()
            $win.Close()
        })
        $st.Start()
    }
})
$win.Add_Closed({ $rainTimer.Stop(); $decodeTimer.Stop(); $jobTimer.Stop() })

[void]$win.ShowDialog()

