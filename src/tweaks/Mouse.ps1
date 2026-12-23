# lagk3u optimizer - MOUSE & KEYBOARD

$mouseKey = 'HKCU:\Control Panel\Mouse'
$accKey   = 'HKCU:\Control Panel\Accessibility'

# native helper L3M.Spi: src/native/Native.cs
# apply mouse settings now, without logging off
function Update-L3MouseLive {
    $sp = [int](Get-L3RegValue $mouseKey 'MouseSpeed'); $t1 = [int](Get-L3RegValue $mouseKey 'MouseThreshold1'); $t2 = [int](Get-L3RegValue $mouseKey 'MouseThreshold2')
    [void][L3M.Spi]::SystemParametersInfo(4, 0, [int[]]@($t1, $t2, $sp), 3)                           # SPI_SETMOUSE
    [void][L3M.Spi]::SystemParametersInfo(113, 0, [IntPtr][int](Get-L3RegValue $mouseKey 'MouseSensitivity'), 3)  # SPI_SETMOUSESPEED
}

Register-L3Tweak @{
    Id = 'mouse.accel'; Category = 'mouse'; Type = 'Tweak'; Level = 'safe'
    Name = 'Mouse acceleration off (Enhance pointer precision)'
    Desc = 'With acceleration, the same hand movement turns more or less depending on how fast you move. Off = raw, 1:1 movement: muscle memory and aim stay consistent. Games with raw input are not affected, but menus, desktop and some games are.'
    Changes = @("$mouseKey\MouseSpeed = 0", "$mouseKey\MouseThreshold1 = 0", "$mouseKey\MouseThreshold2 = 0", 'applied immediately (SPI_SETMOUSE)')
    IsOn = { (Get-L3RegValue $mouseKey 'MouseSpeed') -eq '0' -and (Get-L3RegValue $mouseKey 'MouseThreshold1') -eq '0' -and (Get-L3RegValue $mouseKey 'MouseThreshold2') -eq '0' }
    Apply = {
        param($Id)
        Set-L3Reg $Id $mouseKey 'MouseSpeed' '0' 'String'
        Set-L3Reg $Id $mouseKey 'MouseThreshold1' '0' 'String'
        Set-L3Reg $Id $mouseKey 'MouseThreshold2' '0' 'String'
        Update-L3MouseLive
    }
    Defaults = {
        Set-L3Reg $null $mouseKey 'MouseSpeed' '1' 'String'
        Set-L3Reg $null $mouseKey 'MouseThreshold1' '6' 'String'
        Set-L3Reg $null $mouseKey 'MouseThreshold2' '10' 'String'
        Update-L3MouseLive
    }
}

Register-L3Tweak @{
    Id = 'mouse.speed'; Category = 'mouse'; Type = 'Tweak'; Level = 'safe'; DefaultIsTarget = $true
    Name = 'Pointer speed 6/11 (true 1:1)'
    Desc = 'Only the middle notch (6 of 11) moves the pointer exactly 1 pixel per mouse count. Other notches skip or repeat pixels. Change sensitivity with your mouse DPI / in-game instead.'
    Changes = @("$mouseKey\MouseSensitivity = 10 (= notch 6/11)", 'applied immediately (SPI_SETMOUSESPEED)')
    IsOn = { (Get-L3RegValue $mouseKey 'MouseSensitivity') -eq '10' }
    Apply = { param($Id) Set-L3Reg $Id $mouseKey 'MouseSensitivity' '10' 'String'; Update-L3MouseLive }
    Defaults = { Set-L3Reg $null $mouseKey 'MouseSensitivity' '10' 'String'; Update-L3MouseLive }
}

$accFlags = [ordered]@{ 'StickyKeys' = '506'; 'ToggleKeys' = '58'; 'Keyboard Response' = '122' }
Register-L3Tweak @{
    Id = 'kb.sticky'; Category = 'mouse'; Type = 'Tweak'; Level = 'safe'
    Name = 'No Sticky / Filter / Toggle Keys popups'
    Desc = 'Pressing Shift 5 times (or holding it 8 s) in a game opens the Sticky/Filter Keys window and throws you to the desktop. This turns off only those shortcuts; the features stay available in Settings.'
    Changes = @($accFlags.Keys | ForEach-Object { "$accKey\$_\Flags = $($accFlags[$_]) (hotkey bit off)" })
    IsOn = {
        $ok = $true
        foreach ($k in $accFlags.Keys) { $f = Get-L3RegValue "$accKey\$k" 'Flags'; if ($null -eq $f -or (([int]$f) -band 4)) { $ok = $false } }
        $ok
    }
    Apply = {
        param($Id)
        foreach ($k in $accFlags.Keys) {
            $f = Get-L3RegValue "$accKey\$k" 'Flags'
            $new = if ($f -match '^\d+$') { [string](([int]$f) -band (-bnot 4)) } else { $accFlags[$k] }
            Set-L3Reg $Id "$accKey\$k" 'Flags' $new 'String'
        }
    }
    Defaults = { Set-L3Reg $null "$accKey\StickyKeys" 'Flags' '510'; Set-L3Reg $null "$accKey\ToggleKeys" 'Flags' '62'; Set-L3Reg $null "$accKey\Keyboard Response" 'Flags' '126' }
}

# ---------------------------------------------------------------- USB devices never power down
function Get-L3UsbPower {
    # USB Wi-Fi / Ethernet adapters are left alone: their driver manages its own power
    $net = @(Get-PnpDevice -Class Net -ErrorAction SilentlyContinue | ForEach-Object { if ($_.InstanceId -match '^USB\\(VID_\w+&PID_\w+)') { $Matches[1] } } | Select-Object -Unique)
    @(Get-CimInstance -Namespace root\wmi -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue | Where-Object {
        $n = $_.InstanceName
        $n -match '^(USB|HID)' -and -not ($net | Where-Object { $n -like "*$_*" })
    })
}
Register-L3Tweak @{
    Id = 'usb.power'; Category = 'mouse'; Type = 'Tweak'; Level = 'gaming'
    Name = 'USB mouse / keyboard / hubs never power down'
    Desc = 'Device Manager > Power Management > "Allow the computer to turn off this device" for every USB hub and input device. A powered-down port must wake up before your click reaches Windows.'
    Skip = { if (Test-L3ModernStandby) { 'This laptop uses Modern Standby: Windows has to switch the devices off and on by itself.' } }
    Changes = @('root\wmi MSPower_DeviceEnable.Enable = False for every USB / HID device (not USB network adapters)')
    IsOn = { $d = Get-L3UsbPower; $d.Count -gt 0 -and -not ($d | Where-Object Enable) }
    Apply = {
        param($Id)
        foreach ($d in (Get-L3UsbPower | Where-Object Enable)) {
            Add-L3BackupEntry $Id @{ Kind = 'UsbPM'; Path = $d.InstanceName; Name = 'Enable'; Value = $true }
            try { Set-CimInstance -InputObject $d -Property @{ Enable = $false } -ErrorAction Stop; Write-L3Log "  usb  $($d.InstanceName) power-off disabled" }
            catch { Write-L3Log "  FAIL usb $($d.InstanceName): $($_.Exception.Message)" }
        }
    }
    Defaults = { foreach ($d in Get-L3UsbPower) { Set-CimInstance -InputObject $d -Property @{ Enable = $true } -ErrorAction SilentlyContinue } }
}

# Raw Accel = custom acceleration curves through its own signed driver: we only point to the official release.
$script:RawAccelUrl = 'https://github.com/a1xd/rawaccel/releases'
