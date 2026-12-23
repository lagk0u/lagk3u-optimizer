# lagk3u optimizer - GAMING
# Switch ON = optimization applied. OFF = the exact original values come back.

$gameBar   = 'HKCU:\Software\Microsoft\GameBar'
$gameDvr   = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'
$gameCfg   = 'HKCU:\System\GameConfigStore'
$dvrPolicy = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'
$gfxDrv    = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'
$dxUser    = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
$pwrThr    = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'

Register-L3Tweak @{
    Id = 'gaming.gamebar'; Category = 'gaming'; Type = 'Tweak'; Level = 'safe'; WarnShort = 'No Game Bar recording'
    Name = 'Xbox Game Bar: controller button + background recording off'
    Desc = 'Stops the Xbox controller button from opening the Game Bar, removes its startup popup, and stops Game DVR from recording the last minutes of gameplay in the background (costs GPU encoder time and disk writes). Note: Windows 11 still opens the Game Bar with Win+G while the app is installed - to stop that too, use "Remove the Xbox Game Bar app" below.'
    Warning = 'Game Bar screenshots/clips will not record. Use NVIDIA/AMD overlay or OBS instead.'
    Changes = @(
        "$gameBar\UseNexusForGameBarEnabled = 0 (Xbox controller button no longer opens it)",
        "$gameBar\ShowStartupPanel = 0",
        "$gameDvr\AppCaptureEnabled = 0",
        "$gameCfg\GameDVR_Enabled = 0",
        "$dvrPolicy\AllowGameDVR = 0"
    )
    IsOn = { (Get-L3RegValue $gameBar 'UseNexusForGameBarEnabled') -eq 0 -and (Get-L3RegValue $gameDvr 'AppCaptureEnabled') -eq 0 -and (Get-L3RegValue $gameCfg 'GameDVR_Enabled') -eq 0 }
    Apply = {
        param($Id)
        Set-L3Reg $Id $gameBar 'UseNexusForGameBarEnabled' 0
        Set-L3Reg $Id $gameBar 'ShowStartupPanel' 0
        Set-L3Reg $Id $gameDvr 'AppCaptureEnabled' 0
        Set-L3Reg $Id $gameCfg 'GameDVR_Enabled' 0
        Set-L3Reg $Id $dvrPolicy 'AllowGameDVR' 0
        Get-Process GameBar, GameBarFTServer -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    }
    Defaults = {
        Set-L3Reg $null $gameBar 'UseNexusForGameBarEnabled' 1
        Set-L3Reg $null $gameDvr 'AppCaptureEnabled' 1
        Set-L3Reg $null $gameCfg 'GameDVR_Enabled' 1
        Remove-L3Reg $null $dvrPolicy 'AllowGameDVR'
    }
}

# Windows 11 has no setting for Win+G: the only reliable way is removing the Game Bar app itself.
# Its link types are then pointed at a program that does nothing, so Win+G does not show
# "You'll need a new app to open this ms-gamingoverlay link". The Xbox app and Game Pass are separate apps.
$gbProtocols = 'ms-gamingoverlay', 'ms-gamebar', 'ms-gamebarservices'
$gbNoop = '%SystemRoot%\System32\systray.exe'
Register-L3Tweak @{
    Id = 'gaming.gamebarapp'; Category = 'gaming'; Type = 'Tweak'; Level = 'extreme'; WarnShort = 'Removes the Game Bar app (Win+G off)'
    Name = 'Remove the Xbox Game Bar app (Win+G off)'
    Desc = 'The only way to stop Win+G opening the Game Bar overlay in Windows 11. Removes the Xbox Game Bar app for every user and makes Win+G do nothing. The Xbox app, Game Pass, Xbox sign-in and games like Call of Duty keep working (they are separate apps).'
    Warning = 'Game Bar widgets (capture, Spotify, performance) are gone. Turning this OFF opens the Microsoft Store page to reinstall it.'
    Changes = @(
        'Remove-AppxPackage Microsoft.XboxGamingOverlay (all users) + its provisioned copy',
        "HKCU\Software\Classes\{$($gbProtocols -join ', ')}\shell\open\command = $gbNoop (Win+G does nothing)"
    )
    IsOn = {
        -not (Get-AppxPackage -AllUsers -Name 'Microsoft.XboxGamingOverlay' -ErrorAction SilentlyContinue) -and
        (Get-L3RegValue 'HKCU:\Software\Classes\ms-gamingoverlay\shell\open\command' '(default)') -eq $gbNoop
    }
    Apply = {
        param($Id)
        Get-Process GameBar, GameBarFTServer, GameBarPresenceWriter -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        $p = Get-AppxPackage -AllUsers -Name 'Microsoft.XboxGamingOverlay' -ErrorAction SilentlyContinue
        if ($p) {
            try { $p | Remove-AppxPackage -AllUsers -ErrorAction Stop; Write-L3Log '  app  Xbox Game Bar removed' } catch { Write-L3Log "  FAIL removing Game Bar: $($_.Exception.Message)" }
            Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object DisplayName -eq 'Microsoft.XboxGamingOverlay' |
                ForEach-Object { Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction SilentlyContinue | Out-Null }
        } else { Write-L3Log '  app  Xbox Game Bar already removed' }
        foreach ($pr in $gbProtocols) {
            $k = "HKCU:\Software\Classes\$pr"
            Set-L3Reg $Id $k '(default)' "URL:$pr" 'String'
            Set-L3Reg $Id $k 'URL Protocol' '' 'String'
            Set-L3Reg $Id $k 'NoOpenWith' '' 'String'
            Set-L3Reg $Id "$k\shell\open\command" '(default)' $gbNoop 'ExpandString'
        }
    }
    AfterUndo = { Start-Process 'ms-windows-store://pdp/?ProductId=9NZKPSTSNW4P'; Write-L3Log '  opened the Microsoft Store page of Xbox Game Bar: press Get / Install to bring it back' }
    Defaults = {
        foreach ($pr in $gbProtocols) { Remove-Item "HKCU:\Software\Classes\$pr" -Recurse -Force -ErrorAction SilentlyContinue }
        Start-Process 'ms-windows-store://pdp/?ProductId=9NZKPSTSNW4P'
        Write-L3Log '  opened the Microsoft Store page of Xbox Game Bar: press Get / Install to bring it back'
    }
}

# ---------------------------------------------------------------- visual effects (This PC > Properties > Advanced > Performance)
# "Adjust for best performance" but keeping smooth font edges (text stays readable) and the user's thumbnail choice.
$vfx    = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'
$dsk    = 'HKCU:\Control Panel\Desktop'
$advKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$dwmKey = 'HKCU:\Software\Microsoft\Windows\DWM'
$persKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
$vfxMask = [byte[]](0x90, 0x12, 0x03, 0x80, 0x10, 0x00, 0x00, 0x00)   # all effects off except font smoothing
Register-L3Tweak @{
    Id = 'gaming.visualfx'; Category = 'gaming'; Type = 'Tweak'; Level = 'gaming'; WarnShort = 'Plainer look, no animations'
    Name = 'Visual effects: best performance (keep smooth fonts)'
    Desc = 'The "Adjust for best performance" option of This PC > Properties > Advanced system settings > Performance, plus transparency off. No window animations, fades, shadows or blur: menus and windows open instantly and the GPU/CPU do less desktop work. Smooth font edges stay on so text is still clean.'
    Warning = 'Windows looks plainer (no animations, transparency or shadows). Takes full effect after signing out.'
    Changes = @("$vfx\VisualFXSetting = 3 (custom)", "$dsk\UserPreferencesMask = 90 12 03 80 10 00 00 00 (effects off, font smoothing on)",
                "$dsk\WindowMetrics\MinAnimate = 0", "$advKey\TaskbarAnimations = 0, ListviewAlphaSelect = 0, ListviewShadow = 0",
                "$dwmKey\EnableAeroPeek = 0", "$persKey\EnableTransparency = 0", "$dsk\FontSmoothing = 2 (kept on)")
    IsOn = {
        $m = [byte[]](Get-L3RegValue $dsk 'UserPreferencesMask')
        (Get-L3RegValue $vfx 'VisualFXSetting') -eq 3 -and $m -and (($m | ForEach-Object { '{0:X2}' -f $_ }) -join '') -eq '9012038010000000' -and
        (Get-L3RegValue "$dsk\WindowMetrics" 'MinAnimate') -eq '0' -and (Get-L3RegValue $persKey 'EnableTransparency') -eq 0
    }
    Apply = {
        param($Id)
        Set-L3Reg $Id $vfx 'VisualFXSetting' 3
        Set-L3Reg $Id $dsk 'UserPreferencesMask' $vfxMask 'Binary'
        Set-L3Reg $Id "$dsk\WindowMetrics" 'MinAnimate' '0' 'String'
        Set-L3Reg $Id $dsk 'FontSmoothing' '2' 'String'
        foreach ($n in 'TaskbarAnimations', 'ListviewAlphaSelect', 'ListviewShadow') { Set-L3Reg $Id $advKey $n 0 }
        Set-L3Reg $Id $dwmKey 'EnableAeroPeek' 0
        Set-L3Reg $Id $persKey 'EnableTransparency' 0
        Write-L3Log '  sign out (or restart) to see every effect change'
    }
    Defaults = {
        Set-L3Reg $null $vfx 'VisualFXSetting' 0
        Set-L3Reg $null $dsk 'UserPreferencesMask' ([byte[]](0x9E, 0x3E, 0x07, 0x80, 0x12, 0x00, 0x00, 0x00)) 'Binary'
        Set-L3Reg $null "$dsk\WindowMetrics" 'MinAnimate' '1' 'String'
        foreach ($n in 'TaskbarAnimations', 'ListviewAlphaSelect', 'ListviewShadow') { Set-L3Reg $null $advKey $n 1 }
        Set-L3Reg $null $dwmKey 'EnableAeroPeek' 1
        Set-L3Reg $null $persKey 'EnableTransparency' 1
    }
}

# ---------------------------------------------------------------- XBOX APP / GAME PASS
# Section 'xbox': for people who play from the Xbox app / Game Pass AND for those who do not.
$xbFam = 'Microsoft.GamingApp_8wekyb3d8bbwe'
$xbBg  = "HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications\$xbFam"
Register-L3Tweak @{
    Id = 'xbox.background'; Category = 'gaming'; Section = 'xbox'; Type = 'Tweak'; Level = $null; WarnShort = 'Xbox app works only while open'
    Name = 'Xbox app: no background activity'
    Desc = 'The Xbox app wakes up in the background for notifications, friend activity and updates (the "XBOX" entry in Task Manager). Off = it only runs while you have it open. Same as Settings > Apps > Xbox > Background app permissions = Never. Best if you play from Steam / Battle.net / Epic.'
    Warning = 'Game Pass players: game downloads and updates continue only while the Xbox app is open. Leave this OFF if you want them to install in the background.'
    Changes = @("$xbBg\Disabled = 1", "$xbBg\DisabledByUser = 1")
    IsOn = { (Get-L3RegValue $xbBg 'Disabled') -eq 1 -and (Get-L3RegValue $xbBg 'DisabledByUser') -eq 1 }
    Apply = {
        param($Id)
        Set-L3Reg $Id $xbBg 'Disabled' 1
        Set-L3Reg $Id $xbBg 'DisabledByUser' 1
        Get-Process XboxPcAppFT -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    }
    Defaults = { Remove-L3Reg $null $xbBg 'Disabled'; Remove-L3Reg $null $xbBg 'DisabledByUser' }
}

$doPol = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'
$doCfg = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config'
Register-L3Tweak @{
    Id = 'xbox.noupload'; Category = 'gaming'; Section = 'xbox'; Type = 'Tweak'; Level = 'safe'
    Name = 'Game Pass + Windows downloads: no uploading to other PCs'
    Desc = 'Windows (Delivery Optimization) shares the Game Pass games and updates you download with strangers on the internet, using your upload. Upload use raises ping in online games. Off = your PC only downloads, straight from Microsoft. Download speed stays the same.'
    Changes = @("$doPol\DODownloadMode = 0 (HTTP only, no peers)")
    IsOn = {
        $p = Get-L3RegValue $doPol 'DODownloadMode'
        if ($null -ne $p) { $p -eq 0 } else { (Get-L3RegValue $doCfg 'DODownloadMode') -eq 0 }
    }
    Apply = { param($Id) Set-L3Reg $Id $doPol 'DODownloadMode' 0 }
    Defaults = { Remove-L3Reg $null $doPol 'DODownloadMode' }
}

Register-L3Tweak @{
    Id = 'gaming.gamemode'; Category = 'gaming'; Type = 'Tweak'; Level = 'safe'
    Name = 'Game Mode: on'
    Desc = 'When a game runs, Windows gives it CPU/GPU priority, pauses Windows Update installs and restart notifications. Microsoft fixed its old stutter issues; on Windows 10 2004+ / 11 it helps or is neutral.'
    Changes = @("$gameBar\AutoGameModeEnabled = 1", "$gameBar\AllowAutoGameMode = 1")
    IsOn = { (Get-L3RegValue $gameBar 'AutoGameModeEnabled') -ne 0 -and (Get-L3RegValue $gameBar 'AllowAutoGameMode') -ne 0 }
    Apply = { param($Id) Set-L3Reg $Id $gameBar 'AutoGameModeEnabled' 1; Set-L3Reg $Id $gameBar 'AllowAutoGameMode' 1 }
    Defaults = { Set-L3Reg $null $gameBar 'AutoGameModeEnabled' 0 }
}

Register-L3Tweak @{
    Id = 'gaming.hags'; Category = 'gaming'; Type = 'Tweak'; Level = 'gaming'; WarnShort = 'Needs a restart'
    Name = 'Hardware-accelerated GPU scheduling (HAGS)'
    Desc = 'The GPU manages its own memory/queue instead of the CPU. Required for DLSS 3 Frame Generation; usually a little less latency and CPU overhead. Needs GTX 1000 / RX 5000 or newer.'
    Warning = 'Takes effect after a restart.'
    Changes = @("$gfxDrv\HwSchMode = 2 (1 = off)")
    Skip = {
        if (-not $script:L3Gpus) { $script:L3Gpus = (Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | ForEach-Object Name) -join ' | ' }
        if ($script:L3Gpus -match 'RTX|GTX 1[06]\d\d|GT 10\d\d|MX\s?[1-5]\d\d|Quadro P|RX\s?[5-9]\d{3}|Radeon.*[6-9]\d{2}M|Arc') { return }
        if ($script:L3Gpus -match 'GeForce') { return 'This graphics card is too old for it (needs GTX 1000 or newer).' }
        '~This graphics card does not support it.'
    }
    IsOn = { (Get-L3RegValue $gfxDrv 'HwSchMode') -eq 2 }
    Apply = { param($Id) Set-L3Reg $Id $gfxDrv 'HwSchMode' 2; Write-L3Log '  restart Windows to activate HAGS' }
    Defaults = { Set-L3Reg $null $gfxDrv 'HwSchMode' 1 }
}

Register-L3Tweak @{
    Id = 'gaming.windowed'; Category = 'gaming'; Type = 'Tweak'; Level = 'safe'
    Name = 'Optimizations for windowed games'
    Desc = 'Windows 11 runs DirectX 10/11 games in borderless/windowed mode with the modern flip model: lower latency and Auto HDR / VRR support, like real fullscreen.'
    Changes = @("$dxUser\DirectXUserGlobalSettings += SwapEffectUpgradeEnable=1;")
    IsOn = { (Get-L3RegPair $dxUser 'DirectXUserGlobalSettings' 'SwapEffectUpgradeEnable') -eq '1' }
    Apply = {
        param($Id)
        if ([int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').CurrentBuild -lt 22000) { Write-L3Log '  skip: Windows 11 only'; return }
        Set-L3RegPair $Id $dxUser 'DirectXUserGlobalSettings' 'SwapEffectUpgradeEnable' '1'
    }
    Defaults = { Set-L3RegPair $null $dxUser 'DirectXUserGlobalSettings' 'SwapEffectUpgradeEnable' '0' }
}

Register-L3Tweak @{
    Id = 'gaming.throttle'; Category = 'gaming'; Type = 'Tweak'; Level = 'gaming'; WarnShort = 'More battery use on laptops'
    Name = 'Power throttling: off'
    Desc = 'Windows puts apps it thinks are "in the background" on slow, efficient CPU modes (EcoQoS / E-cores). That can hit a game while you alt-tab, voice chat, or a game launcher/anticheat process. Off = full speed for every app.'
    Warning = 'On a laptop on battery this uses more power.'
    Changes = @("$pwrThr\PowerThrottlingOff = 1")
    IsOn = { (Get-L3RegValue $pwrThr 'PowerThrottlingOff') -eq 1 }
    Apply = { param($Id) Set-L3Reg $Id $pwrThr 'PowerThrottlingOff' 1 }
    Defaults = { Remove-L3Reg $null $pwrThr 'PowerThrottlingOff' }
}
