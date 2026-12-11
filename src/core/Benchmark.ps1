# lagk3u optimizer - system snapshot (runs in a background runspace)
# Measures real numbers through language-independent WMI classes and takes a
# screenshot of Task Manager. Used to compare BEFORE vs AFTER tweaks.

function Invoke-L3Snapshot {
    param([string]$Label, [string]$OutDir)

    Add-Type -AssemblyName System.Drawing
    if (-not ('L3B.Win2' -as [type])) {
        Add-Type -Namespace L3B -Name Win2 -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
[StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
'@
    }
    New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

    # --- CPU / DPC / interrupts straight from the kernel (works even when Windows
    #     performance counters are disabled, as on Atlas). 8 samples, 1 s apart.
    if (-not ('L3B.Perf' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace L3B {
  public static class Perf {
    [StructLayout(LayoutKind.Sequential)]
    struct SPPI { public long Idle; public long Kernel; public long User; public long Dpc; public long Interrupt; public uint InterruptCount; }
    [DllImport("ntdll.dll")] static extern int NtQuerySystemInformation(int cls, IntPtr buf, int len, out int ret);
    // returns { idle, kernel(incl. idle), user, dpc, interrupt, interruptCount } summed over all CPUs
    public static long[] Sample() {
      int n = Environment.ProcessorCount, size = Marshal.SizeOf(typeof(SPPI));
      IntPtr buf = Marshal.AllocHGlobal(size * n);
      try {
        int ret; NtQuerySystemInformation(8, buf, size * n, out ret);
        long[] t = new long[6];
        for (int i = 0; i < n; i++) {
          SPPI p = (SPPI)Marshal.PtrToStructure(new IntPtr(buf.ToInt64() + (long)i * size), typeof(SPPI));
          t[0] += p.Idle; t[1] += p.Kernel; t[2] += p.User; t[3] += p.Dpc; t[4] += p.Interrupt; t[5] += p.InterruptCount;
        }
        return t;
      } finally { Marshal.FreeHGlobal(buf); }
    }
  }
}
'@
    }
    $cpu = @(); $dpc = @(); $intr = @(); $irq = @()
    $prev = [L3B.Perf]::Sample()
    for ($i = 0; $i -lt 8; $i++) {
        Start-Sleep -Milliseconds 1000
        $cur = [L3B.Perf]::Sample()
        $total = ($cur[1] - $prev[1]) + ($cur[2] - $prev[2])
        if ($total -gt 0) {
            $cpu  += 100.0 * ($total - ($cur[0] - $prev[0])) / $total
            $dpc  += 100.0 * ($cur[3] - $prev[3]) / $total
            $intr += 100.0 * ($cur[4] - $prev[4]) / $total
        }
        $irq += [double]($cur[5] - $prev[5])
        $prev = $cur
    }
    $avg = { param($a) if ($a.Count) { [math]::Round((($a | Measure-Object -Average).Average), 2) } else { 0 } }

    $os    = Get-CimInstance Win32_OperatingSystem
    $procs = Get-Process
    $ramUsedGB = [math]::Round((($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1MB), 2)
    $handles   = ($procs | Measure-Object -Property HandleCount -Sum).Sum
    $threads   = ($procs | ForEach-Object { $_.Threads.Count } | Measure-Object -Sum).Sum
    $svcRun    = @(Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Running' }).Count
    $startup   = @(Get-CimInstance Win32_StartupCommand -ErrorAction SilentlyContinue).Count

    # --- ping + jitter to Cloudflare (20 pings)
    $rt = @()
    try { $rt = @(Test-Connection -ComputerName 1.1.1.1 -Count 20 -ErrorAction Stop | ForEach-Object { [double]$_.ResponseTime }) } catch {}
    $ping = 0; $jitter = 0; $loss = 100
    if ($rt.Count) {
        $ping = [math]::Round(($rt | Measure-Object -Average).Average, 1)
        $d = @(); for ($i = 1; $i -lt $rt.Count; $i++) { $d += [math]::Abs($rt[$i] - $rt[$i - 1]) }
        if ($d.Count) { $jitter = [math]::Round(($d | Measure-Object -Average).Average, 1) }
        $loss = [math]::Round((20 - $rt.Count) / 20 * 100, 0)
    }

    # --- Task Manager screenshot
    $png = Join-Path $OutDir "$Label.png"
    $shot = $false
    $shotErr = $null
    try {
        $tm = Get-Process taskmgr -ErrorAction SilentlyContinue | Select-Object -First 1
        $started = $false
        if (-not $tm) { Start-Process taskmgr.exe; $started = $true }
        $hwnd = [IntPtr]::Zero
        for ($i = 0; $i -lt 40 -and $hwnd -eq [IntPtr]::Zero; $i++) {
            Start-Sleep -Milliseconds 250
            $tm = Get-Process taskmgr -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($tm) { $tm.Refresh(); $hwnd = $tm.MainWindowHandle }
        }
        if ($hwnd -ne [IntPtr]::Zero) {
            [void][L3B.Win2]::ShowWindow($hwnd, 9)
            [void][L3B.Win2]::SetForegroundWindow($hwnd)
            Start-Sleep -Milliseconds 1200
            if ($started -and [L3B.Win2]::GetForegroundWindow() -eq $hwnd) {
                # Task Manager opens on Processes; Ctrl+Tab goes to the Performance page.
                # Only when Task Manager really is the active window.
                Add-Type -AssemblyName System.Windows.Forms
                [System.Windows.Forms.SendKeys]::SendWait('^{TAB}')
            }
            Start-Sleep -Seconds 5          # let the graphs fill
            $r = New-Object L3B.Win2+RECT
            [void][L3B.Win2]::GetWindowRect($hwnd, [ref]$r)
            $w = $r.Right - $r.Left; $h = $r.Bottom - $r.Top
            if ($w -gt 50 -and $h -gt 50) {
                # PrintWindow draws Task Manager itself, even if another window covers it
                $bmp = New-Object System.Drawing.Bitmap $w, $h
                $g = [System.Drawing.Graphics]::FromImage($bmp)
                $hdc = $g.GetHdc()
                $ok = [L3B.Win2]::PrintWindow($hwnd, $hdc, 2)
                $g.ReleaseHdc($hdc)
                if ($ok) { $bmp.Save($png, [System.Drawing.Imaging.ImageFormat]::Png); $shot = $true }
                else { $shotErr = 'PrintWindow failed' }
                $g.Dispose(); $bmp.Dispose()
            }
            if ($started) { [void]$tm.CloseMainWindow() }
        } else { $shotErr = 'Task Manager window not found' }
    } catch { $shotErr = $_.Exception.Message }

    $cpuName = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
    $gpuName = (Get-CimInstance Win32_VideoController | Select-Object -ExpandProperty Name) -join ' + '

    $result = [ordered]@{
        Label      = $Label
        Time       = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
        UptimeMin  = [math]::Round(((Get-Date) - $os.LastBootUpTime).TotalMinutes, 0)
        Machine    = [ordered]@{ Cpu = $cpuName.Trim(); Gpu = $gpuName; Os = "$($os.Caption) $($os.BuildNumber)" }
        Screenshot = $(if ($shot) { $png } else { $null })
        ShotError  = $shotErr
        Metrics    = [ordered]@{
            CpuAvg       = & $avg $cpu
            DpcPct       = & $avg $dpc
            InterruptPct = & $avg $intr
            InterruptsPs = [math]::Round((& $avg $irq), 0)
            RamUsedGB    = $ramUsedGB
            Processes    = $procs.Count
            Threads      = [int]$threads
            Handles      = [int]$handles
            Services     = $svcRun
            StartupApps  = $startup
            PingMs       = $ping
            JitterMs     = $jitter
            PacketLoss   = $loss
        }
    }
    $result | ConvertTo-Json -Depth 5 | Set-Content -Path (Join-Path $OutDir "$Label.json") -Encoding UTF8
    [pscustomobject]$result
}
