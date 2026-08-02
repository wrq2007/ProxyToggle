using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace ProxyToggle;

/// <summary>
/// 通过 WinINET 接口读写 Windows 系统代理（HKCU，无需管理员权限）。
/// 原理与 macOS 版一致：把系统 HTTP/HTTPS 代理指向局域网内的手机（Every Proxy）。
/// </summary>
public static class ProxyManager
{
    private const int INTERNET_OPTION_PER_CONNECTION_OPTION = 75;
    private const int INTERNET_OPTION_SETTINGS_CHANGED = 39;
    private const int INTERNET_OPTION_REFRESH = 37;

    private const int INTERNET_PER_CONN_OPTION_PROXY_ENABLE = 2;
    private const int INTERNET_PER_CONN_OPTION_PROXY_SERVER = 3;
    private const int INTERNET_PER_CONN_OPTION_PROXY_BYPASS = 4;

    public sealed class ProxyStatus
    {
        public bool Enabled;
        public string Server = "";
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct INTERNET_PER_CONN_OPTION
    {
        public int dwOption;
        public INTERNET_PER_CONN_OPTION_VALUE Value;
    }

    [StructLayout(LayoutKind.Explicit)]
    private struct INTERNET_PER_CONN_OPTION_VALUE
    {
        [FieldOffset(0)] public int dwValue;
        [FieldOffset(0)] public IntPtr pszValue;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct INTERNET_PER_CONN_OPTION_LIST
    {
        public int dwSize;
        public IntPtr pszConnection;
        public int dwOptionCount;
        public int dwOptionError;
        public IntPtr pOptions;
    }

    // 注意：必须用 Unicode 版本（InternetXxxOptionW），否则 pszValue 返回的是
    // ANSI(GBK) 字节流，配合 PtrToStringUni 读取会把 ASCII 代理地址解成乱码。
    [DllImport("wininet.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern bool InternetSetOption(IntPtr hInternet, int dwOption, IntPtr lpBuffer, int dwBufferLength);

    [DllImport("wininet.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern bool InternetQueryOption(IntPtr hInternet, int dwOption, IntPtr lpBuffer, ref int lpdwBufferLength);

    /// <summary>读取当前系统代理状态。</summary>
    public static ProxyStatus GetStatus()
    {
        var status = new ProxyStatus();
        const int optCount = 2;
        int optSize = Marshal.SizeOf<INTERNET_PER_CONN_OPTION>();
        IntPtr optionsPtr = Marshal.AllocCoTaskMem(optSize * optCount);

        try
        {
            Marshal.StructureToPtr(new INTERNET_PER_CONN_OPTION
            {
                dwOption = INTERNET_PER_CONN_OPTION_PROXY_ENABLE,
                Value = new INTERNET_PER_CONN_OPTION_VALUE { dwValue = 0 }
            }, optionsPtr, false);

            Marshal.StructureToPtr(new INTERNET_PER_CONN_OPTION
            {
                dwOption = INTERNET_PER_CONN_OPTION_PROXY_SERVER,
                Value = new INTERNET_PER_CONN_OPTION_VALUE { pszValue = IntPtr.Zero }
            }, optionsPtr + optSize, false);

            var list = new INTERNET_PER_CONN_OPTION_LIST
            {
                dwSize = Marshal.SizeOf<INTERNET_PER_CONN_OPTION_LIST>(),
                pszConnection = IntPtr.Zero,
                dwOptionCount = optCount,
                pOptions = optionsPtr
            };
            IntPtr listPtr = Marshal.AllocCoTaskMem(Marshal.SizeOf(list));
            try
            {
                Marshal.StructureToPtr(list, listPtr, false);
                int bufferLen = Marshal.SizeOf(list);
                if (!InternetQueryOption(IntPtr.Zero, INTERNET_OPTION_PER_CONNECTION_OPTION, listPtr, ref bufferLen))
                {
                    return status;
                }

                var results = new INTERNET_PER_CONN_OPTION[optCount];
                for (int i = 0; i < optCount; i++)
                {
                    results[i] = Marshal.PtrToStructure<INTERNET_PER_CONN_OPTION>(list.pOptions + i * optSize);
                }

                status.Enabled = results[0].Value.dwValue != 0;
                if (results[1].Value.pszValue != IntPtr.Zero)
                {
                    status.Server = Marshal.PtrToStringUni(results[1].Value.pszValue) ?? "";
                    Marshal.FreeCoTaskMem(results[1].Value.pszValue);
                }
            }
            finally
            {
                Marshal.FreeCoTaskMem(listPtr);
            }
        }
        finally
        {
            Marshal.FreeCoTaskMem(optionsPtr);
        }

        return status;
    }

    /// <summary>设置系统代理：enable=true 写入 server（如 192.168.1.100:8080），false 关闭。</summary>
    public static void SetProxy(bool enable, string server)
    {
        int optCount = enable ? 3 : 1;
        int optSize = Marshal.SizeOf<INTERNET_PER_CONN_OPTION>();
        IntPtr optionsPtr = Marshal.AllocCoTaskMem(optSize * optCount);
        var allocatedStrings = new List<IntPtr>();

        try
        {
            IntPtr cursor = optionsPtr;

            void AddIntOption(int option, int value)
            {
                Marshal.StructureToPtr(new INTERNET_PER_CONN_OPTION
                {
                    dwOption = option,
                    Value = new INTERNET_PER_CONN_OPTION_VALUE { dwValue = value }
                }, cursor, false);
                cursor += optSize;
            }

            void AddStringOption(int option, string value)
            {
                IntPtr str = Marshal.StringToCoTaskMemUni(value);
                allocatedStrings.Add(str);
                Marshal.StructureToPtr(new INTERNET_PER_CONN_OPTION
                {
                    dwOption = option,
                    Value = new INTERNET_PER_CONN_OPTION_VALUE { pszValue = str }
                }, cursor, false);
                cursor += optSize;
            }

            if (enable)
            {
                AddIntOption(INTERNET_PER_CONN_OPTION_PROXY_ENABLE, 1);
                AddStringOption(INTERNET_PER_CONN_OPTION_PROXY_SERVER, server);
                AddStringOption(INTERNET_PER_CONN_OPTION_PROXY_BYPASS, "<local>");
            }
            else
            {
                AddIntOption(INTERNET_PER_CONN_OPTION_PROXY_ENABLE, 0);
            }

            var list = new INTERNET_PER_CONN_OPTION_LIST
            {
                dwSize = Marshal.SizeOf<INTERNET_PER_CONN_OPTION_LIST>(),
                pszConnection = IntPtr.Zero,
                dwOptionCount = optCount,
                pOptions = optionsPtr
            };
            IntPtr listPtr = Marshal.AllocCoTaskMem(Marshal.SizeOf(list));
            try
            {
                Marshal.StructureToPtr(list, listPtr, false);
                InternetSetOption(IntPtr.Zero, INTERNET_OPTION_PER_CONNECTION_OPTION, listPtr, Marshal.SizeOf(list));
            }
            finally
            {
                Marshal.FreeCoTaskMem(listPtr);
            }
        }
        finally
        {
            foreach (IntPtr str in allocatedStrings)
            {
                Marshal.FreeCoTaskMem(str);
            }
            Marshal.FreeCoTaskMem(optionsPtr);
        }

        // 通知系统代理设置已变化
        InternetSetOption(IntPtr.Zero, INTERNET_OPTION_SETTINGS_CHANGED, IntPtr.Zero, 0);
        InternetSetOption(IntPtr.Zero, INTERNET_OPTION_REFRESH, IntPtr.Zero, 0);
    }
}
