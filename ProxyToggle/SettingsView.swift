//
//  SettingsView.swift
//  ProxyToggle
//

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("网络服务") {
                    Picker("代理作用的网络服务", selection: $model.selectedService) {
                        ForEach(model.services, id: \.self) { name in
                            Text(name).tag(name)
                        }
                    }
                    if model.services.isEmpty {
                        Text("未检测到可用网络服务")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Section {
                    TextField("例如 192.168.1.100", text: $model.proxyIP)
                        .textFieldStyle(.roundedBorder)
                    TextField("例如 8080", text: $model.proxyPort)
                        .textFieldStyle(.roundedBorder)
                } header: {
                    Text("代理服务器")
                } footer: {
                    Text("手机端 Every Proxy 请开启 HTTP/HTTPS 代理服务，端口以手机显示为准；修改后点击菜单栏的开关按钮即会应用")
                }

                Section {
                    Toggle("开机自动启动", isOn: $model.launchAtLogin)
                } header: {
                    Text("开机启动")
                } footer: {
                    Text("需要把 App 放入「应用程序」文件夹才能生效")
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Text("当前状态：\(model.isProxyOn ? "已开启" : "已关闭")")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Button("完成") {
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(12)
        }
        .frame(width: 420, height: 360)
        .onAppear { model.refreshStatus() }
    }
}
