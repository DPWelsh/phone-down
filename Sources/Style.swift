import AppKit
import CoreText
import SwiftUI

/// The Scandalous AI look: a light scan room, Scanline pixel type for the one headline, Rajdhani for everything
/// else, square corners, ruled rows, and red only ever for the find. Here the find is your phone.
/// Fonts are optional: drop them in fonts/ before building (see README). Without them it uses system faces.
enum Brand {
    static let ground = Color(hex: 0xF4F6F8)    // the scan room
    static let panel = Color.white              // small text sits on a white panel, never on the light
    static let ink = Color(hex: 0x0B0B0C)
    static let inkMuted = Color(hex: 0x3F444B)
    static let find = Color(hex: 0xE5322D)      // only ever the find
    static let uv = Color(hex: 0xA07BFF)        // light only, never type
    static let green = Color(hex: 0xD1FE17)     // one highlighter touch, behind ink, never next to red
    static let rule = Color(hex: 0x0B0B0C).opacity(0.12)
    static let groundNS = NSColor(red: 0xF4 / 255, green: 0xF6 / 255, blue: 0xF8 / 255, alpha: 1)

    /// Register the bundled faces for this process only (Contents/Resources/Fonts).
    static func registerFonts() {
        guard let folder = Bundle.main.resourceURL?.appendingPathComponent("Fonts"),
              let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return }
        for url in files { CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil) }
    }

    private static func face(_ name: String, _ size: CGFloat, fallback: Font) -> Font {
        NSFont(name: name, size: size) != nil ? .custom(name, fixedSize: size) : fallback
    }

    /// Scanline Black: the headline. Crisp at 20, 40 and 80 (each pixel row lands on whole pixels).
    static func headline(_ size: CGFloat) -> Font {
        face("Scanline-Black", size, fallback: .system(size: size * 0.8, weight: .black, design: .monospaced))
    }
    /// Scanline Medium: the clock while you're on the phone.
    static func pixel(_ size: CGFloat) -> Font {
        face("Scanline-Medium", size, fallback: .system(size: size * 0.8, weight: .medium, design: .monospaced))
    }

    enum Weight { case medium, semibold, bold }
    static func body(_ size: CGFloat, _ weight: Weight = .medium) -> Font {
        switch weight {
        case .medium: return face("Rajdhani-Medium", size, fallback: .system(size: size * 0.9, weight: .medium))
        case .semibold: return face("Rajdhani-SemiBold", size, fallback: .system(size: size * 0.9, weight: .semibold))
        case .bold: return face("Rajdhani-Bold", size, fallback: .system(size: size * 0.9, weight: .bold))
        }
    }

    static var wordmarkURL = Bundle.main.url(forResource: "wordmark", withExtension: "svg")
    static var wordmark: NSImage? { wordmarkURL.flatMap { NSImage(contentsOf: $0) } }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// Square buttons. Ink, never red.
struct SquareButton: ButtonStyle {
    var primary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Brand.body(16, .semibold))
            .foregroundStyle(primary ? Color.white : Brand.ink)
            .padding(.horizontal, 14).padding(.vertical, 7)
            .background(Rectangle().fill(primary ? Brand.ink : Brand.panel))
            .overlay(Rectangle().strokeBorder(Brand.ink, lineWidth: primary ? 0 : 1.5))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Rectangle())
    }
}

/// A square on/off switch (square everything). Ink when on.
struct SquareToggle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 16) {
                configuration.label.frame(maxWidth: .infinity, alignment: .leading)
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Rectangle().fill(configuration.isOn ? Brand.ink : Brand.panel)
                    Rectangle().fill(configuration.isOn ? Brand.panel : Brand.ink).frame(width: 16, height: 16).padding(4)
                }
                .frame(width: 48, height: 24)
                .overlay(Rectangle().strokeBorder(Brand.ink, lineWidth: 2))
                .animation(.easeOut(duration: 0.12), value: configuration.isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

/// Red corner brackets: the mark of the one find on screen.
struct Brackets: Shape {
    var arm: CGFloat = 18
    var width: CGFloat = 4
    func path(in r: CGRect) -> Path {
        var p = Path()
        for (x, y, dx, dy) in [(r.minX, r.minY, 1.0, 1.0), (r.maxX, r.minY, -1.0, 1.0), (r.minX, r.maxY, 1.0, -1.0), (r.maxX, r.maxY, -1.0, -1.0)] {
            let hx = dx > 0 ? x : x - arm, vy = dy > 0 ? y : y - arm
            p.addRect(CGRect(x: hx, y: dy > 0 ? y : y - width, width: arm, height: width))
            p.addRect(CGRect(x: dx > 0 ? x : x - width, y: vy, width: width, height: arm))
        }
        return p
    }
}

/// The scan room's pixel tiles: a grid of faint squares over the ground, drawn at half the posts' size.
struct Tiles: View {
    var pitch: CGFloat = 12
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.13)))
            let cols = Int(size.width / pitch) + 1, rows = Int(size.height / pitch) + 1
            for r in 0..<rows {
                for c in 0..<cols {
                    var h = UInt32(truncatingIfNeeded: r &* 73856093 ^ c &* 19349663)
                    h = (h ^ (h >> 13)) &* 1274126177
                    let a = 0.12 + Double(h % 5) * 0.01
                    let rect = CGRect(x: CGFloat(c) * pitch + 0.75, y: CGFloat(r) * pitch + 0.75, width: pitch - 1.5, height: pitch - 1.5)
                    ctx.fill(Path(rect), with: .color(.white.opacity(a * 3)))
                }
            }
        }
    }
}

/// The phone, drawn on the logomark's pixel grid: ink cells, one red cell on the left edge (the find).
struct PixelPhone: View {
    var cell: CGFloat = 4
    static let grid = [
        "11111",
        "20101",
        "10001",
        "10001",
        "10001",
        "10001",
        "10001",
        "10001",
        "11111",
    ]
    var body: some View {
        Canvas { ctx, _ in
            for (r, row) in PixelPhone.grid.enumerated() {
                for (c, ch) in row.enumerated() where ch != "0" {
                    let rect = CGRect(x: CGFloat(c) * cell, y: CGFloat(r) * cell, width: cell, height: cell)
                    ctx.fill(Path(rect), with: .color(ch == "2" ? Brand.find : Brand.ink))
                }
            }
        }
        .frame(width: cell * 5, height: cell * 9)
    }
}

func shortClock(_ seconds: Double) -> String {
    let s = max(0, Int(seconds))
    return String(format: "%d:%02d", s / 60, s % 60)
}
