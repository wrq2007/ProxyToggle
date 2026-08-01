//
//  ProxyManager.swift
//  ProxyToggle
//
//  封装 networksetup 的代理查询与切换逻辑（原理与 toggle_proxy.command 一致）
//

import Foundation

enum ProxyManager {

    struct ProxyStatus {
        var enabled: Bool
        var server: String
        var port: String
    }

    /// 列出所有启用的网络服务（排除以 * 开头的停用服务）
    static func networkServices() -> [String] {
        guard let output = run("/usr/sbin/networksetup", ["-listallnetworkservices"]) else {
            return []
        }
        return output.split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("*") }
    }

    /// 默认服务：优先 Wi-Fi，否则取第一个可用服务
    static func defaultService() -> String {
        let services = networkServices()
        if let wifi = services.first(where: { $0.localizedCaseInsensitiveContains("wi-fi") }) {
            return wifi
        }
        return services.first ?? "Wi-Fi"
    }

    /// 查询 HTTP 代理当前状态
    /// 与脚本一致：只有 Enabled=Yes 且 Server 非空才认为代理真正开启
    static func currentStatus(service: String) -> ProxyStatus {
        guard let output = run("/usr/sbin/networksetup", ["-getwebproxy", service]) else {
            return ProxyStatus(enabled: false, server: "", port: "")
        }
        var enabled = false
        var server = ""
        var port = ""
        for line in output.split(separator: "\n") {
            let parts = line.split(separator: ":", maxSplits: 1).map {
                $0.trimmingCharacters(in: .whitespaces)
            }
            guard parts.count == 2 else { continue }
            switch parts[0] {
            case "Enabled": enabled = (parts[1] == "Yes")
            case "Server": server = parts[1]
            case "Port": port = parts[1]
            default: break
            }
        }
        return ProxyStatus(enabled: enabled && !server.isEmpty, server: server, port: port)
    }

    /// 开启/关闭代理（同时控制 HTTP 与 HTTPS），通过 osascript 请求管理员权限执行。
    /// 成功时回调 true；用户取消或失败时回调 false（在主线程回调）。
    static func setProxy(service: String, ip: String, port: String, enabled: Bool,
                         completion: @escaping (_ success: Bool) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let command: String
            if enabled {
                command = """
                /usr/sbin/networksetup -setwebproxy \(shellQuote(service)) \(shellQuote(ip)) \(shellQuote(port))
                /usr/sbin/networksetup -setsecurewebproxy \(shellQuote(service)) \(shellQuote(ip)) \(shellQuote(port))
                """
            } else {
                command = """
                /usr/sbin/networksetup -setwebproxystate \(shellQuote(service)) off
                /usr/sbin/networksetup -setsecurewebproxystate \(shellQuote(service)) off
                """
            }

            // 写入临时脚本再以管理员身份执行，避免 AppleScript 引号嵌套问题（与原脚本思路一致）
            let tmpURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("proxy_toggle_\(UUID().uuidString).sh")
            let script = "#!/bin/bash\n\(command)\n"
            do {
                try script.write(to: tmpURL, atomically: true, encoding: .utf8)
                try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tmpURL.path)
            } catch {
                DispatchQueue.main.async { completion(false) }
                return
            }

            let appleScript = "do shell script \"bash \(shellQuote(tmpURL.path))\" with administrator privileges"
            let ok = (run("/usr/bin/osascript", ["-e", appleScript]) != nil)
            try? FileManager.default.removeItem(at: tmpURL)
            DispatchQueue.main.async { completion(ok) }
        }
    }

    // MARK: - Private

    private static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    @discardableResult
    private static func run(_ executablePath: String, _ arguments: [String]) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executablePath)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            return String(data: data, encoding: .utf8)
        } catch {
            return nil
        }
    }
}
