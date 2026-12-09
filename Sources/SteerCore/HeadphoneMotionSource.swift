import Foundation
import CoreMotion
import simd

public enum MotionAuthState: String, Sendable {
    case authorized = "Authorized"
    case notDetermined = "Not Requested"
    case denied = "Denied"
    case restricted = "Restricted"
}

public final class HeadphoneMotionSource: NSObject, CMHeadphoneMotionManagerDelegate {
    private let manager = CMHeadphoneMotionManager()
    private let queue: OperationQueue = {
        let q = OperationQueue()
        q.name = "com.chucklee.steer.headphoneMotion"
        q.qualityOfService = .userInteractive
        q.maxConcurrentOperationCount = 1
        return q
    }()

    public var onSample: ((MotionSample) -> Void)?
    public var onConnectionChange: ((Bool) -> Void)?
    public var onError: ((String) -> Void)?

    public private(set) var isConnected: Bool = false
    public private(set) var isStreaming: Bool = false

    public var isDeviceMotionAvailable: Bool {
        manager.isDeviceMotionAvailable
    }

    public static func authorizationState() -> MotionAuthState {
        switch CMHeadphoneMotionManager.authorizationStatus() {
        case .authorized: return .authorized
        case .notDetermined: return .notDetermined
        case .denied: return .denied
        case .restricted: return .restricted
        @unknown default: return .notDetermined
        }
    }

    public override init() {
        super.init()
        manager.delegate = self
    }

    public func start() {
        guard !isStreaming else { return }
        manager.startConnectionStatusUpdates()

        guard manager.isDeviceMotionAvailable else {
            onError?("Headphone motion is unavailable on this Mac.")
            return
        }

        isStreaming = true
        manager.startDeviceMotionUpdates(to: queue) { [weak self] motion, error in
            guard let self else { return }
            if let error {
                self.onError?(error.localizedDescription)
                return
            }
            guard let motion else { return }

            if !self.isConnected {
                self.isConnected = true
                self.onConnectionChange?(true)
            }

            let q = motion.attitude.quaternion
            let simdQuat = simd_quatd(ix: q.x, iy: q.y, iz: q.z, r: q.w)
            let locationLabel: String
            switch motion.sensorLocation {
            case .headphoneLeft: locationLabel = "Left Cup/Bud"
            case .headphoneRight: locationLabel = "Right Cup/Bud"
            case .default: locationLabel = "Default"
            @unknown default: locationLabel = "Unknown"
            }

            let sample = MotionSample(
                timestamp: motion.timestamp,
                quaternion: simdQuat,
                pitch: motion.attitude.pitch,
                roll: motion.attitude.roll,
                yaw: motion.attitude.yaw,
                userAcceleration: SIMD3<Double>(
                    motion.userAcceleration.x,
                    motion.userAcceleration.y,
                    motion.userAcceleration.z
                ),
                rotationRate: SIMD3<Double>(
                    motion.rotationRate.x,
                    motion.rotationRate.y,
                    motion.rotationRate.z
                ),
                gravity: SIMD3<Double>(
                    motion.gravity.x,
                    motion.gravity.y,
                    motion.gravity.z
                ),
                sensorLocation: locationLabel
            )
            self.onSample?(sample)
        }
    }

    public func stop() {
        if isStreaming {
            manager.stopDeviceMotionUpdates()
            isStreaming = false
        }
        manager.stopConnectionStatusUpdates()
    }

    // MARK: - CMHeadphoneMotionManagerDelegate

    public func headphoneMotionManagerDidConnect(_ manager: CMHeadphoneMotionManager) {
        isConnected = true
        onConnectionChange?(true)
    }

    public func headphoneMotionManagerDidDisconnect(_ manager: CMHeadphoneMotionManager) {
        isConnected = false
        onConnectionChange?(false)
    }
}
