// make-icon.swift: draws AppIcon.icns (a phone with a slash through it).
//   swift tools/phone-down/make-icon.swift && iconutil -c icns tools/phone-down/AppIcon.iconset -o tools/phone-down/AppIcon.icns
import AppKit

let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let set = here.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: set)
try! FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)

let core = NSColor(red: 0x1a / 255, green: 0x1c / 255, blue: 0x12 / 255, alpha: 1)
let cloud = NSColor(red: 0xed / 255, green: 0xed / 255, blue: 0xeb / 255, alpha: 1)
let prompt = NSColor(red: 0x7b / 255, green: 0xa2 / 255, blue: 0xe0 / 255, alpha: 1)

func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px) / 1024
    // macOS icon grid: 824pt tile inset 100pt.
    core.setFill()
    NSBezierPath(roundedRect: NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s), xRadius: 185 * s, yRadius: 185 * s).fill()
    // The phone.
    let phone = NSBezierPath(roundedRect: NSRect(x: 362 * s, y: 252 * s, width: 300 * s, height: 520 * s), xRadius: 58 * s, yRadius: 58 * s)
    phone.lineWidth = 34 * s
    cloud.setStroke(); phone.stroke()
    let speaker = NSBezierPath()
    speaker.move(to: NSPoint(x: 472 * s, y: 712 * s)); speaker.line(to: NSPoint(x: 552 * s, y: 712 * s))
    speaker.lineWidth = 26 * s; speaker.lineCapStyle = .round; speaker.stroke()
    // The slash, cut out of the phone with a Core gap.
    func slash(_ width: CGFloat, _ color: NSColor) {
        let p = NSBezierPath()
        p.move(to: NSPoint(x: 300 * s, y: 760 * s)); p.line(to: NSPoint(x: 724 * s, y: 264 * s))
        p.lineWidth = width * s; p.lineCapStyle = .round
        color.setStroke(); p.stroke()
    }
    slash(110, core)
    slash(46, prompt)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for (name, px) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128), ("128x128@2x", 256),
                   ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)] {
    try! draw(px).write(to: set.appendingPathComponent("icon_\(name).png"))
}
print("Wrote \(set.path)")
