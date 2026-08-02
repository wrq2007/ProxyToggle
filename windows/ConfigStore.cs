using System;
using System.IO;
using System.Text.Json;

namespace ProxyToggle;

/// <summary>配置持久化：%APPDATA%\ProxyToggle\config.json</summary>
public sealed class AppConfig
{
    public string Ip { get; set; } = "";
    public string Port { get; set; } = "";
    public bool AutoStart { get; set; }

    private static string ConfigDir =>
        Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "ProxyToggle");

    private static string ConfigPath => Path.Combine(ConfigDir, "config.json");

    public static AppConfig Load()
    {
        try
        {
            if (File.Exists(ConfigPath))
            {
                return JsonSerializer.Deserialize<AppConfig>(File.ReadAllText(ConfigPath)) ?? new AppConfig();
            }
        }
        catch
        {
            // 配置损坏时使用默认值
        }
        return new AppConfig();
    }

    public void Save()
    {
        try
        {
            Directory.CreateDirectory(ConfigDir);
            File.WriteAllText(ConfigPath,
                JsonSerializer.Serialize(this, new JsonSerializerOptions { WriteIndented = true }));
        }
        catch
        {
            // 忽略写入失败
        }
    }
}
