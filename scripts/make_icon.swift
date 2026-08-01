// 生成 App 图标：渐变圆角底 + 白色 network 符号
// 用法: swift make_icon.swift <输出.png>

import AppKit

let size = NSSize(width: 1024, height: 1024)
let image = NSImage(size: size)
image.lockFocus()

// 背景渐变
let gradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.10, green: 0.35, blue: 0.72, alpha: 1.0),
    NSColor(calibratedRed: 0.22, green: 0.58, blue: 0.92, alpha: 1.0)
])!
let path = NSBezierPath(roundedRect: NSRect(origin: .zero, size: size),
                        xRadius: 224, yRadius: 224)
gradient.draw(in: path, angle: -60)

// 白色 network 符号
if let base = NSImage(systemSymbolName: "network", accessibilityDescription: nil) {
    let config = NSImage.SymbolConfiguration(pointSize: 560, weight: .medium)
        .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
    if let symbol = base.withSymbolConfiguration(config) {
        let symbolSize = NSSize(width: 560, height: 560)
        let rect = NSRect(x: (1024 - symbolSize.width) / 2,
                          y: (1024 - symbolSize.height) / 2,
                          width: symbolSize.width,
                          height: symbolSize.height)
        symbol.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
    }
}

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    FileHandle.standardError.write(Data("icon render failed\n".utf8))
    exit(1)
}

let outURL = URL(fileURLWithPath: CommandLine.arguments[1])
try! png.write(to: outURL)
print("icon written: \(outURL.path)")
