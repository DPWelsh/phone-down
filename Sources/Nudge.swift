import AppKit
import AVFoundation
import SwiftUI

func clock(_ seconds: Double) -> String {
    let s = Int(seconds.rounded())
    return s >= 60 ? "\(s / 60)m \(String(format: "%02d", s % 60))s" : "\(s)s"
}

// MARK: - Today's pickups

struct Pickup: Codable, Identifiable, Equatable {
    let start: Date
    let seconds: Double
    var id: Date { start }
}

final class Tally {
    private let d = UserDefaults.standard
    private static let dayFormat: DateFormatter = { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f }()
    private var key: String { "pickups-" + Tally.dayFormat.string(from: Date()) }

    var pickups: [Pickup] { d.data(forKey: key).flatMap { try? JSONDecoder().decode([Pickup].self, from: $0) } ?? [] }
    var count: Int { pickups.count }
    var seconds: Double { pickups.reduce(0) { $0 + $1.seconds } }

    func add(start: Date, seconds: Double) {
        var list = pickups
        list.append(Pickup(start: start, seconds: seconds))
        d.set(try? JSONEncoder().encode(list), forKey: key)
        Log.pickup(seconds)
    }
}

// MARK: - The banner at the top of the screen

final class BannerModel: ObservableObject {
    @Published var title = ""
    @Published var detail = ""
    @Published var alert = true
}


struct BannerView: View {
    @ObservedObject var model: BannerModel
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: model.alert ? "iphone.slash" : "checkmark.circle.fill")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Brand.cloud)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.title).font(Brand.headline(24)).tracking(-0.6)
                Text(model.detail).font(Brand.mono(13)).opacity(0.75)
            }
        }
        .foregroundStyle(Brand.cloud)
        .padding(.horizontal, 24).padding(.vertical, 14)
        .background(Capsule().fill(model.alert ? Brand.blackberry : Brand.core))
        .overlay(Capsule().strokeBorder(Brand.cloud.opacity(0.15), lineWidth: 1))
        .fixedSize()
        .padding(8)
    }
}

final class Banner {
    private let model = BannerModel()
    private var panel: NSPanel?
    private var hideWork: DispatchWorkItem?

    private func show() {
        hideWork?.cancel()
        if panel == nil {
            let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = true
            p.level = .statusBar
            p.ignoresMouseEvents = true
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            p.contentView = NSHostingView(rootView: BannerView(model: model))
            panel = p
        }
        guard let p = panel, let view = p.contentView, let screen = NSScreen.main else { return }
        let size = view.fittingSize
        let area = screen.visibleFrame
        p.setFrame(NSRect(x: area.midX - size.width / 2, y: area.maxY - size.height - 6, width: size.width, height: size.height), display: true)
        p.orderFrontRegardless()
    }

    func onPhone(_ seconds: Double) {
        model.alert = true
        model.title = "Phone down."
        model.detail = "On your phone for \(clock(seconds))"
        show()
    }

    func back(_ seconds: Double, today: Int) {
        model.alert = false
        model.title = "Back. \(clock(seconds)) on the phone."
        model.detail = today == 1 ? "First pickup today" : "Pickup \(today) today"
        show()
        let work = DispatchWorkItem { [weak self] in self?.hide() }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: work)
    }

    func hide() { hideWork?.cancel(); panel?.orderOut(nil) }
}

// MARK: - Chime, banner, voice

/// You're looking at your phone, not the screen, so the banner alone would never be seen. The sound does the work.
final class Nudger {
    let banner = Banner()
    let tally = Tally()
    var voiceOn: Bool {
        get { UserDefaults.standard.object(forKey: "voiceOn") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "voiceOn") }
    }
    private(set) var since: Date?
    private(set) var chimed = false
    var onPickupEnded: (() -> Void)?
    private var lastVoice: Date?
    private let speech = AVSpeechSynthesizer()

    func update(onPhone: Bool, now: Date = Date()) {
        if onPhone {
            if since == nil { since = now; chimed = false; lastVoice = nil }
            let t = now.timeIntervalSince(since!)
            guard t >= Tuning.chimeAfter else { return }
            banner.onPhone(t)
            if !chimed { chimed = true; NSSound(named: "Submarine")?.play() }
            if voiceOn, t >= Tuning.voiceAfter, lastVoice.map({ now.timeIntervalSince($0) >= Tuning.voiceEvery }) ?? true {
                lastVoice = now
                say(t)
            }
        } else if let start = since {
            let t = now.timeIntervalSince(start)
            since = nil
            if chimed {
                tally.add(start: start, seconds: t)
                banner.back(t, today: tally.count)
                onPickupEnded?()
            } else { banner.hide() }
        }
    }

    /// Called when watching pauses mid-pickup: drop it quietly.
    func cancel() { since = nil; chimed = false; banner.hide() }

    private func say(_ seconds: Double) {
        let minutes = Int(seconds / 60)
        let line = minutes < 1 ? "Phone down." : "Phone down. That's \(minutes) minute\(minutes == 1 ? "" : "s")."
        let u = AVSpeechUtterance(string: line)
        let lang = AVSpeechSynthesisVoice.currentLanguageCode() // your Mac's own English voice; the lines are English
        u.voice = AVSpeechSynthesisVoice(language: lang.hasPrefix("en") ? lang : "en-US")
        speech.speak(u)
    }
}

// MARK: - Logs (numbers only, never pictures)

enum Log {
    static let folder: URL = {
        let u = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/PhoneDown")
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()
    private static let stamp: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]; return f }()

    private static func append(_ line: String, to name: String, header: String) -> FileHandle? {
        let url = folder.appendingPathComponent(name)
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
        if size > 20_000_000 { try? FileManager.default.removeItem(at: url) }
        if !FileManager.default.fileExists(atPath: url.path) { try? (header + "\n").write(to: url, atomically: true, encoding: .utf8) }
        guard let h = try? FileHandle(forWritingTo: url) else { return nil }
        h.seekToEndOfFile()
        h.write((line + "\n").data(using: .utf8)!)
        return h
    }

    static func reading(_ r: Reading, _ v: Verdict) {
        func f(_ x: Double?) -> String { x.map { String(format: "%.3f", $0) } ?? "" }
        let line = [stamp.string(from: r.time), f(r.idle), r.face ? "1" : "0", f(r.pitch), f(r.yaw), f(v.pitchDelta), f(v.yawDelta),
                    "\(r.hands)", "\(r.people)", f(r.phone), f(r.electronics), v.frameHit ? "1" : "0", v.onPhone ? "1" : "0",
                    "\"\(v.reason)\"", "\"\(r.topLabels)\""].joined(separator: ",")
        let h = append(line, to: "readings.csv",
                       header: "time,idle,face,pitch,yaw,pitch_delta,yaw_delta,hands,people,phone,electronics,hit,on_phone,reason,top_labels")
        try? h?.close()
    }

    static func pickup(_ seconds: Double) {
        let h = append("\(stamp.string(from: Date())),\(Int(seconds.rounded()))", to: "pickups.csv", header: "ended,seconds")
        try? h?.close()
    }
}
