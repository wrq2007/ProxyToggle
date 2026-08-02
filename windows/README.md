# 代理开关（Windows 版）

macOS 版 [ProxyToggle](https://github.com/wrq2007/ProxyToggle) 的 Windows 移植：
把安卓手机的免费 VPN 变成电脑的“梯子”，托盘常驻，一键切换 Windows 系统代理。

## 原理

与 macOS 版完全相同：Android 手机安装 **Every Proxy** 开启 VPN 后，手机就是一台
局域网代理服务器。本程序把 Windows 的系统代理（HTTP/HTTPS）一键指向手机
（IP:端口），同一局域网下电脑即可通过手机上网。

Windows 的系统代理存在注册表
`HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings`，程序通过
WinINET 的 `InternetSetOption` / `InternetQueryOption` 读写。与 macOS 版不同，
**修改当前用户的代理不需要管理员权限**，开关时不会弹出 UAC 或密码框。

## 功能

- 托盘常驻，图标随状态变化：绿色 = 已开启，灰色带斜杠 = 已关闭
- 右键托盘图标一键开启 / 关闭代理（同时作用于 HTTP 与 HTTPS）
- 设置窗口可修改代理 IP、端口、开机自启
- 状态每 10 秒自动刷新
- 单文件绿色版，内置 .NET 8 运行时，无需安装任何依赖

## 使用

1. Android 手机安装 **Every Proxy**，开启 VPN
2. **Every Proxy 里请开启 HTTP / HTTPS 代理服务**（不要开成 SOCKS），
   记下手机显示的 IP 和端口
3. 电脑与手机连接**同一个局域网**
4. 双击运行 `ProxyToggle.exe`，右键托盘图标 → 「设置…」填入手机 IP 和端口
5. 右键托盘图标 → 「开启代理」/「关闭代理」
6. 需要开机自启：设置里勾选即可（写入 HKCU Run，无需管理员权限）

> 首次运行 SmartScreen 可能提示“未知发布者”，点「更多信息」→「仍要运行」即可
> （本地构建，未做代码签名）。

## 说明

- 系统代理对使用系统代理设置的程序生效（浏览器、多数网络软件）；
  少数不读系统代理的应用不受影响
- 配置保存在 `%APPDATA%\ProxyToggle\config.json`，卸载时手动删除即可
- 仅 x64（Windows 10 / 11）

## 构建

需要 .NET 8 SDK（其他平台也可交叉编译，如 macOS 上构建 win-x64）：

```bash
dotnet publish -c Release -r win-x64 --self-contained true \
  -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true -o publish
```

产物：`publish/ProxyToggle.exe`
