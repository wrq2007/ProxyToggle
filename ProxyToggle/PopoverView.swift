//
//  PopoverView.swift
//  ProxyToggle
//

import AppKit
import SwiftUI

struct PopoverView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 12) {
            VStack(spacing: 4) {
                Text(model.isProxyOn ? "代理已开启" : "代理已关闭")
                    .font(.headline)
                    .foregroundColor(model.isProxyOn ? .green : .secondary)
                Text(model.statusText)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text("服务：\(model.selectedService)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .padding(.top, 4)

            Button {
                model.toggleProxy()
            } label: {
                HStack(spacing: 8) {
                    if model.isWorking {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: model.isProxyOn ? "lock.shield" : "globe")
                    }
                    Text(model.isProxyOn ? "关闭代理" : "开启代理")
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(model.isProxyOn ? .orange : .green)
            .disabled(model.isWorking)

            if let message = model.lastMessage {
                Text(message)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }

            Divider()

            HStack {
                Button("设置…") {
                    model.onOpenSettings?()
                }
                Spacer()
                Button("退出") {
                    NSApp.terminate(nil)
                }
            }
            .controlSize(.small)
        }
        .padding(16)
        .frame(width: 300)
        .onAppear { model.refreshStatus() }
    }
}
