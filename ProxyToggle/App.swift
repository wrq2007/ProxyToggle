//
//  App.swift
//  ProxyToggle
//

import SwiftUI

@main
struct ProxyToggleApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // 菜单栏应用只需要 AppDelegate 里的 NSStatusItem，
        // Settings 场景仅用于让 SwiftUI 生命周期正常运转。
        Settings {
            EmptyView()
        }
    }
}
