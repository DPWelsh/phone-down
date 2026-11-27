import AppKit
import CoreText
import SwiftUI

/// Look: a heavy display face for headlines (tracked tight), a mono for every number,
/// near-black ground, off-white text, indigo for paused, blackberry for "on your phone", blue for anything you click.
/// Fonts are optional: drop files in fonts/ before building (see README). Without them it uses the system faces.
enum Brand {
    static let core = Color(red: 0x1a / 255, green: 0x1c / 255, blue: 0x12 / 255)
    static let cloud = Color(red: 0xed / 255, green: 0xed / 255, blue: 0xeb / 255)
    static let indigo = Color(red: 0x1d / 255, green: 0x23 / 255, blue: 0x40 / 255)
    static let prompt = Color(red: 0x7b / 255, green: 0xa2 / 255, blue: 0xe0 / 255)
    static let blackberry = Color(red: 0x47 / 255, green: 0x24 / 255, blue: 0x24 / 255)
    static let coreNS = NSColor(red: 0x1a / 255, green: 0x1c / 255, blue: 0x12 / 255, alpha: 1)

    /// Register the bundled faces for this process only (Contents/Resources/Fonts).
    static func registerFonts() {
        guard let folder = Bundle.main.resourceURL?.appendingPathComponent("Fonts"),
              let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return }
        for url in files { CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil) }
    }

    private static func face(_ name: String, _ size: CGFloat, fallback: Font) -> Font {
        NSFont(name: name, size: size) != nil ? .custom(name, fixedSize: size) : fallback
    }
    /// Raptor ships no italic: emphasis is weight, and it is always tracked tight.
    static func headline(_ size: CGFloat) -> Font { face("RaptorV3-Black", size, fallback: .system(size: size, weight: .black)) }
    static func mono(_ size: CGFloat, bold: Bool = false) -> Font {
        face(bold ? "JetBrainsMonoRoman-Bold" : "JetBrainsMono-Regular", size,
             fallback: .system(size: size, weight: bold ? .bold : .regular, design: .monospaced))
    }
    static func body(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        NSFont(name: "HankenGrotesk-Regular", size: size) != nil
            ? .custom("HankenGrotesk-Regular", fixedSize: size).weight(weight)
            : .system(size: size, weight: weight)
    }
}

/// Outline pill button. Prompt-filled when it's the main thing to press.
struct PillButton: ButtonStyle {
    var primary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Brand.body(13, weight: .semibold))
            .foregroundStyle(primary ? Brand.core : Brand.cloud)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(Capsule().fill(primary ? Brand.prompt : Brand.cloud.opacity(configuration.isPressed ? 0.16 : 0.07)))
            .overlay(Capsule().strokeBorder(primary ? .clear : Brand.cloud.opacity(0.18), lineWidth: 1))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(Capsule())
    }
}

/// Mono caps label above a block, like the kit's kickers.
struct Kicker: View {
    let text: String
    var body: some View {
        Text(text.uppercased()).font(Brand.mono(11, bold: true)).tracking(1.2).foregroundStyle(Brand.cloud.opacity(0.55))
    }
}

func shortClock(_ seconds: Double) -> String {
    let s = max(0, Int(seconds))
    return String(format: "%d:%02d", s / 60, s % 60)
}
