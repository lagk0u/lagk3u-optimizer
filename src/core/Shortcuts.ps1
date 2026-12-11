# lagk3u optimizer - Desktop + Start menu shortcuts with the lagk3u icon, set to "Run as administrator".

function New-L3Shortcuts {
    param([string]$SrcRoot)
    $ps1 = Join-Path $SrcRoot 'lagk3u.ps1'
    $ico = Join-Path $SrcRoot 'assets\lagk3u.ico'
    $sh = New-Object -ComObject WScript.Shell
    $made = foreach ($dir in [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')) {
        $lnk = Join-Path $dir 'lagk3u optimizer.lnk'
        $s = $sh.CreateShortcut($lnk)
        $s.TargetPath = Join-Path $env:windir 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $s.Arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$ps1`""
        $s.WorkingDirectory = $SrcRoot
        $s.IconLocation = "$ico,0"
        $s.Description = 'lagk3u optimizer'
        $s.WindowStyle = 7                      # start minimized: no console flash
        $s.Save()
        # set the "Run as administrator" flag (byte 0x15, bit 0x20 of the .lnk header)
        $b = [IO.File]::ReadAllBytes($lnk); $b[0x15] = $b[0x15] -bor 0x20; [IO.File]::WriteAllBytes($lnk, $b)
        $lnk
    }
    @($made)
}
