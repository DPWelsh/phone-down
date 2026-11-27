import AVFoundation
import CoreGraphics
import QuartzCore
import Vision

/// One look through the camera, twice a second. Numbers only: the frame itself is never kept.
struct Reading {
    var time = Date()
    var idle: Double = 0          // seconds since the last key press, click or mouse move
    var face = false
    var pitch: Double?            // head tilt up/down, radians (Vision)
    var yaw: Double?              // head turn left/right, radians
    var hands = 0                 // hands visible in the frame
    var people = 0                // upper bodies visible (catches a face tipped too far down to read)
    var phone: Double = 0         // Vision's "phone" label, 0…1
    var electronics: Double = 0   // Vision's "consumer_electronics" label, 0…1
    var topLabels = ""            // what Vision thinks the frame is, for the live view
}

/// Seconds since the last keyboard, mouse or trackpad input. Needs no permission.
func secondsSinceInput() -> Double {
    CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: CGEventType(rawValue: ~0)!)
}

final class Watcher: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let session = AVCaptureSession()
    var onReading: ((Reading) -> Void)?
    var interval: Double = 0.5
    private(set) var cameraName = ""

    private let queue = DispatchQueue(label: "phonedown.camera")
    private var configured = false
    private var lastRun: CFTimeInterval = 0

    func start() {
        queue.async {
            if !self.configured { self.configure() }
            if self.configured && !self.session.isRunning { self.session.startRunning() }
        }
    }

    func stop() {
        queue.async { if self.session.isRunning { self.session.stopRunning() } }
    }

    /// The Mac's own camera, never the iPhone (Continuity Camera would grab the phone we're watching for).
    private func pickCamera() -> AVCaptureDevice? {
        let found = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .external],
            mediaType: .video, position: .unspecified
        ).devices.filter { $0.deviceType != .continuityCamera }
        return found.first { $0.deviceType == .builtInWideAngleCamera } ?? found.first
    }

    private func configure() {
        guard let device = pickCamera(), let input = try? AVCaptureDeviceInput(device: device) else { return }
        session.beginConfiguration()
        session.sessionPreset = session.canSetSessionPreset(.vga640x480) ? .vga640x480 : .medium
        guard session.canAddInput(input) else { session.commitConfiguration(); return }
        session.addInput(input)
        let out = AVCaptureVideoDataOutput()
        out.alwaysDiscardsLateVideoFrames = true
        out.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
        out.setSampleBufferDelegate(self, queue: queue)
        if session.canAddOutput(out) { session.addOutput(out) }
        session.commitConfiguration()

        // 5 frames a second is plenty and saves battery. Only set it when the camera says 5 fps is allowed.
        if device.activeFormat.videoSupportedFrameRateRanges.contains(where: { $0.minFrameRate <= 5 && $0.maxFrameRate >= 5 }),
           (try? device.lockForConfiguration()) != nil {
            device.activeVideoMinFrameDuration = CMTime(value: 1, timescale: 5)
            device.activeVideoMaxFrameDuration = CMTime(value: 1, timescale: 5)
            device.unlockForConfiguration()
        }
        cameraName = device.localizedName
        configured = true
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = CACurrentMediaTime()
        guard now - lastRun >= interval, let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastRun = now

        let faces = VNDetectFaceRectanglesRequest()
        faces.revision = VNDetectFaceRectanglesRequestRevision3
        let hands = VNDetectHumanHandPoseRequest()
        hands.maximumHandCount = 2
        let bodies = VNDetectHumanRectanglesRequest()
        bodies.upperBodyOnly = true
        let labels = VNClassifyImageRequest()

        let handler = VNImageRequestHandler(cvPixelBuffer: pixels, orientation: .up, options: [:])
        do { try handler.perform([faces, hands, bodies, labels]) } catch { return }

        // The biggest face is the person at the computer.
        let face = (faces.results ?? []).max { $0.boundingBox.width < $1.boundingBox.width }
        let classes = labels.results ?? []
        func confidence(_ id: String) -> Double { Double(classes.first { $0.identifier == id }?.confidence ?? 0) }

        var r = Reading()
        r.idle = secondsSinceInput()
        r.face = face != nil
        r.pitch = face?.pitch?.doubleValue
        r.yaw = face?.yaw?.doubleValue
        r.hands = (hands.results ?? []).filter { $0.confidence > 0.3 }.count
        r.people = (bodies.results ?? []).count
        r.phone = confidence("phone")
        r.electronics = confidence("consumer_electronics")
        r.topLabels = classes.sorted { $0.confidence > $1.confidence }.prefix(4).map { "\($0.identifier) \(Int($0.confidence * 100))" }.joined(separator: ", ")
        onReading?(r)
    }
}
