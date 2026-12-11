# lagk3u optimizer - NVIDIA driver settings (the "Manage 3D settings > Global settings" page)
# Talks to the official NVIDIA driver API (nvapi64.dll, DRS = Driver Settings), the same API
# NVIDIA Control Panel and NVIDIA Profile Inspector use. Nothing is downloaded or patched.

# native helper L3N.Drs: src/native/NvApi.cs (loaded by Import-L3Native in Engine.ps1)

function Test-L3Nvidia {
    if (-not (Get-CimInstance Win32_VideoController | Where-Object Name -match 'NVIDIA')) { return $false }
    try { [L3N.Drs]::Available() } catch { $false }
}

function Get-L3NvSetting([uint32]$SettingId) {
    $r = [L3N.Drs]::Get($SettingId)
    [pscustomobject]@{ Value = $r[0]; IsDefault = ($r[1] -ne 0) }
}

# Backs up the current value (or "default") once per tweak, then writes the new value.
function Set-L3NvSetting {
    param([string]$Id, [uint32]$SettingId, [uint32]$Value, [string]$Label)
    $cur = Get-L3NvSetting $SettingId
    $was = if ($cur.IsDefault -or $cur.Value -lt 0) { 'default' } else { [string]$cur.Value }
    Add-L3BackupEntry $Id @{ Kind = 'Nv'; Path = ('0x{0:X8}' -f $SettingId); Name = $Label; Value = $was }
    if (-not $cur.IsDefault -and $cur.Value -eq $Value) { Write-L3Log "  nv   $Label already $Value"; return }
    try { [L3N.Drs]::Set($SettingId, $Value); Write-L3Log "  nv   $Label = $Value (was $was)" }
    catch { Write-L3Log "  FAIL nv $Label : $($_.Exception.Message)" }
}

function Reset-L3NvSetting([uint32]$SettingId, [string]$Label) {
    try { [L3N.Drs]::Reset($SettingId); Write-L3Log "  nv   $Label = driver default" } catch { Write-L3Log "  FAIL nv reset $Label : $($_.Exception.Message)" }
}
