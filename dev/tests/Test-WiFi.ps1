# Wi-Fi adapter round-trip test with a safety net: always ends with autoconfig on and the same network connected.
$prof = ((netsh wlan show interfaces) | Select-String '^\s*Profile\s*:\s*(.+)$' | Select-Object -First 1).Matches.Groups[1].Value.Trim()
$wifi = (Get-NetAdapter -Physical | Where-Object PhysicalMediaType -eq 'Native 802.11' | Select-Object -First 1).Name
"network profile: $prof  adapter: $wifi"
try {
    & (Join-Path $PSScriptRoot 'Test-Tweaks.ps1') -Only 'wifi.roam', 'wifi.band', 'wifi.mimo', 'wifi.coalesce', 'wifi.scan', 'net.power'
} finally {
    netsh wlan set autoconfig enabled=yes interface="$wifi" | Out-Null
    for ($i = 0; $i -lt 30; $i++) {
        if ((Get-NetAdapter -Name $wifi).Status -eq 'Up' -and (Test-Connection 1.1.1.1 -Count 1 -Quiet)) { break }
        if ($i -eq 10 -and $prof) { netsh wlan connect name="$prof" interface="$wifi" | Out-Null }
        Start-Sleep -Seconds 2
    }
    "after test: adapter $((Get-NetAdapter -Name $wifi).Status), internet: $(Test-Connection 1.1.1.1 -Count 1 -Quiet)"
}

