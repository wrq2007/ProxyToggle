//
//  AppModel.swift
//  ProxyToggle
//

import Foundation
import ServiceManagement

final class AppModel: ObservableObject {

    // MARK: - 运行状态
    @Published var isProxyOn = false
    @Published var currentServer = ""
    @Published var currentPort = ""
    @Published var isWorking = false
    @Published var lastMessage: String?

    /// 供 AppKit 壳调用：点击“设置”时打开设置窗口
    var onOpenSettings: (() -> Void)?
    /// 状态变化时更新菜单栏图标
    var onProxyStateChanged: (() -> Void)?

    // MARK: - 设置（自动持久化到 UserDefaults）
    @Published var proxyIP: String = "" {
        didSet { defaults.set(proxyIP, forKey: Keys.ip) }
    }
    @Published var proxyPort: String = "" {
        didSet { defaults.set(proxyPort, forKey: Keys.port) }
    }
    @Published var selectedService: String = "" {
        didSet {
            defaults.set(selectedService, forKey: Keys.service)
            refreshStatus()
        }
    }
    @Published var launchAtLogin: Bool = false {
        didSet {
            defaults.set(launchAtLogin, forKey: Keys.launchAtLogin)
            applyLaunchAtLogin()
        }
    }

    var services: [String] { ProxyManager.networkServices() }

    var statusText: String {
        isProxyOn ? "已开启 · \(currentServer):\(currentPort)" : "已关闭"
    }

    private let defaults = UserDefaults.standard
    private var timer: Timer?
    private var suppressLaunchObserver = false

    private enum Keys {
        static let ip = "proxyIP"
        static let port = "proxyPort"
        static let service = "proxyService"
        static let launchAtLogin = "launchAtLogin"
    }

    init() {
        let services = ProxyManager.networkServices()
        var service = defaults.string(forKey: Keys.service) ?? ""
        if service.isEmpty || !services.contains(service) {
            service = ProxyManager.defaultService()
        }
        // 初始化阶段阻止 didSet 触发自启注册/注销
        suppressLaunchObserver = true
        proxyIP = defaults.string(forKey: Keys.ip) ?? ""
        proxyPort = defaults.string(forKey: Keys.port) ?? ""
        selectedService = service
        if #available(macOS 13.0, *) {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        } else {
            launchAtLogin = false
        }
        suppressLaunchObserver = false

        refreshStatus()
        startStatusTimer()
    }

    deinit {
        timer?.invalidate()
    }

    // MARK: - 状态刷新

    func refreshStatus() {
        let service = selectedService
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let status = ProxyManager.currentStatus(service: service)
            DispatchQueue.main.async {
                guard let self else { return }
                self.isProxyOn = status.enabled
                self.currentServer = status.server
                self.currentPort = status.port
            }
        }
    }

    private func startStatusTimer() {
        let timer = Timer(timeInterval: 10, repeats: true) { [weak self] _ in
            self?.refreshStatus()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    // MARK: - 开关代理

    func toggleProxy() {
        guard !isWorking else { return }
        guard validateSettings() else {
            lastMessage = "⚠️ 请先在设置中填写有效的 IP 和端口（1–65535）"
            onOpenSettings?()
            return
        }
        isWorking = true
        lastMessage = nil
        let service = selectedService
        let ip = proxyIP
        let port = proxyPort
        let targetEnabled = !isProxyOn

        ProxyManager.setProxy(service: service, ip: ip, port: port, enabled: targetEnabled) { [weak self] success in
            guard let self else { return }
            self.isWorking = false
            if success {
                self.lastMessage = targetEnabled
                    ? "🌐 代理已开启 → \(ip):\(port)"
                    : "🔒 代理已关闭"
            } else {
                self.lastMessage = "❌ 操作失败或已取消"
            }
            self.refreshStatus()
        }
    }

    private func validateSettings() -> Bool {
        let ip = proxyIP.trimmingCharacters(in: .whitespaces)
        guard !ip.isEmpty, let portValue = Int(proxyPort), (1...65535).contains(portValue) else {
            return false
        }
        return true
    }

    // MARK: - 开机自启

    private func applyLaunchAtLogin() {
        guard #available(macOS 13.0, *), !suppressLaunchObserver else { return }
        suppressLaunchObserver = true
        defer { suppressLaunchObserver = false }
        do {
            if launchAtLogin {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            let actual = SMAppService.mainApp.status == .enabled
            if launchAtLogin != actual {
                lastMessage = "⚠️ 开机自启设置失败：请把 App 移到「应用程序」文件夹后重试"
                launchAtLogin = actual
            }
        }
    }
}
