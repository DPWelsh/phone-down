import AVFoundation
import SwiftUI

/// "What the camera sees": every signal, so the thresholds can be tuned by eye.
final class LiveModel: ObservableObject {
    @Published var rows: [(String, String)] = []
    @Published var hit = false

    func update(_ r: Reading, _ v: Verdict) {
        func deg(_ x: Double?) -> String { x.map { String(format: "%+.0f°", $0 * 180 / .pi) } ?? "–" }
        rows = [
            ("Computer untouched", clock(r.idle)),
            ("Face", r.face ? "yes" : (r.people > 0 ? "no, body in view" : "no")),
            ("Head down vs screen", v.calibrated ? deg(v.pitchDelta) + "  (counts past +\(Int((Tuning.pitchDown * 180 / .pi).rounded()))°)" : "learning… type a bit"),
            ("Head turn vs screen", v.calibrated ? deg(v.yawDelta) : "learning…"),
            ("Hands in view", "\(r.hands)"),
            ("Phone in view", "\(Int(r.phone * 100))%"),
            ("Last 4 s phone-like", "\(Int(v.share * 100))%"),
            ("Vision sees", r.topLabels),
        ]
        hit = v.frameHit
    }
}

struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        if let c = layer.connection, c.isVideoMirroringSupported {
            c.automaticallyAdjustsVideoMirroring = false
            c.isVideoMirrored = true
        }
        view.layer = layer
        view.wantsLayer = true
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

struct SignalsView: View {
    @ObservedObject var model: LiveModel
    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
            ForEach(model.rows, id: \.0) { row in
                GridRow {
                    Text(row.0).font(Brand.body(15)).foregroundStyle(Brand.inkMuted)
                    Text(row.1).font(Brand.body(15, .semibold)).foregroundStyle(Brand.ink).monospacedDigit().lineLimit(2)
                }
            }
        }
    }
}
