using System;
using System.Drawing;
using System.Windows.Forms;

namespace ProxyToggle;

public sealed class SettingsForm : Form
{
    private readonly TextBox _ipBox = new() { PlaceholderText = "例如 192.168.1.100" };
    private readonly TextBox _portBox = new() { PlaceholderText = "例如 8080" };
    private readonly CheckBox _autoStartCheck = new() { Text = "开机自动启动" };
    private readonly Label _hintLabel;
    private readonly AppConfig _config;

    public SettingsForm(AppConfig config)
    {
        _config = config;
        Text = "代理开关 - 设置";
        FormBorderStyle = FormBorderStyle.FixedDialog;
        MaximizeBox = false;
        MinimizeBox = false;
        ShowInTaskbar = true;
        StartPosition = FormStartPosition.CenterScreen;
        ClientSize = new Size(420, 300);
        MinimumSize = new Size(420, 300);
        AutoScaleMode = AutoScaleMode.Dpi;
        Font = new Font("Microsoft YaHei UI", 9F);

        _ipBox.Text = config.Ip;
        _portBox.Text = config.Port;
        _autoStartCheck.Checked = config.AutoStart;
        _hintLabel = new Label
        {
            Text = "手机端 Every Proxy 请开启 HTTP/HTTPS 代理服务，端口以手机显示为准。",
            AutoSize = false,
            Dock = DockStyle.Fill,
            Margin = new Padding(0, 6, 0, 6),
            ForeColor = Color.Gray
        };

        var ipLabel = new Label { Text = "代理 IP：", AutoSize = true };
        var portLabel = new Label { Text = "端口：", AutoSize = true };
        var saveBtn = new Button { Text = "保存", DialogResult = DialogResult.OK, Size = new Size(90, 30) };
        var cancelBtn = new Button { Text = "取消", DialogResult = DialogResult.Cancel, Size = new Size(90, 30) };
        AcceptButton = saveBtn;
        CancelButton = cancelBtn;
        saveBtn.Click += (_, _) => SaveAndClose();

        var layout = new TableLayoutPanel
        {
            Dock = DockStyle.Fill,
            ColumnCount = 2,
            RowCount = 6,
            Padding = new Padding(16),
            ColumnStyles = {
                new ColumnStyle(SizeType.Absolute, 90),
                new ColumnStyle(SizeType.Percent, 100)
            },
            RowStyles = {
                new RowStyle(SizeType.AutoSize),
                new RowStyle(SizeType.AutoSize),
                new RowStyle(SizeType.AutoSize),
                new RowStyle(SizeType.Absolute, 46),
                new RowStyle(SizeType.Percent, 100),
                new RowStyle(SizeType.AutoSize)
            }
        };
        layout.Controls.Add(ipLabel, 0, 0);
        layout.Controls.Add(_ipBox, 1, 0);
        layout.Controls.Add(portLabel, 0, 1);
        layout.Controls.Add(_portBox, 1, 1);
        layout.Controls.Add(_autoStartCheck, 1, 2);
        layout.Controls.Add(_hintLabel, 1, 3);
        layout.SetColumnSpan(_hintLabel, 1);

        var btnPanel = new FlowLayoutPanel { Dock = DockStyle.Fill, FlowDirection = FlowDirection.RightToLeft };
        btnPanel.Controls.Add(saveBtn);
        btnPanel.Controls.Add(cancelBtn);
        layout.Controls.Add(btnPanel, 0, 5);
        layout.SetColumnSpan(btnPanel, 2);

        Controls.Add(layout);
    }

    private void SaveAndClose()
    {
        string ip = _ipBox.Text.Trim();
        string port = _portBox.Text.Trim();
        if (ip.Length == 0 || !int.TryParse(port, out int p) || p < 1 || p > 65535)
        {
            MessageBox.Show("请填写有效的 IP 和端口（1–65535）。", "代理开关",
                MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return;
        }

        _config.Ip = ip;
        _config.Port = port;
        _config.AutoStart = _autoStartCheck.Checked;
        _config.Save();
        AutoStart.Apply(_config.AutoStart);
        DialogResult = DialogResult.OK;
        Close();
    }
}
