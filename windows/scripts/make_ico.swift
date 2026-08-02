// 生成 Windows .ico（与 macOS 版同一套视觉：蓝色圆角 + network 符号）
// 用法: swift make_ico.swift <输出.ico>

import AppKit

// MARK: - 小端写入

func le16(_ v: Int) -> Data { withUnsafeBytes(of: UInt16(v)) { Data($0) } }
func le32(_ v: Int) -> Data { withUnsafeBytes(of: UInt32(v)) { Data($0) } }

// MARK: - 渲染 256 主图

let master = NSImage(size: NSSize(width: 256, height: 256))
master.lockFocus()
let gradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.10, green: 0.35, blue: 0.72, alpha: 1.0),
    NSColor(calibratedRed: 0.22, green: 0.58, blue: 0.92, alpha: 1.0)
])!
let bgPath = NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: 256, height: 256),
                          xRadius: 56, yRadius: 56)
gradient.draw(in: bgPath, angle: -60)
if let base = NSImage(systemSymbolName: "network", accessibilityDescription: nil) {
    let config = NSImage.SymbolConfiguration(pointSize: 140, weight: .medium)
        .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
    if let symbol = base.withSymbolConfiguration(config) {
        symbol.draw(in: NSRect(x: 58, y: 58, width: 140, height: 140),
                    from: .zero, operation: .sourceOver, fraction: 1.0)
    }
}
master.unlockFocus()

guard let masterTiff = master.tiffRepresentation,
      let masterRep = NSBitmapImageRep(data: masterTiff) else {
    FileHandle.standardError.write(Data("render failed\n".utf8))
    exit(1)
}

// MARK: - 缩放到指定尺寸

func rep(at size: Int) -> NSBitmapImageRep? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: size * 4, bitsPerPixel: 32
    ) else { return nil }
    let ctx = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current = ctx
    masterRep.draw(in: NSRect(x: 0, y: 0, width: size, height: size),
                   from: NSRect(origin: .zero, size: masterRep.size),
                   operation: .copy, fraction: 1.0, respectFlipped: false, hints: nil)
    ctx?.flushGraphics()
    NSGraphicsContext.current = nil
    return rep
}

// MARK: - RGBA -> BGRA bottom-up + AND 掩码

func bmpData(rep: NSBitmapImageRep, size: Int) -> Data {
    let w = size, h = size
    let stride = w * 4
    var raw = Data(count: stride * h + ((w + 31) / 32) * 4 * h)
    var offset = 0

    guard let src = rep.bitmapData else { return Data() }
    // NSBitmapImageRep 内存为 RGBA 逐行，BMP 需要 BGRA 且自底向上
    for y in 0..<h {
        let srcRow = (h - 1 - y) * stride
        for x in 0..<w {
            let i = srcRow + x * 4
            raw[offset + 0] = src[i + 2]  // B
            raw[offset + 1] = src[i + 1]  // G
            raw[offset + 2] = src[i + 0]  // R
            raw[offset + 3] = src[i + 3]  // A
            offset += 4
        }
    }
    // AND 掩码：全部 0（不透明），行按 32 位对齐
    let maskRowBytes = (w + 31) / 32 * 4
    offset += maskRowBytes * h
    _ = offset
    return raw
}

// MARK: - 组装 ICO

let sizes = [16, 24, 32, 48, 64, 128, 256]
var blobs: [(size: Int, data: Data)] = []

for size in sizes {
    guard let r = rep(at: size) else { continue }
    let pixels = bmpData(rep: r, size: size)
    let maskRowBytes = (size + 31) / 32 * 4

    var header = Data()
    header.append(le32(40))                       // biSize
    header.append(le32(size))                     // biWidth
    header.append(le32(size * 2))                 // biHeight (XOR+AND)
    header.append(le16(1))                        // biPlanes
    header.append(le16(32))                       // biBitCount
    header.append(le32(0))                        // biCompression
    header.append(le32(size * size * 4 + maskRowBytes * size)) // biSizeImage
    header.append(Data(count: 16))                // 其余为 0

    var blob = Data()
    blob.append(header)
    blob.append(pixels)
    blobs.append((size, blob))
}

var ico = Data()
ico.append(le16(0))                               // reserved
ico.append(le16(1))                               // type: icon
ico.append(le16(blobs.count))                     // count

var offset = 6 + blobs.count * 16
for (size, blob) in blobs {
    ico.append(UInt8(size >= 256 ? 0 : size))     // width (0=256)
    ico.append(UInt8(size >= 256 ? 0 : size))     // height
    ico.append(0)                                 // palette
    ico.append(0)                                 // reserved
    ico.append(le16(1))                           // planes
    ico.append(le16(32))                          // bitcount
    ico.append(le32(blob.count))                  // bytesInRes
    ico.append(le32(offset))                      // imageOffset
    offset += blob.count
}
for (_, blob) in blobs {
    ico.append(blob)
}

let out = URL(fileURLWithPath: CommandLine.arguments[1])
try! ico.write(to: out)
print("ico written: \(out.path) (\(blobs.count) sizes, \(ico.count) bytes)")
