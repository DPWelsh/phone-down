import Foundation

/// Every number the detector uses. Change one without rebuilding:
///   defaults write design.danielwelsh.phonedown chimeAfter 20
enum Tuning {
    private static func value(_ key: String, _ fallback: Double) -> Double {
        UserDefaults.standard.object(forKey: key) == nil ? fallback : UserDefaults.standard.double(forKey: key)
    }
    static var idleGate: Double { value("idleGate", 3) }            // computer untouched this long before anything counts
    static var phoneMin: Double { value("phoneMin", 0.25) }         // Vision "phone" label strong enough on its own
    // First real test (2026-11-28): looking at the screen sat within ±0.05 of normal; scrolling a phone held
    // below the camera sat at +0.14…+0.21 (head ~10° down), hands and phone out of view. Positive = down.
    static var pitchDown: Double { value("pitchDown", 0.10) }       // head tipped down this far (radians) from screen-looking
    static var yawMax: Double { value("yawMax", 0.45) }             // head turned this far (radians) from screen-looking
    static var headDownIdle: Double { value("headDownIdle", 8) }    // head down, no hands in view, untouched this long
    static var faceHiddenIdle: Double { value("faceHiddenIdle", 10) } // body there, face gone (tipped down), untouched this long
    static var chimeAfter: Double { value("chimeAfter", 12) }       // seconds on the phone before the chime + banner
    static var voiceAfter: Double { value("voiceAfter", 30) }       // seconds on the phone before it says "Phone down"
    static var voiceEvery: Double { value("voiceEvery", 45) }       // then repeats this often
}

struct Verdict {
    var onPhone = false
    var frameHit = false
    var share = 0.0              // share of the last 4 seconds that looked like phone
    var pitchDelta: Double?
    var yawDelta: Double?
    var calibrated = false
    var reason = ""
}

/// Turns raw readings into "on the phone or not". The rule, in words:
/// the computer has gone untouched AND (a phone is in view, OR the head has turned away from the screen
/// with hands up, OR the head has been down a while). Any key press or mouse move clears it at once.
final class Detector {
    private var pitchSamples: [Double]
    private var yawSamples: [Double]
    private var recent: [Bool] = []
    private(set) var onPhone = false

    init() {
        let d = UserDefaults.standard
        pitchSamples = d.array(forKey: "pitchSamples") as? [Double] ?? []
        yawSamples = d.array(forKey: "yawSamples") as? [Double] ?? []
    }

    func reset() { recent.removeAll(); onPhone = false }

    private func median(_ a: [Double]) -> Double? {
        guard a.count >= 5 else { return nil }
        let s = a.sorted()
        return s[s.count / 2]
    }

    /// While you're typing or using the mouse, you're looking at the screen. Those head angles become "normal".
    private func learn(_ r: Reading) {
        guard r.idle < 1.5, r.face, let p = r.pitch, let y = r.yaw else { return }
        pitchSamples.append(p); yawSamples.append(y)
        if pitchSamples.count > 240 { pitchSamples.removeFirst(pitchSamples.count - 240) }
        if yawSamples.count > 240 { yawSamples.removeFirst(yawSamples.count - 240) }
        if pitchSamples.count % 20 == 0 {
            UserDefaults.standard.set(pitchSamples, forKey: "pitchSamples")
            UserDefaults.standard.set(yawSamples, forKey: "yawSamples")
        }
    }

    func update(_ r: Reading) -> Verdict {
        learn(r)
        var v = Verdict()
        if let p = r.pitch, let base = median(pitchSamples) { v.pitchDelta = p - base }
        if let y = r.yaw, let base = median(yawSamples) { v.yawDelta = y - base }
        v.calibrated = median(pitchSamples) != nil

        let headDown = (v.pitchDelta ?? 0) > Tuning.pitchDown
        let headTurned = abs(v.yawDelta ?? 0) > Tuning.yawMax
        let lookingAway = headDown || headTurned

        if r.idle < 1.0 {
            recent.removeAll()
            onPhone = false
            v.reason = "Using the computer"
        } else if r.idle < Tuning.idleGate {
            v.reason = "Just stopped typing"
        } else if r.phone >= Tuning.phoneMin {
            v.frameHit = true; v.reason = "Phone in view"
        } else if r.face && lookingAway && r.hands > 0 {
            v.frameHit = true; v.reason = "Head away from screen, hands up"
        } else if r.face && headDown && r.idle >= Tuning.headDownIdle {
            v.frameHit = true; v.reason = "Head down, computer untouched"
        } else if !r.face && r.people > 0 && r.idle >= Tuning.faceHiddenIdle {
            v.frameHit = true; v.reason = "Face tipped out of view"
        } else if !r.face && r.people == 0 {
            v.reason = "Nobody at the desk"
        } else {
            v.reason = "Idle, looking at the screen"
        }

        // Smooth over the last 4 seconds so one odd frame doesn't trigger or clear it.
        recent.append(v.frameHit)
        if recent.count > 8 { recent.removeFirst() }
        v.share = recent.isEmpty ? 0 : Double(recent.filter { $0 }.count) / Double(recent.count)
        if !onPhone && recent.count >= 6 && v.share >= 0.6 { onPhone = true }
        if onPhone && v.share <= 0.25 { onPhone = false }
        v.onPhone = onPhone
        return v
    }
}
