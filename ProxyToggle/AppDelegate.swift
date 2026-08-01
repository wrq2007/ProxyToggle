//
//  AppDelegate.swift
//  ProxyToggle
//

import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var settingsWindow: NSWindow?
    private var model: AppModel!

    func applicationDidFinishLaunching(_ notification: Notification) {
        model = AppModel()
        model.onOpenSettings = { [weak self] in
            self?.openSettings()
        }
        model.onProxyStateChanged = { [weak self] in
            self?.updateStatusItemIcon()
        }

        setupStatusItem()
        setupPopover()

        // 每次启动都自动弹出面板，确保“打开就有反应”
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.showPopover()
        }
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    /// 双击/再次打开 App 时弹出面板
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        DispatchQueue.main.async { [weak self] in
            self?.showPopover()
        }
        return true
    }

    // MARK: - 状态栏

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            updateStatusItemIcon()
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.toolTip = "代理开关（点击弹出面板）"
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    private func updateStatusItemIcon() {
        guard let button = statusItem?.button else { return }
        // 注意：SF Symbol "network.slash" 在 macOS 13 上不存在，
        // 会渲染成透明占位；wifi / wifi.slash 均可用的成对符号。
        let name = model.isProxyOn ? "wifi" : "wifi.slash"
        let image = NSImage(systemSymbolName: name,
                            accessibilityDescription: model.isProxyOn ? "代理已开启" : "代理已关闭")
        image?.isTemplate = true
        button.image = image
    }

    // MARK: - 弹出面板

    private func setupPopover() {
        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        let hosting = NSHostingController(rootView: PopoverView().environmentObject(model))
        hosting.sizingOptions = .preferredContentSize
        popover.contentViewController = hosting
    }

    @objc private func togglePopover(_ sender: Any?) {
        if popover.isShown {
            popover.performClose(nil)
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        model.refreshStatus()
        guard let button = statusItem?.button, !popover.isShown else { return }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    // MARK: - 设置窗口

    private func openSettings() {
        popover.performClose(nil)
        if settingsWindow == nil {
            let hosting = NSHostingController(rootView: SettingsView().environmentObject(model))
            let window = NSWindow(contentViewController: hosting)
            window.title = "代理开关 - 设置"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.setContentSize(NSSize(width: 420, height: 360))
            window.center()
            settingsWindow = window
        }
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
