using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace ProxyToggle;

/// <summary>托盘常驻程序（对应 macOS 版的菜单栏 App）。</summary>
public sealed class TrayApp : ApplicationContext
{
    private readonly NotifyIcon _notifyIcon;
    private readonly AppConfig _config = AppConfig.Load();
    private readonly System.Windows.Forms.Timer _statusTimer;
    private readonly ContextMenuStrip _menu = new();
    private readonly ToolStripMenuItem _statusItem;
    private readonly ToolStripMenuItem _toggleItem;
    private SettingsForm? _settingsForm;
    private bool _proxyOn;
    private bool _exiting;
    private Icon? _currentIcon;

    public TrayApp()
    {
        _statusItem = new ToolStripMenuItem("状态：读取中…") { Enabled = false };
        _toggleItem = new ToolStripMenuItem("开启代理") { Font = new Font("Microsoft YaHei UI", 9F, FontStyle.Bold) };
        _toggleItem.Click += (_, _) => ToggleProxy();

        var settingsItem = new ToolStripMenuItem("设置…");
        settingsItem.Click += (_, _) => OpenSettings();

        var quitItem = new ToolStripMenuItem("退出");
        quitItem.Click += (_, _) => ExitApp();

        _menu.Items.Add(_statusItem);
        _menu.Items.Add(new ToolStripSeparator());
        _menu.Items.Add(_toggleItem);
        _menu.Items.Add(settingsItem);
        _menu.Items.Add(new ToolStripSeparator());
        _menu.Items.Add(quitItem);
        _menu.Opening += (_, _) => RefreshStatus();

        _notifyIcon = new NotifyIcon
        {
            ContextMenuStrip = _menu,
            Text = "代理开关",
            Visible = true
        };
        _notifyIcon.DoubleClick += (_, _) => OpenSettings();
        UpdateIcon();

        RefreshStatus();
        _statusTimer = new System.Windows.Forms.Timer { Interval = 10_000 };
        _statusTimer.Tick += (_, _) => RefreshStatus();
        _statusTimer.Start();
    }

    private string ProxyServer => $"{_config.Ip}:{_config.Port}";

    private void RefreshStatus()
    {
        // 退出过程中各回调（Timer.Tick / 菜单 Opening / 设置窗口 FormClosed）
        // 仍可能触发，此时托盘图标已销毁，直接跳过避免访问已释放对象。
        if (_exiting)
        {
            return;
        }

        var status = ProxyManager.GetStatus();
        _proxyOn = status.Enabled;
        _statusItem.Text = status.Enabled
            ? $"状态：已开启（{status.Server}）"
            : "状态：已关闭";
        _toggleItem.Text = status.Enabled ? "关闭代理" : "开启代理";
        // NotifyIcon.Text 有 63 字符上限，超长会抛 ArgumentException，需截断
        _notifyIcon.Text = Truncate(status.Enabled
            ? $"代理开关：已开启 → {status.Server}"
            : "代理开关：已关闭", 63);
        UpdateIcon();
    }

    private static string Truncate(string value, int maxLength)
        => value.Length <= maxLength ? value : value.Substring(0, maxLength);

    private void ToggleProxy()
    {
        if (_config.Ip.Length == 0 || _config.Port.Length == 0)
        {
            _notifyIcon.ShowBalloonTip(2500, "代理开关",
                "请先在「设置」里填写手机的代理 IP 和端口。", ToolTipIcon.Warning);
            OpenSettings();
            return;
        }

        bool target = !_proxyOn;
        ProxyManager.SetProxy(target, ProxyServer);
        RefreshStatus();
        _notifyIcon.ShowBalloonTip(2000, "代理开关",
            target ? $"代理已开启 → {ProxyServer}" : "代理已关闭", ToolTipIcon.Info);
    }

    private void OpenSettings()
    {
        if (_settingsForm is { IsDisposed: false })
        {
            _settingsForm.Activate();
            return;
        }

        _settingsForm = new SettingsForm(_config);
        _settingsForm.FormClosed += (_, _) =>
        {
            RefreshStatus();
            _settingsForm = null;
        };
        _settingsForm.Show();
    }

    private void ExitApp()
    {
        _exiting = true;
        _statusTimer.Stop();

        // 先关闭设置窗口：其 FormClosed 回调会刷新状态，而此时托盘图标仍有效，
        // 配合 _exiting 标志不会再访问托盘，避免 Application.Exit() 阶段触发 NRE。
        if (_settingsForm is { IsDisposed: false })
        {
            _settingsForm.Close();
        }

        // 再移除并释放托盘图标
        _notifyIcon.Visible = false;
        _notifyIcon.Icon = null;
        _notifyIcon.Dispose();
        if (_currentIcon != null)
        {
            DestroyIcon(_currentIcon.Handle);
            _currentIcon = null;
        }

        Application.Exit();
    }

    private void UpdateIcon()
    {
        var newIcon = CreateIcon(_proxyOn);
        _notifyIcon.Icon = newIcon;
        DestroyIcon(_currentIcon?.Handle ?? IntPtr.Zero);
        _currentIcon = newIcon;
    }

    private static Icon CreateIcon(bool enabled)
    {
        using var bmp = new Bitmap(32, 32);
        using (var g = Graphics.FromImage(bmp))
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.Clear(Color.Transparent);
            using var bg = new SolidBrush(enabled
                ? Color.FromArgb(46, 160, 67)
                : Color.FromArgb(130, 130, 130));
            g.FillEllipse(bg, 1, 1, 30, 30);
            using var pen = new Pen(Color.White, 3f);
            g.DrawArc(pen, 6, 5, 20, 20, 200, 140);
            g.DrawArc(pen, 10, 0, 12, 12, 200, 140);
            using var dot = new SolidBrush(Color.White);
            g.FillEllipse(dot, 13, 13, 6, 6);
            if (!enabled)
            {
                using var slash = new Pen(Color.White, 3f);
                g.DrawLine(slash, 5, 5, 27, 27);
            }
        }
        return Icon.FromHandle(bmp.GetHicon());
    }

    [DllImport("user32.dll")]
    private static extern bool DestroyIcon(IntPtr handle);
}
