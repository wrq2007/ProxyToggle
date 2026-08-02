using System;
using System.Threading;
using System.Windows.Forms;

namespace ProxyToggle;

internal static class Program
{
    private const string MutexName = "ProxyToggle.Windows.SingleInstance";

    [STAThread]
    private static void Main()
    {
        using var mutex = new Mutex(true, MutexName, out bool createdNew);
        if (!createdNew)
        {
            MessageBox.Show("代理开关已在运行，请查看系统托盘。", "代理开关",
                MessageBoxButtons.OK, MessageBoxIcon.Information);
            return;
        }

        ApplicationConfiguration.Initialize();
        Application.Run(new TrayApp());
    }
}
