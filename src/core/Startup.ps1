# lagk3u optimizer - STARTUP APPS
# Same switch Task Manager uses (Explorer\StartupApproved): fully reversible, the entry itself
# is never deleted.

$script:L3SA = 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved'

function Get-L3StartupItems {
    $sources = @(
        @{ Hive = 'HKCU'; Run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; Approved = "HKCU:\$script:L3SA\Run"; Where = 'Registry (you)' },
        @{ Hive = 'HKLM'; Run = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run'; Approved = "HKLM:\$script:L3SA\Run"; Where = 'Registry (all users)' },
        @{ Hive = 'HKLM'; Run = 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Approved = "HKLM:\$script:L3SA\Run32"; Where = 'Registry (all users, 32-bit)' }
    )
    foreach ($s in $sources) {
        if (-not (Test-Path $s.Run)) { continue }
        $k = Get-Item $s.Run
        foreach ($n in $k.GetValueNames()) {
            if (-not $n) { continue }
            [pscustomobject]@{ Name = $n; Command = [string]$k.GetValue($n); Where = $s.Where; Approved = $s.Approved; Enabled = (Test-L3StartupEnabled $s.Approved $n) }
        }
    }
    foreach ($f in @(@([Environment]::GetFolderPath('Startup'), "HKCU:\$script:L3SA\StartupFolder", 'Startup folder (you)'),
                     @([Environment]::GetFolderPath('CommonStartup'), "HKLM:\$script:L3SA\StartupFolder", 'Startup folder (all users)'))) {
        foreach ($i in (Get-ChildItem $f[0] -File -ErrorAction SilentlyContinue | Where-Object Name -ne 'desktop.ini')) {
            [pscustomobject]@{ Name = $i.Name; Command = $i.FullName; Where = $f[2]; Approved = $f[1]; Enabled = (Test-L3StartupEnabled $f[1] $i.Name) }
        }
    }
}

function Test-L3StartupEnabled([string]$approvedKey, [string]$name) {
    $v = Get-L3RegValue $approvedKey $name
    if ($null -eq $v) { return $true }                 # no entry = enabled
    (([byte[]]$v)[0] -band 1) -eq 0                    # 02/06 enabled, 03/07 disabled
}

function Set-L3StartupItem($item, [bool]$Enabled) {
    $data = New-Object byte[] 12
    if ($Enabled) { $data[0] = 2 } else {
        $data[0] = 3
        [BitConverter]::GetBytes([DateTime]::Now.ToFileTime()).CopyTo($data, 4)
    }
    if (-not (Test-Path $item.Approved)) { New-Item -Path $item.Approved -Force | Out-Null }
    New-ItemProperty -Path $item.Approved -Name $item.Name -Value $data -PropertyType Binary -Force | Out-Null
    Write-L3Log ("  startup  {0} -> {1}" -f $item.Name, $(if ($Enabled) { 'enabled' } else { 'disabled' }))
}
