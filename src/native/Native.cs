using System;
using System.Runtime.InteropServices;
namespace L3 {
  public static class Native {
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  }
}
namespace L3W {
  public static class Wall {
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int SystemParametersInfo(int a, int b, string c, int d);
  }
}
namespace L3M {
  public static class Spi {
    [DllImport("user32.dll")] public static extern bool SystemParametersInfo(int a, int b, int[] c, int d);
    [DllImport("user32.dll")] public static extern bool SystemParametersInfo(int a, int b, IntPtr c, int d);
  }
}
namespace L3P {
  public static class Power {
    [DllImport("powrprof.dll")] static extern uint CallNtPowerInformation(int level, IntPtr inBuf, uint inLen, [Out] byte[] outBuf, uint outLen);
    // PROCESSOR_POWER_INFORMATION per CPU: Number, MaxMhz, CurrentMhz, MhzLimit, MaxIdleState, CurrentIdleState
    // returns { maxMhz, lowest MhzLimit across CPUs }
    public static uint[] Cpu() {
      int n = Environment.ProcessorCount; byte[] b = new byte[24 * n];
      CallNtPowerInformation(11, IntPtr.Zero, 0, b, (uint)b.Length);
      uint max = BitConverter.ToUInt32(b, 4), lim = uint.MaxValue;
      for (int i = 0; i < n; i++) { uint l = BitConverter.ToUInt32(b, i * 24 + 12); if (l < lim) lim = l; }
      return new uint[] { max, lim };
    }
  }
}
