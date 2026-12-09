import Foundation
import AVFoundation
import Vision
import simd

public struct AirFingerPointer: Identifiable, Equatable, Sendable {
    public let id: String             // "left" or "right"
    public let x: Double              // Normalized 0...1 across keyboard width (mirrored naturally!)
    public let y: Double              // Normalized 0...1 across keyboard height (0 = top, 1 = bottom)
    public let pinchDistance: Double  // Thumb-to-index distance (pinch < 0.048 triggers key press!)
    public let isPinched: Bool
    public let hoveredKeyID: String?

    public init(id: String, x: Double, y: Double, pinchDistance: Double, isPinched: Bool, hoveredKeyID: String?) {
        self.id = id
        self.x = x
        self.y = y
        self.pinchDistance = pinchDistance
        self.isPinched = isPinched
        self.hoveredKeyID = hoveredKeyID
    }
}

public enum CameraAuthState: String, Sendable {
    case authorized = "Authorized"
    case notDetermined = "Not Requested"
    case denied = "Denied"
    case restricted = "Restricted"
}

/// On-device Mac Camera + Apple Vision two-hand fingertip tracker for AirType.
/// Tracks both index fingertips smoothly in a comfortable chest-level air-typing box and fires
/// crisp keystrokes on either a gentle thumb-index micro-pinch OR a quick downward finger tap!
public final class AirTypeCameraEngine: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let session = AVCaptureSession()
    private let videoQueue = DispatchQueue(label: "com.chucklee.steer.airtype.camera", qos: .userInteractive)
    private let handPoseRequest: VNDetectHumanHandPoseRequest = {
        let req = VNDetectHumanHandPoseRequest()
        req.maximumHandCount = 2
        return req
    }()

    public var onPointersUpdated: (([AirFingerPointer]) -> Void)?
    public var onKeyStrike: ((Double, Double, String) -> Void)? // (kbX, kbY, handID)
    public var onError: ((String) -> Void)?

    public private(set) var isRunning: Bool = false

    // Per-hand smoothing & tap/pinch debounce state
    private struct HandTrackState {
        var smoothX: Double = 0.5
        var smoothY: Double = 0.5
        var prevY: Double = 0.5
        var prevTimestamp: TimeInterval = 0
        var wasPinched: Bool = false
        var lastStrikeTime: TimeInterval = -10
        var initialized: Bool = false
    }
    private var handStates: [String: HandTrackState] = [:]

    public static func cameraAuthState() -> CameraAuthState {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return .authorized
        case .notDetermined: return .notDetermined
        case .denied: return .denied
        case .restricted: return .restricted
        @unknown default: return .notDetermined
        }
    }

    public func start() {
        guard !isRunning else { return }

        let status = AVCaptureDevice.authorizationStatus(for: .video)
        if status == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                if granted {
                    self?.configureAndStartSession()
                } else {
                    self?.onError?("Camera permission denied — enable Camera for Steer in System Settings to use AirType.")
                }
            }
            return
        }
        guard status == .authorized else {
            onError?("Camera permission required for AirType — enable Steer in System Settings → Privacy & Security → Camera.")
            return
        }
        configureAndStartSession()
    }

    private func configureAndStartSession() {
        videoQueue.async { [weak self] in
            guard let self, !self.isRunning else { return }

            self.session.beginConfiguration()
            self.session.sessionPreset = .medium

            // Clear old inputs/outputs safely
            for inp in self.session.inputs { self.session.removeInput(inp) }
            for out in self.session.outputs { self.session.removeOutput(out) }

            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .unspecified)
                    ?? AVCaptureDevice.default(for: .video) else {
                self.session.commitConfiguration()
                self.onError?("No Mac camera found for AirType.")
                return
            }

            do {
                let input = try AVCaptureDeviceInput(device: device)
                if self.session.canAddInput(input) {
                    self.session.addInput(input)
                }

                let output = AVCaptureVideoDataOutput()
                output.alwaysDiscardsLateVideoFrames = true
                output.setSampleBufferDelegate(self, queue: self.videoQueue)
                if self.session.canAddOutput(output) {
                    self.session.addOutput(output)
                }

                self.session.commitConfiguration()
                self.session.startRunning()
                self.isRunning = true
            } catch {
                self.session.commitConfiguration()
                self.onError?("Camera startup failed: \(error.localizedDescription)")
            }
        }
    }

    public func stop() {
        videoQueue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
            self.isRunning = false
            self.handStates.removeAll()
            self.onPointersUpdated?([])
        }
    }

    // MARK: - AVCaptureVideoDataOutputSampleBufferDelegate

    public func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let now = ProcessInfo.processInfo.systemUptime

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([handPoseRequest])
        } catch {
            return
        }

        guard let observations = handPoseRequest.results, !observations.isEmpty else {
            onPointersUpdated?([])
            return
        }

        // Extract up to 2 hands sorted left-to-right in mirrored screen space
        var extracted: [(id: String, kbX: Double, kbY: Double, pinchDist: Double)] = []
        for obs in observations {
            guard let indexTip = try? obs.recognizedPoint(.indexTip), indexTip.confidence > 0.35 else { continue }
            let thumbTip = try? obs.recognizedPoint(.thumbTip)

            // Mirror X so moving your right hand right moves the cursor right on the bottom keyboard!
            let rawX = 1.0 - Double(indexTip.location.x)
            // Vision Y has 0 at bottom, 1 at top -> flip so 0 is top keyboard row, 1 is bottom row
            let rawY = 1.0 - Double(indexTip.location.y)

            // Comfortable ergonomic typing box in front of the Mac camera (no need to raise arms high!)
            let kbX = min(max((rawX - 0.14) / 0.72, 0.0), 1.0)
            let kbY = min(max((rawY - 0.24) / 0.56, 0.0), 1.0)

            let pinchDist: Double
            if let th = thumbTip, th.confidence > 0.30 {
                pinchDist = hypot(Double(indexTip.location.x - th.location.x), Double(indexTip.location.y - th.location.y))
            } else {
                pinchDist = 0.25
            }

            let handID = (obs.chirality == .left) ? "left" : ((obs.chirality == .right) ? "right" : (kbX < 0.5 ? "left" : "right"))
            extracted.append((handID, kbX, kbY, pinchDist))
        }

        var pointers: [AirFingerPointer] = []

        for item in extracted {
            var st = handStates[item.id] ?? HandTrackState()
            if !st.initialized {
                st.smoothX = item.kbX
                st.smoothY = item.kbY
                st.prevY = item.kbY
                st.prevTimestamp = now
                st.initialized = true
            } else {
                // Smooth low-latency fingertip stabilization (kills camera jitter while staying crisp!)
                let alpha = 0.42
                st.smoothX += alpha * (item.kbX - st.smoothX)
                st.smoothY += alpha * (item.kbY - st.smoothY)
            }

            let dt = max(now - st.prevTimestamp, 0.01)
            let downVelY = (st.smoothY - st.prevY) / dt // Positive when dipping fingertip downward!

            // Key strike triggers cleanly on EITHER:
            // 1. Crisp Thumb-Index Micro-Pinch (ultra-steady — fingertip stays locked on the key!)
            // 2. Crisp Air-Keystroke Downward Tap (quick downward dip > 1.85 screen-units/sec)
            let pinchEngage = item.pinchDist < 0.048
            let pinchRelease = item.pinchDist > 0.068
            let isPinchedNow = st.wasPinched ? !pinchRelease : pinchEngage

            let cooldownOK = (now - st.lastStrikeTime) >= 0.28
            let pinchTriggered = isPinchedNow && !st.wasPinched && cooldownOK
            let tapTriggered = !isPinchedNow && downVelY > 1.85 && cooldownOK

            if pinchTriggered || tapTriggered {
                st.lastStrikeTime = now
                // Strike at pre-dip smooth position so tapping downward doesn't shift down a row!
                let strikeY = tapTriggered ? st.prevY : st.smoothY
                onKeyStrike?(st.smoothX, strikeY, item.id)
            }

            st.wasPinched = isPinchedNow
            st.prevY = st.smoothY
            st.prevTimestamp = now
            handStates[item.id] = st

            pointers.append(
                AirFingerPointer(
                    id: item.id,
                    x: st.smoothX,
                    y: st.smoothY,
                    pinchDistance: item.pinchDist,
                    isPinched: isPinchedNow,
                    hoveredKeyID: nil
                )
            )
        }

        onPointersUpdated?(pointers)
    }
}
