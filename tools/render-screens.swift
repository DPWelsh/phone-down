// Renders the window and the banner to PNGs without the camera, for checking the look and for the README.
//   tools/render-screens.sh
import AppKit
import AVFoundation
import CoreText
import SwiftUI

@main
struct Render {
    @MainActor static func main() {
        let root = URL(fileURLWithPath: CommandLine.arguments[1])
        let out = URL(fileURLWithPath: CommandLine.arguments[2])
        for f in (try? FileManager.default.contentsOfDirectory(at: root.appendingPathComponent("fonts"), includingPropertiesForKeys: nil)) ?? [] {
            CTFontManagerRegisterFontsForURL(f as CFURL, .process, nil)
        }
        Brand.wordmarkURL = root.appendingPathComponent("assets/scandalous-wordmark.svg")
        let session = AVCaptureSession()
        let cal = Calendar.current
        func at(_ h: Int, _ m: Int) -> Date { cal.date(bySettingHour: h, minute: m, second: 0, of: Date())! }

        func state(_ mode: AppState.Mode) -> AppState {
            let s = AppState()
            s.mode = mode
            s.reason = "Using the computer"
            s.pickups = [Pickup(start: at(8, 42), seconds: 37), Pickup(start: at(10, 5), seconds: 132), Pickup(start: at(11, 48), seconds: 18)]
            s.pausedUntil = at(15, 30)
            return s
        }
        let onPhone = state(.onPhone); onPhone.phoneSeconds = 42; onPhone.nudged = true
        let screens: [(String, AppState)] = [("watching", state(.watching)), ("on-phone", onPhone), ("paused", state(.paused))]
        for (name, s) in screens {
            let r = ImageRenderer(content: MainContent(state: s, session: session).frame(width: 520))
            r.scale = 2
            if let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
               let png = rep.representation(using: .png, properties: [:]) {
                try! png.write(to: out.appendingPathComponent("\(name).png"))
                print("wrote \(name).png")
            }
        }
        let bm = BannerModel(); bm.alert = true; bm.title = "PHONE DOWN."; bm.detail = "On your phone for 42s"
        let r = ImageRenderer(content: BannerView(model: bm).background(Color(white: 0.85)))
        r.scale = 2
        if let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            try! png.write(to: out.appendingPathComponent("banner.png")); print("wrote banner.png")
        }
    }
}
