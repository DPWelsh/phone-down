import Foundation

/// Everything the window shows. The app delegate writes it; the views read it.
final class AppState: ObservableObject {
    enum Mode: Equatable { case starting, watching, onPhone, paused, noCamera, asleep }

    @Published var mode: Mode = .starting
    @Published var phoneSeconds: Double = 0     // this pickup so far
    @Published var nudged = false               // the chime has gone for this pickup
    @Published var reason = "Opening the camera…"
    @Published var idle: Double = 0
    @Published var pausedUntil: Date?
    @Published var pickups: [Pickup] = []       // today
    @Published var voiceOn = true
    @Published var showCamera = false
    @Published var cameraName = ""

    let live = LiveModel()

    var total: Double { pickups.reduce(0) { $0 + $1.seconds } }
    var longest: Double { pickups.map(\.seconds).max() ?? 0 }

    // Wired up by the app delegate.
    var pause: (TimeInterval) -> Void = { _ in }
    var pauseUntilTomorrow: () -> Void = {}
    var resume: () -> Void = {}
    var setVoice: (Bool) -> Void = { _ in }
    var allowCamera: () -> Void = {}
}
