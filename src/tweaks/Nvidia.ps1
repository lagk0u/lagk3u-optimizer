# lagk3u optimizer - NVIDIA (Control Panel > Manage 3D settings > Global settings)
# Registered only on PCs with an NVIDIA GPU and a working driver API.

$script:HasNvidia = Test-L3Nvidia
if ($script:HasNvidia) {

$NV = @{
    Power   = [uint32]0x1057EB71   # Power management mode: 1 = Prefer maximum performance
    Prerend = [uint32]0x007BA09E   # Maximum pre-rendered frames (= Low Latency Mode "On" when 1)
    TexQ    = [uint32]0x00CE2691   # Texture filtering - Quality: 20 = High performance
    Shader  = [uint32]0x00AC8497   # Shader disk cache maximum size (MB)
    Aniso   = [uint32]0x00E73211   # Texture filtering - Anisotropic sample optimization: 1 = On
    Trilin  = [uint32]0x002ECAF2   # Texture filtering - Trilinear optimization: 0 = On
    VSync   = [uint32]0x00A879CF   # Vertical sync: 0x08416747 = Off
}
function Test-L3NvValue([uint32]$id, [uint32]$v) { try { $s = Get-L3NvSetting $id; (-not $s.IsDefault) -and $s.Value -eq $v } catch { $false } }

Register-L3Tweak @{
    Id = 'nv.lowlat'; Category = 'nvidia'; Type = 'Tweak'; Level = 'safe'
    Name = 'Low Latency Mode: On'
    Desc = 'The CPU prepares only 1 frame ahead of the GPU instead of up to 3. Less input lag in GPU-heavy moments. Games with NVIDIA Reflex use Reflex instead (even better), this covers all the others.'
    Changes = @('Manage 3D settings > Low Latency Mode = On (Maximum pre-rendered frames = 1)')
    IsOn = { Test-L3NvValue $NV.Prerend 1 }
    Apply = { param($Id) Set-L3NvSetting $Id $NV.Prerend 1 'Low Latency Mode' }
    Defaults = { Reset-L3NvSetting $NV.Prerend 'Low Latency Mode' }
}

Register-L3Tweak @{
    Id = 'nv.texture'; Category = 'nvidia'; Type = 'Tweak'; Level = 'safe'
    Name = 'Texture filtering: High performance'
    Desc = 'Uses the driver''s fastest texture filtering path. A few % more FPS; the visual difference is very hard to see in motion.'
    Changes = @('Manage 3D settings > Texture filtering - Quality = High performance')
    IsOn = { Test-L3NvValue $NV.TexQ 20 }
    Apply = { param($Id) Set-L3NvSetting $Id $NV.TexQ 20 'Texture filtering quality' }
    Defaults = { Reset-L3NvSetting $NV.TexQ 'Texture filtering quality' }
}

Register-L3Tweak @{
    Id = 'nv.filter'; Category = 'nvidia'; Type = 'Tweak'; Level = 'safe'
    Name = 'Texture filtering optimizations: On'
    Desc = 'Turns on the two sampling shortcuts of the driver (anisotropic sample and trilinear). A little less work for the GPU; the difference in the picture is very hard to see.'
    Changes = @('Manage 3D settings > Texture filtering - Anisotropic sample optimization = On', 'Manage 3D settings > Texture filtering - Trilinear optimization = On')
    IsOn = { (Test-L3NvValue $NV.Aniso 1) -and (Test-L3NvValue $NV.Trilin 0) }
    Apply = { param($Id) Set-L3NvSetting $Id $NV.Aniso 1 'Anisotropic sample optimization'; Set-L3NvSetting $Id $NV.Trilin 0 'Trilinear optimization' }
    Defaults = { Reset-L3NvSetting $NV.Aniso 'Anisotropic sample optimization'; Reset-L3NvSetting $NV.Trilin 'Trilinear optimization' }
}

# No Level: never part of a preset, because some people prefer a picture without tearing.
Register-L3Tweak @{
    Id = 'nv.vsync'; Category = 'nvidia'; Type = 'Tweak'
    Name = 'Vertical sync: Off'
    Desc = 'The GPU does not wait for the screen: no FPS limit from V-Sync and less input lag, also in games that turn V-Sync on by themselves.'
    Warning = 'The picture can tear in fast scenes. If you see it, set an FPS limit in the game a little below the Hz of your screen, or turn this OFF.'
    Changes = @('Manage 3D settings > Vertical sync = Off')
    IsOn = { Test-L3NvValue $NV.VSync 0x08416747 }
    Apply = { param($Id) Set-L3NvSetting $Id $NV.VSync 0x08416747 'Vertical sync' }
    Defaults = { Reset-L3NvSetting $NV.VSync 'Vertical sync' }
}

Register-L3Tweak @{
    Id = 'nv.shader'; Category = 'nvidia'; Type = 'Tweak'; Level = 'safe'
    Name = 'Shader cache: 10 GB'
    Desc = 'Games compile shaders the first time they see an effect (= stutter). A bigger cache keeps them on disk, so they are not compiled again after a driver update or for big games like Call of Duty.'
    Changes = @('Manage 3D settings > Shader Cache Size = 10 GB')
    Skip = { if ((Get-PSDrive $env:SystemDrive[0]).Free -lt 25GB) { '~Not enough free space on the system drive (needs 25 GB).' } }
    IsOn = { Test-L3NvValue $NV.Shader 10240 }
    Apply = { param($Id) Set-L3NvSetting $Id $NV.Shader 10240 'Shader cache size (MB)' }
    Defaults = { Reset-L3NvSetting $NV.Shader 'Shader cache size' }
}

Register-L3Tweak @{
    Id = 'nv.power'; Category = 'nvidia'; Type = 'Tweak'; Level = 'gaming'; WarnShort = 'GPU runs warmer in games'
    Name = 'Power management: Prefer maximum performance'
    Desc = 'The GPU keeps its clocks up while a game runs instead of dropping them between scenes. Removes frame-time spikes when the load changes quickly.'
    Warning = 'More heat and power use while the NVIDIA GPU is active. On laptops it only applies when a game uses the NVIDIA GPU.'
    Changes = @('Manage 3D settings > Power management mode = Prefer maximum performance')
    IsOn = { Test-L3NvValue $NV.Power 1 }
    Apply = { param($Id) Set-L3NvSetting $Id $NV.Power 1 'Power management mode' }
    Defaults = { Reset-L3NvSetting $NV.Power 'Power management mode' }
}

}
