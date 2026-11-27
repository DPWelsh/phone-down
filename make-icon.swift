// make-icon.swift: draws AppIcon.icns in the Scandalous AI logomark's style: white tile, red corner brackets,
// and a pixel phone (the find) on the same 64-unit grid the logomark's S uses, one red cell on its left edge.
//   swift make-icon.swift && iconutil -c icns AppIcon.iconset -o AppIcon.icns && rm -rf AppIcon.iconset
import AppKit

let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let set = here.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: set)
try! FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)

let ink = NSColor(red: 0x0B / 255, green: 0x0B / 255, blue: 0x0C / 255, alpha: 1)
let find = NSColor(red: 0xE5 / 255, green: 0x32 / 255, blue: 0x2D / 255, alpha: 1)

// 5 x 9 cells of 64 units, centred where the logomark's S sits.
let phone = ["11111", "20101", "10001", "10001", "10001", "10001", "10001", "10001", "11111"]

func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.shouldAntialias = false // crisp pixel edges, like the logomark's crispEdges
    let s = CGFloat(px) / 1024
    // SVG coordinates (y down) to AppKit (y up).
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect {
        NSRect(x: x * s, y: (1024 - y - h) * s, width: w * s, height: h * s)
    }
    // macOS icon grid: the tile is 824 units inset 100, so scale the logomark's 1024 artwork into it.
    let inset: CGFloat = 100, k: CGFloat = 824 / 1024
    func art(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect { rect(inset + x * k, inset + y * k, w * k, h * k) }

    NSGraphicsContext.current?.shouldAntialias = true
    NSColor.white.setFill()
    NSBezierPath(roundedRect: art(0, 0, 1024, 1024), xRadius: 224 * k * s, yRadius: 224 * k * s).fill()
    NSGraphicsContext.current?.shouldAntialias = false

    // Brackets: the logomark's exact corners (arm 152, stroke 30).
    find.setFill()
    for (x, y, w, h) in [(184, 208, 152, 30), (184, 208, 30, 152), (688, 208, 152, 30), (810, 208, 30, 152),
                         (184, 834, 152, 30), (184, 712, 30, 152), (688, 834, 152, 30), (810, 712, 30, 152)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
        art(x, y, w, h).fill()
    }
    // The phone: 320 x 576, centred between the brackets.
    let x0: CGFloat = 352, y0: CGFloat = 248
    for (r, row) in phone.enumerated() {
        for (c, ch) in row.enumerated() where ch != "0" {
            (ch == "2" ? find : ink).setFill()
            art(x0 + CGFloat(c) * 64, y0 + CGFloat(r) * 64, 64, 64).fill()
        }
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for (name, px) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128), ("128x128@2x", 256),
                   ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)] {
    try! draw(px).write(to: set.appendingPathComponent("icon_\(name).png"))
}
print("Wrote \(set.path)")
