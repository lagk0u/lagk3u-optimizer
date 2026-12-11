using System;
using System.Runtime.InteropServices;
namespace L3N {
  public static class Drs {
    [DllImport("nvapi64.dll", EntryPoint = "nvapi_QueryInterface", CallingConvention = CallingConvention.Cdecl)]
    static extern IntPtr QI(uint id);

    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int InitD();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int SessD(out IntPtr s);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int S1D(IntPtr s);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int ProfD(IntPtr s, out IntPtr p);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int GetD(IntPtr s, IntPtr p, uint id, IntPtr setting);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int SetD(IntPtr s, IntPtr p, IntPtr setting);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int ResetD(IntPtr s, IntPtr p, uint id);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int NameD(uint id, IntPtr name);

    static T F<T>(uint id) where T : class {
      IntPtr p = QI(id);
      if (p == IntPtr.Zero) throw new Exception("NVAPI function 0x" + id.ToString("X8") + " not available");
      return Marshal.GetDelegateForFunctionPointer(p, typeof(T)) as T;
    }

    // NVDRS_SETTING (version 1): 12320 bytes
    const int SIZE = 12320, OFF_ID = 4100, OFF_TYPE = 4104, OFF_PREDEF = 4112, OFF_CUR = 8220;
    const int NOT_FOUND = -160;

    static bool ready = false;
    public static bool Available() {
      try { if (!ready) { if (F<InitD>(0x0150E828)() != 0) return false; ready = true; } return true; }
      catch { return false; }
    }

    static void Check(int st, string what) { if (st != 0) throw new Exception(what + " failed (NVAPI status " + st + ")"); }

    // value = current DWORD, isDefault = driver default (not changed by anyone). value -1 = not set at all
    public static long[] Get(uint settingId) {
      if (!Available()) throw new Exception("NVIDIA driver API not available");
      IntPtr s, p; Check(F<SessD>(0x0694D52E)(out s), "CreateSession");
      IntPtr buf = Marshal.AllocHGlobal(SIZE);
      try {
        Check(F<S1D>(0x375DBD6B)(s), "LoadSettings");
        Check(F<ProfD>(0x617BFF9F)(s, out p), "GetCurrentGlobalProfile");
        for (int i = 0; i < SIZE; i++) Marshal.WriteByte(buf, i, 0);
        Marshal.WriteInt32(buf, 0, SIZE | (1 << 16));
        int st = F<GetD>(0x73BF8338)(s, p, settingId, buf);
        if (st == NOT_FOUND) return new long[] { -1, 1 };
        Check(st, "GetSetting");
        return new long[] { (uint)Marshal.ReadInt32(buf, OFF_CUR), Marshal.ReadInt32(buf, OFF_PREDEF) };
      } finally { Marshal.FreeHGlobal(buf); F<S1D>(0xDAD9CFF8)(s); }
    }

    public static void Set(uint settingId, uint value) {
      if (!Available()) throw new Exception("NVIDIA driver API not available");
      IntPtr s, p; Check(F<SessD>(0x0694D52E)(out s), "CreateSession");
      IntPtr buf = Marshal.AllocHGlobal(SIZE);
      try {
        Check(F<S1D>(0x375DBD6B)(s), "LoadSettings");
        Check(F<ProfD>(0x617BFF9F)(s, out p), "GetCurrentGlobalProfile");
        for (int i = 0; i < SIZE; i++) Marshal.WriteByte(buf, i, 0);
        Marshal.WriteInt32(buf, 0, SIZE | (1 << 16));
        Marshal.WriteInt32(buf, OFF_ID, (int)settingId);
        Marshal.WriteInt32(buf, OFF_TYPE, 0);              // NVDRS_DWORD_TYPE
        Marshal.WriteInt32(buf, OFF_CUR, (int)value);
        Check(F<SetD>(0x577DD202)(s, p, buf), "SetSetting");
        Check(F<S1D>(0xFCBC7E14)(s), "SaveSettings");
      } finally { Marshal.FreeHGlobal(buf); F<S1D>(0xDAD9CFF8)(s); }
    }

    public static void Reset(uint settingId) {
      IntPtr s, p; Check(F<SessD>(0x0694D52E)(out s), "CreateSession");
      try {
        Check(F<S1D>(0x375DBD6B)(s), "LoadSettings");
        Check(F<ProfD>(0x617BFF9F)(s, out p), "GetCurrentGlobalProfile");
        int st = F<ResetD>(0x53F0381E)(s, p, settingId);
        if (st != 0 && st != NOT_FOUND) Check(st, "RestoreDefault");
        Check(F<S1D>(0xFCBC7E14)(s), "SaveSettings");
      } finally { F<S1D>(0xDAD9CFF8)(s); }
    }

    public static string Name(uint settingId) {
      if (!Available()) return null;
      IntPtr buf = Marshal.AllocHGlobal(4096);
      try {
        for (int i = 0; i < 4096; i++) Marshal.WriteByte(buf, i, 0);
        if (F<NameD>(0xD61CBE6E)(settingId, buf) != 0) return null;
        return Marshal.PtrToStringUni(buf);
      } finally { Marshal.FreeHGlobal(buf); }
    }
  }
}
