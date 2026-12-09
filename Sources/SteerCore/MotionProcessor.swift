import Foundation
import simd

// MARK: - Adaptive One-Euro Filter (Rock-Steady When Still, Snappy Zero-Lag When Moving)

private struct OneEuroFilter1D {
    private var prevValue: Double?
    private var prevFiltered: Double = 0
    private var prevDeriv: Double = 0

    mutating func reset(to value: Double? = nil) {
        prevValue = value
        prevFiltered = value ?? 0
        prevDeriv = 0
    }

    mutating func filter(value: Double, dt: Double, minCutoff: Double, beta: Double, dCutoff: Double = 1.0) -> Double {
        guard let last = prevValue else {
            prevValue = value
            prevFiltered = value
            prevDeriv = 0
            return value
        }
        let safeDt = max(dt, 0.002)
        let rawDeriv = (value - last) / safeDt
        prevValue = value

        let alphaD = Self.smoothingAlpha(cutoff: dCutoff, dt: safeDt)
        let filtDeriv = prevDeriv + alphaD * (rawDeriv - prevDeriv)
        prevDeriv = filtDeriv

        let adaptiveCutoff = max(0.2, minCutoff + beta * abs(filtDeriv))
        let alpha = Self.smoothingAlpha(cutoff: adaptiveCutoff, dt: safeDt)
        let filtered = prevFiltered + alpha * (value - prevFiltered)
        prevFiltered = filtered
        return filtered
    }

    private static func smoothingAlpha(cutoff: Double, dt: Double) -> Double {
        let tau = 1.0 / (2.0 * Double.pi * max(cutoff, 0.05))
        return 1.0 / (1.0 + tau / dt)
    }
}

// MARK: - World-Frame Calibrated Screen Reference

public struct ScreenCalibrationFrame: Sendable {
    public let neutralQuaternion: simd_quatd   // Earcup body -> CoreMotion World (Z = gravity up)
    public let upWorld: SIMD3<Double>          // Always (0, 0, 1) in CoreMotion XArbitraryZVertical
    public let rightWorld: SIMD3<Double>       // Horizontal pitch axis pointing toward screen right
    public let forwardWorld: SIMD3<Double>     // Horizontal axis pointing toward user's screen
    public let gyroBiasBody: SIMD3<Double>     // Stationary gyro DC offset in rad/s

    public init(
        neutralQuaternion: simd_quatd,
        rightWorld: SIMD3<Double>,
        gyroBiasBody: SIMD3<Double> = .zero
    ) {
        self.neutralQuaternion = neutralQuaternion.normalized
        self.upWorld = SIMD3<Double>(0, 0, 1)
        let horizRight = SIMD3<Double>(rightWorld.x, rightWorld.y, 0)
        let rLen = simd_length(horizRight)
        self.rightWorld = rLen > 1e-4 ? (horizRight / rLen) : SIMD3<Double>(1, 0, 0)
        // Right-handed frame: up x right = forward (rotating + around right pitches forward toward up!)
        self.forwardWorld = simd_normalize(simd_cross(self.upWorld, self.rightWorld))
        self.gyroBiasBody = gyroBiasBody
    }

    /// Derives default upright-forward screen right-axis from neutral orientation.
    /// In Apple CoreMotion CMAttitude, body +X is the ear-to-ear pitch axis when worn upright.
    public static func fromNeutralPose(
        quaternion: simd_quatd,
        gyroBiasBody: SIMD3<Double> = .zero
    ) -> ScreenCalibrationFrame {
        let q = quaternion.normalized
        let bodyXInWorld = q.act(SIMD3<Double>(1, 0, 0))
        let horizX = SIMD3<Double>(bodyXInWorld.x, bodyXInWorld.y, 0)
        if simd_length(horizX) > 0.30 {
            return ScreenCalibrationFrame(
                neutralQuaternion: q,
                rightWorld: horizX,
                gyroBiasBody: gyroBiasBody
            )
        }
        // Fallback if headphones are tilted sharply sideways
        let bodyYInWorld = q.act(SIMD3<Double>(0, 1, 0))
        let horizY = SIMD3<Double>(bodyYInWorld.x, bodyYInWorld.y, 0)
        return ScreenCalibrationFrame(
            neutralQuaternion: q,
            rightWorld: simd_length(horizY) > 0.20 ? horizY : SIMD3<Double>(1, 0, 0),
            gyroBiasBody: gyroBiasBody
        )
    }
}

// MARK: - MotionProcessor

public final class MotionProcessor {
    private var calibration: ScreenCalibrationFrame?
    private var calibrationPhase: CalibrationPhase = .uncalibrated

    // Multi-sample neutral + gyro-bias capture buffers
    private var wantGuidedTiltStep: Bool = false
    private var neutralSampleQuats: [simd_quatd] = []
    private var neutralSampleGyros: [SIMD3<Double>] = []
    private var tiltStepStartTimestamp: TimeInterval = 0
    private var tiltIntegratedAxisWorld: SIMD3<Double> = .zero
    private let targetNeutralSampleCount = 16 // ~0.3s at 50Hz

    // Adaptive One-Euro filters for Relative Pose & Seamless Relative-Delta cursor
    private var poseFilterX = OneEuroFilter1D()
    private var poseFilterY = OneEuroFilter1D()
    private var deltaYawFilter = OneEuroFilter1D()
    private var deltaPitchFilter = OneEuroFilter1D()
    private var prevFilteredYawDeg: Double?
    private var prevFilteredPitchDeg: Double?
    private var lastHeldNormalizedX: Double = 0.5
    private var lastHeldNormalizedY: Double = 0.5
    private var yawDriftOffsetDeg: Double = 0

    // Smoothed world-frame telemetry & gyro
    private var smoothedRollDeg: Double = 0
    private var smoothedPitchDeg: Double = 0
    private var smoothedYawDeg: Double = 0
    private var smoothedWorldGyro: SIMD3<Double> = .zero
    private var hasSmoothedValues = false

    private var settleUntilTimestamp: TimeInterval = -10
    private var lastClickTimestamp: TimeInterval = -10
    private var lastSingleClickTimestamp: TimeInterval = -10
    private var cursorFreezeUntil: TimeInterval = -10
    private var lastDiscreteGestureTimestamp: TimeInterval = -10
    private var lastSampleTimestamp: TimeInterval?

    // Hold-button Smooth Scroll & Window Swipe anchor state
    private var wasScrollSwipeHeld: Bool = false
    private var scrollAnchorPitchDeg: Double = 0
    private var scrollAnchorYawDeg: Double = 0
    private var lastWindowSwipeTimestamp: TimeInterval = -10
    private var prevRawYawRightRate: Double = 0
    private var lastPitchGestureTimestamp: TimeInterval = -10

    // Optional Auto-Dwell Click state (click by pausing cursor steadily on target — zero nod needed!)
    private var dwellStartTimestamp: TimeInterval?
    private var dwellArmed: Bool = false
    private var dwellMovedSinceLastClick: Bool = false

    // Hands-free Cursor Hold & Drag state (gentle chin-dip hold -> .beginDrag; nod again -> .endDrag!)
    private var isDragging: Bool = false
    private var chinDipHoldStart: TimeInterval?

    // Accumulators for dial / zoom / posture modes
    private var lastDialStepAngle: Double = 0
    private var postureSlouchStart: TimeInterval?
    private var lastPostureAlert: TimeInterval = -10

    // Touch state for Magic Mouse multi-touch modes
    private var prevTouchCount: Int = 0
    private var prevPrimaryFingerID: Int32?
    private var prevTouchCentroid: SIMD2<Double>?
    private var touchDownTimestamp: TimeInterval = 0
    private var touchMaxFingers: Int = 0
    private var touchStartCentroid: SIMD2<Double>?
    private var touchTotalTravel: Double = 0
    private var touchVolumeAccumulator: Double = 0
    private var touchSwipeTriggered = false

    public private(set) var telemetry = ProcessedTelemetry()

    public init() {}

    // MARK: - Calibration API

    /// Instant single-sample recenter (used for quick recenter button or deterministic unit tests).
    public func recenter(
        with quaternion: simd_quatd? = nil,
        gravity: SIMD3<Double>? = nil,
        gyroBias: SIMD3<Double>? = nil
    ) {
        if let q = quaternion {
            let bias = gyroBias ?? calibration?.gyroBiasBody ?? .zero
            // Preserve custom guided right-axis if we already discovered one for a rotated case,
            // otherwise compute upright-forward frame from q.
            if let existing = calibration, calibrationPhase == .calibrated, wantGuidedTiltStep {
                calibration = ScreenCalibrationFrame(
                    neutralQuaternion: q,
                    rightWorld: existing.rightWorld,
                    gyroBiasBody: bias
                )
            } else {
                calibration = ScreenCalibrationFrame.fromNeutralPose(
                    quaternion: q,
                    gyroBiasBody: bias
                )
            }
            calibrationPhase = .calibrated
            telemetry.isCalibrated = true
        } else {
            calibration = nil
            calibrationPhase = .uncalibrated
            telemetry.isCalibrated = false
        }

        yawDriftOffsetDeg = 0
        poseFilterX.reset(to: 0.5)
        poseFilterY.reset(to: 0.5)
        deltaYawFilter.reset(to: nil)
        deltaPitchFilter.reset(to: nil)
        prevFilteredYawDeg = nil
        prevFilteredPitchDeg = nil
        lastHeldNormalizedX = 0.5
        lastHeldNormalizedY = 0.5
        smoothedRollDeg = 0
        smoothedPitchDeg = 0
        smoothedYawDeg = 0
        smoothedWorldGyro = .zero
        hasSmoothedValues = false
        lastDialStepAngle = 0
        postureSlouchStart = nil

        telemetry.calibrationPhase = calibrationPhase
        telemetry.relativeRollDegrees = 0
        telemetry.relativePitchDegrees = 0
        telemetry.relativeYawDegrees = 0
        telemetry.steeringNormalized = 0
        telemetry.pointerNormalizedX = 0.5
        telemetry.pointerNormalizedY = 0.5
        telemetry.lastGestureLabel = "Neutral Calibrated"
    }

    /// Starts multi-sample neutral + gyro-bias calibration.
    /// If `guidedTiltUp == true`, follows neutral capture with a gentle "Tilt UP" step so tracking
    /// aligns strictly with your screen even if earcups are rotated 90° flat inside a rubber case!
    public func beginCalibration(guidedTiltUp: Bool) {
        wantGuidedTiltStep = guidedTiltUp
        neutralSampleQuats.removeAll(keepingCapacity: true)
        neutralSampleGyros.removeAll(keepingCapacity: true)
        tiltIntegratedAxisWorld = .zero
        calibrationPhase = .samplingNeutral
        telemetry.calibrationPhase = .samplingNeutral
        telemetry.lastGestureLabel = guidedTiltUp
            ? "Step 1/2: Hold still upright..."
            : "Calibrating Neutral & Gyro Bias..."
    }

    /// Directly installs a fully custom calibration frame (useful for tests & saved profiles).
    public func setCalibrationFrame(_ frame: ScreenCalibrationFrame) {
        calibration = frame
        calibrationPhase = .calibrated
        telemetry.calibrationPhase = .calibrated
        telemetry.isCalibrated = true
        telemetry.gyroBiasMagnitudeRadPerSec = simd_length(frame.gyroBiasBody)
        yawDriftOffsetDeg = 0
        poseFilterX.reset(to: 0.5)
        poseFilterY.reset(to: 0.5)
        deltaYawFilter.reset(to: nil)
        deltaPitchFilter.reset(to: nil)
        prevFilteredYawDeg = nil
        prevFilteredPitchDeg = nil
        lastHeldNormalizedX = 0.5
        lastHeldNormalizedY = 0.5
        smoothedRollDeg = 0
        smoothedPitchDeg = 0
        smoothedYawDeg = 0
        smoothedWorldGyro = .zero
        hasSmoothedValues = false
    }

    public func resetGestureState(settleForSeconds: Double = 0.0, currentTimestamp: TimeInterval? = nil) {
        yawDriftOffsetDeg = 0
        poseFilterX.reset(to: 0.5)
        poseFilterY.reset(to: 0.5)
        deltaYawFilter.reset(to: nil)
        deltaPitchFilter.reset(to: nil)
        prevFilteredYawDeg = nil
        prevFilteredPitchDeg = nil
        lastHeldNormalizedX = 0.5
        lastHeldNormalizedY = 0.5
        smoothedRollDeg = 0
        smoothedPitchDeg = 0
        smoothedYawDeg = 0
        smoothedWorldGyro = .zero
        hasSmoothedValues = false
        lastDialStepAngle = 0
        postureSlouchStart = nil
        prevTouchCount = 0
        prevPrimaryFingerID = nil
        prevTouchCentroid = nil
        touchMaxFingers = 0
        touchTotalTravel = 0
        touchVolumeAccumulator = 0
        touchSwipeTriggered = false
        isDragging = false
        chinDipHoldStart = nil
        telemetry.steeringNormalized = 0
        telemetry.isSlouching = false
        telemetry.isDraggingActive = false
        if settleForSeconds > 0, let ts = currentTimestamp {
            settleUntilTimestamp = ts + settleForSeconds
        } else {
            settleUntilTimestamp = -10
        }
    }

    public func setExternalDragState(_ active: Bool) {
        isDragging = active
        chinDipHoldStart = nil
        telemetry.isDraggingActive = active
        telemetry.lastGestureLabel = active ? "✊ Drag Hold ON" : "🖐️ Drag Released"
    }

    // MARK: - World-Frame Rotation & Euler Math

    /// Computes relative (roll, pitch, yaw) in degrees in the calibrated World Screen Frame!
    /// Because deltaQ = q_current * q_neutral⁻¹ operates in CoreMotion's gravity-aligned World frame:
    /// - Yaw (Left/Right) is ALWAYS rotation around World UP (0,0,1)
    /// - Pitch (Up/Down) is ALWAYS rotation around calibrated Screen Right
    /// - Roll (Steering Wheel) is ALWAYS rotation around calibrated Screen Forward
    /// This stays true even if headphones are tilted or swiveled 90° flat inside a rubber case!
    public static func screenRelativeAnglesDegrees(
        frame: ScreenCalibrationFrame,
        current: simd_quatd
    ) -> (roll: Double, pitch: Double, yaw: Double) {
        var qDeltaWorld = (current.normalized * frame.neutralQuaternion.inverse).normalized
        if qDeltaWorld.real < 0 {
            qDeltaWorld = -qDeltaWorld
        }

        let v = qDeltaWorld.imag
        let vLen = simd_length(v)
        guard vLen > 1e-7 else {
            return (0, 0, 0)
        }

        let angleRad = 2.0 * atan2(vLen, qDeltaWorld.real)
        let rotVecDeg = (v / vLen) * (angleRad * 180.0 / Double.pi)

        // Right-hand rule projections:
        // +rot around upWorld turns forward LEFT, so turning RIGHT = -dot(rotVec, upWorld)
        let yawRightDeg = -simd_dot(rotVecDeg, frame.upWorld)
        // +rot around rightWorld pitches forward UP toward upWorld
        let pitchUpDeg = simd_dot(rotVecDeg, frame.rightWorld)
        // +rot around forwardWorld rolls top clockwise RIGHT
        let rollRightDeg = simd_dot(rotVecDeg, frame.forwardWorld)

        return (rollRightDeg, pitchUpDeg, yawRightDeg)
    }

    /// Projects bias-subtracted body gyroscope vector into calibrated Screen Frame rates (rad/s):
    /// returns (yawRightRate, pitchUpRate, rollRightRate).
    public static func screenAngularRates(
        frame: ScreenCalibrationFrame,
        currentQuaternion: simd_quatd,
        bodyRotationRate: SIMD3<Double>
    ) -> (yawRight: Double, pitchUp: Double, rollRight: Double) {
        let unbiasedBody = bodyRotationRate - frame.gyroBiasBody
        let omegaWorld = currentQuaternion.normalized.act(unbiasedBody)
        let yawRight = -simd_dot(omegaWorld, frame.upWorld)
        let pitchUp = simd_dot(omegaWorld, frame.rightWorld)
        let rollRight = simd_dot(omegaWorld, frame.forwardWorld)
        return (yawRight, pitchUp, rollRight)
    }

    /// Angle (degrees) between headphone's local Z-axis and true vertical gravity (0° = upright, ~90° = flat in case).
    public static func earcupTiltFromUprightDegrees(gravity: SIMD3<Double>) -> Double {
        let len = simd_length(gravity)
        guard len > 0.2 else { return 0 }
        let g = gravity / len
        // Upright AirPods Max have gravity ≈ (0, 0, -1)
        let cosAngle = min(max(-g.z, -1.0), 1.0)
        return acos(cosAngle) * (180.0 / Double.pi)
    }

    // MARK: - Headphone IMU Processing

    public func processMotion(
        _ sample: MotionSample,
        mode: SteerModeID,
        settings: SteerSettings,
        isScrollSwipeHeld: Bool = false
    ) -> [SteerAction] {
        let dt: Double
        if let prev = lastSampleTimestamp {
            let gap = sample.timestamp - prev
            // Long gap (> 1.2s, e.g. reconnect / putting headphones back on): settle cleanly without cursor jump
            if gap > 1.2 {
                if let existing = calibration {
                    calibration = ScreenCalibrationFrame(
                        neutralQuaternion: sample.quaternion,
                        rightWorld: existing.rightWorld,
                        gyroBiasBody: existing.gyroBiasBody
                    )
                } else {
                    calibration = ScreenCalibrationFrame.fromNeutralPose(quaternion: sample.quaternion)
                }
                poseFilterX.reset(to: 0.5)
                poseFilterY.reset(to: 0.5)
                lastHeldNormalizedX = 0.5
                lastHeldNormalizedY = 0.5
                yawDriftOffsetDeg = 0
                hasSmoothedValues = false
                settleUntilTimestamp = sample.timestamp + 0.45
            }
            dt = min(max(gap, 0.002), 0.1)
        } else {
            dt = 0.016
        }
        lastSampleTimestamp = sample.timestamp

        telemetry.earcupTiltFromUprightDeg = Self.earcupTiltFromUprightDegrees(gravity: sample.gravity)

        // Handle active multi-sample / guided calibration state machine
        if calibrationPhase == .samplingNeutral {
            return stepNeutralSampling(sample: sample)
        } else if calibrationPhase == .waitingForTiltUp {
            return stepGuidedTiltUp(sample: sample, dt: dt)
        }

        // Auto-initialize upright-forward frame on very first sample if user hasn't calibrated yet
        if calibration == nil {
            calibration = ScreenCalibrationFrame.fromNeutralPose(quaternion: sample.quaternion)
            calibrationPhase = .calibrated
            telemetry.calibrationPhase = .calibrated
            telemetry.isCalibrated = true
        }
        guard let frame = calibration else { return [] }

        // 1. Compute World-Frame Screen Angles & World-Frame Unbiased Angular Rates
        let angles = Self.screenRelativeAnglesDegrees(frame: frame, current: sample.quaternion)
        let rates = Self.screenAngularRates(
            frame: frame,
            currentQuaternion: sample.quaternion,
            bodyRotationRate: sample.rotationRate
        )

        let unbiasedGyroMag = simd_length(sample.rotationRate - frame.gyroBiasBody)
        let isStationary = unbiasedGyroMag < 0.025
        telemetry.isStationary = isStationary
        telemetry.gyroBiasMagnitudeRadPerSec = simd_length(frame.gyroBiasBody)

        // Slow stationary gyro-bias tracking when dead still (absorbs thermal bias drift over long sessions)
        if isStationary && simd_length(sample.rotationRate) < 0.18 {
            let updatedBias = frame.gyroBiasBody + 0.015 * (sample.rotationRate - frame.gyroBiasBody)
            calibration = ScreenCalibrationFrame(
                neutralQuaternion: frame.neutralQuaternion,
                rightWorld: frame.rightWorld,
                gyroBiasBody: updatedBias
            )
        }

        let alpha = min(max(settings.smoothingAlpha, 0.05), 1.0)
        if !hasSmoothedValues {
            smoothedRollDeg = angles.roll
            smoothedPitchDeg = angles.pitch
            smoothedYawDeg = angles.yaw
            smoothedWorldGyro = SIMD3<Double>(rates.pitchUp, rates.rollRight, rates.yawRight)
            hasSmoothedValues = true
        } else {
            smoothedRollDeg += alpha * (angles.roll - smoothedRollDeg)
            smoothedPitchDeg += alpha * (angles.pitch - smoothedPitchDeg)
            smoothedYawDeg += alpha * (angles.yaw - smoothedYawDeg)
            let gyroAlpha = min(max(alpha * 1.5, 0.30), 1.0)
            let targetGyro = SIMD3<Double>(rates.pitchUp, rates.rollRight, rates.yawRight)
            smoothedWorldGyro += gyroAlpha * (targetGyro - smoothedWorldGyro)
        }

        telemetry.relativeRollDegrees = smoothedRollDeg
        telemetry.relativePitchDegrees = smoothedPitchDeg
        telemetry.relativeYawDegrees = smoothedYawDeg - yawDriftOffsetDeg

        // Project userAcceleration into World Screen Forward AND World Up (+Z)
        // World Up (+Z) detects sudden upward head surges cleanly without colliding with backward nods!
        let accelWorld = sample.quaternion.normalized.act(sample.userAcceleration)
        let surgeUpG = simd_dot(accelWorld, frame.upWorld)
        var forwardG: Double
        switch settings.impulseAxis {
        case .zAxis:
            let screenForwardG = simd_dot(accelWorld, frame.forwardWorld)
            forwardG = abs(screenForwardG) >= abs(sample.userAcceleration.z) * 0.7 ? screenForwardG : sample.userAcceleration.z
        case .yAxis:
            forwardG = sample.userAcceleration.y
        case .xAxis:
            forwardG = sample.userAcceleration.x
        }
        if settings.invertImpulseSign { forwardG = -forwardG }
        telemetry.forwardImpulseG = forwardG
        telemetry.isScrollSwipeModeActive = isScrollSwipeHeld

        // Fast angular snap acceleration (rad/s^2) for sudden Left/Right window swipe classification
        let yawSnapAccel = (rates.yawRight - prevRawYawRightRate) / max(dt, 0.005)
        prevRawYawRightRate = rates.yawRight

        // Full Left/Right Game Steering angle (supports Subtle Head Turn, Wheel Roll, or Auto-Blend!)
        let relYawClean = smoothedYawDeg - yawDriftOffsetDeg
        let rawSteerDeg: Double
        let effectiveMaxLock: Double
        switch settings.gameSteerAxis {
        case .headYaw:
            rawSteerDeg = relYawClean
            effectiveMaxLock = min(settings.steeringMaxAngleDegrees, 18.0)
        case .wheelRoll:
            rawSteerDeg = smoothedRollDeg
            effectiveMaxLock = settings.steeringMaxAngleDegrees
        case .autoBlend:
            // Picks whichever steering motion (head glance or wheel turn) has the stronger clear input!
            if settings.swapRollAndYawForSteering {
                rawSteerDeg = relYawClean
                effectiveMaxLock = min(settings.steeringMaxAngleDegrees, 18.0)
            } else if abs(smoothedRollDeg) >= abs(relYawClean) * 0.85 {
                rawSteerDeg = smoothedRollDeg
                effectiveMaxLock = settings.steeringMaxAngleDegrees
            } else {
                rawSteerDeg = relYawClean
                effectiveMaxLock = min(settings.steeringMaxAngleDegrees, 18.0)
            }
        }
        let signedSteerDeg = settings.invertSteeringAxis ? -rawSteerDeg : rawSteerDeg
        let normSteer = normalizeSteering(
            angleDegrees: signedSteerDeg,
            deadzone: settings.steeringDeadzoneDegrees,
            maxLock: effectiveMaxLock
        )
        telemetry.steeringNormalized = normSteer

        guard mode != .off else { return [] }
        guard sample.timestamp >= settleUntilTimestamp else { return [] }

        var actions: [SteerAction] = []

        switch mode {
        case .seamlessMultiInput, .maxWheelCursor, .proHeadCursor, .proAirWand, .hybridAirMouse:
            let allowClicks = settings.enableClicksAndTyping && (mode != .hybridAirMouse)
            actions.append(contentsOf: handleCursorMode(
                sample: sample,
                dt: dt,
                relYawDeg: smoothedYawDeg - yawDriftOffsetDeg,
                relPitchDeg: smoothedPitchDeg,
                relRollDeg: smoothedRollDeg,
                yawRightRate: rates.yawRight,
                pitchUpRate: rates.pitchUp,
                rollRightRate: rates.rollRight,
                yawSnapAccel: yawSnapAccel,
                surgeUpG: surgeUpG,
                isStationary: isStationary,
                forwardG: forwardG,
                enablePushPullClick: allowClicks,
                isScrollSwipeHeld: isScrollSwipeHeld,
                forceSeamlessDelta: (mode == .seamlessMultiInput),
                settings: settings
            ))

        case .maxRacingWheel:
            actions.append(.steerGame(normalized: normSteer))

        case .maxScrollWheel:
            let scrollAngle = applyDeadzone(signedSteerDeg, deadzone: settings.steeringDeadzoneDegrees)
            if abs(scrollAngle) > 0.01 {
                let speed = -scrollAngle * 1.1 * settings.cursorSensitivity
                actions.append(.scrollPixels(dx: 0, dy: speed))
            }

        case .maxVolumeDial:
            let deltaAngle = signedSteerDeg - lastDialStepAngle
            if deltaAngle >= 10.0 {
                lastDialStepAngle = signedSteerDeg
                actions.append(.mediaCommand(.volumeUp))
                recordGesture("Volume Up", at: sample.timestamp)
            } else if deltaAngle <= -10.0 {
                lastDialStepAngle = signedSteerDeg
                actions.append(.mediaCommand(.volumeDown))
                recordGesture("Volume Down", at: sample.timestamp)
            }
            if settings.enableClicksAndTyping && sample.timestamp - lastClickTimestamp >= settings.clickCooldownSeconds {
                if forwardG >= settings.clickPushThresholdG {
                    lastClickTimestamp = sample.timestamp
                    actions.append(.mediaCommand(.playPause))
                    recordGesture("Play / Pause", at: sample.timestamp)
                }
            }

        case .maxPresentationClicker:
            guard settings.enableClicksAndTyping else { break }
            if sample.timestamp - lastDiscreteGestureTimestamp >= 0.65 {
                if signedSteerDeg > 22.0 {
                    lastDiscreteGestureTimestamp = sample.timestamp
                    actions.append(.pressKey(.rightArrow))
                    recordGesture("Next Slide →", at: sample.timestamp)
                } else if signedSteerDeg < -22.0 {
                    lastDiscreteGestureTimestamp = sample.timestamp
                    actions.append(.pressKey(.leftArrow))
                    recordGesture("← Prev Slide", at: sample.timestamp)
                }
            }
            if sample.timestamp - lastClickTimestamp >= settings.clickCooldownSeconds,
               forwardG >= settings.clickPushThresholdG {
                lastClickTimestamp = sample.timestamp
                actions.append(.singleClick)
                recordGesture("Slide Click", at: sample.timestamp)
            }

        case .maxSpaceSwitcher:
            guard settings.enableClicksAndTyping else { break }
            if sample.timestamp - lastDiscreteGestureTimestamp >= 0.70 {
                if signedSteerDeg > 24.0 {
                    lastDiscreteGestureTimestamp = sample.timestamp
                    actions.append(.pressKey(.spaceRight))
                    recordGesture("Space Right →", at: sample.timestamp)
                } else if signedSteerDeg < -24.0 {
                    lastDiscreteGestureTimestamp = sample.timestamp
                    actions.append(.pressKey(.spaceLeft))
                    recordGesture("← Space Left", at: sample.timestamp)
                } else if smoothedPitchDeg > 22.0 {
                    lastDiscreteGestureTimestamp = sample.timestamp
                    actions.append(.pressKey(.missionControl))
                    recordGesture("Mission Control", at: sample.timestamp)
                }
            }

        case .maxZoomLoupe:
            guard settings.enableClicksAndTyping else { break }
            let deltaAngle = signedSteerDeg - lastDialStepAngle
            if deltaAngle >= 14.0 {
                lastDialStepAngle = signedSteerDeg
                actions.append(.pressKey(.zoomIn))
                recordGesture("Zoom In (⌘+)", at: sample.timestamp)
            } else if deltaAngle <= -14.0 {
                lastDialStepAngle = signedSteerDeg
                actions.append(.pressKey(.zoomOut))
                recordGesture("Zoom Out (⌘-)", at: sample.timestamp)
            }

        case .maxPostureCoach:
            let slouch = -smoothedPitchDeg
            if slouch >= settings.postureSlouchAngleDegrees {
                telemetry.isSlouching = true
                if postureSlouchStart == nil {
                    postureSlouchStart = sample.timestamp
                } else if sample.timestamp - (postureSlouchStart ?? sample.timestamp) >= 3.0,
                          sample.timestamp - lastPostureAlert >= 12.0 {
                    lastPostureAlert = sample.timestamp
                    actions.append(.postureAlert(slouchDegrees: slouch))
                    recordGesture("Sit Upright (\(Int(slouch))°)", at: sample.timestamp)
                }
            } else {
                telemetry.isSlouching = false
                postureSlouchStart = nil
            }

        case .proNodShakeConfirm:
            guard settings.enableClicksAndTyping else { break }
            if sample.timestamp - lastDiscreteGestureTimestamp >= 0.70 {
                if abs(rates.pitchUp) > 2.6 && abs(rates.yawRight) < 1.6 {
                    lastDiscreteGestureTimestamp = sample.timestamp
                    actions.append(.pressKey(.returnKey))
                    recordGesture("Nod → Confirm (Return)", at: sample.timestamp)
                } else if abs(rates.yawRight) > 3.0 && abs(rates.pitchUp) < 1.6 {
                    lastDiscreteGestureTimestamp = sample.timestamp
                    actions.append(.pressKey(.escapeKey))
                    recordGesture("Shake → Cancel (Esc)", at: sample.timestamp)
                }
            }

        case .proReaderScroller:
            let tilt = applyDeadzone(smoothedPitchDeg, deadzone: 7.0)
            if abs(tilt) > 0.01 {
                let pixels = tilt * 1.4 * settings.cursorSensitivity
                actions.append(.scrollPixels(dx: 0, dy: pixels))
            }

        case .proEarTiltTabs:
            guard settings.enableClicksAndTyping else { break }
            if sample.timestamp - lastDiscreteGestureTimestamp >= 0.55 {
                if smoothedRollDeg > 18.0 {
                    lastDiscreteGestureTimestamp = sample.timestamp
                    actions.append(.pressKey(.nextTab))
                    recordGesture("Next Tab (⌃Tab)", at: sample.timestamp)
                } else if smoothedRollDeg < -18.0 {
                    lastDiscreteGestureTimestamp = sample.timestamp
                    actions.append(.pressKey(.prevTab))
                    recordGesture("Prev Tab (⌃⇧Tab)", at: sample.timestamp)
                }
            }

        case .off, .mouseMidAirTrackpad, .mouseCouchRemote, .mouseFidgetScrub, .mouseMacroPad:
            break
        }

        return actions
    }

    // MARK: - Calibration State Machine

    private func stepNeutralSampling(sample: MotionSample) -> [SteerAction] {
        neutralSampleQuats.append(sample.quaternion.normalized)
        neutralSampleGyros.append(sample.rotationRate)
        telemetry.calibrationPhase = .samplingNeutral

        guard neutralSampleQuats.count >= targetNeutralSampleCount else {
            return []
        }

        // Average quaternion in consistent hemisphere
        let refQ = neutralSampleQuats[0]
        var sumVec = SIMD4<Double>(0, 0, 0, 0)
        for q in neutralSampleQuats {
            let dot = simd_dot(q.vector, refQ.vector)
            sumVec += (dot >= 0 ? q.vector : -q.vector)
        }
        let avgQuat = simd_quatd(vector: simd_normalize(sumVec))

        // Average stationary gyro DC bias (clamped safely if user moved slightly)
        let avgGyro = neutralSampleGyros.reduce(SIMD3<Double>.zero, +) / Double(neutralSampleGyros.count)
        let safeBias = simd_length(avgGyro) < 0.25 ? avgGyro : .zero

        calibration = ScreenCalibrationFrame.fromNeutralPose(
            quaternion: avgQuat,
            gyroBiasBody: safeBias
        )
        telemetry.gyroBiasMagnitudeRadPerSec = simd_length(safeBias)

        if wantGuidedTiltStep {
            calibrationPhase = .waitingForTiltUp
            tiltStepStartTimestamp = sample.timestamp
            tiltIntegratedAxisWorld = .zero
            telemetry.calibrationPhase = .waitingForTiltUp
            telemetry.lastGestureLabel = "Step 2/2: Gently tilt/look UP ~10° now!"
            return [.statusToast("Step 2/2: Gently tilt UP ~10° to lock your screen Up/Down axis!")]
        } else {
            calibrationPhase = .calibrated
            telemetry.calibrationPhase = .calibrated
            telemetry.isCalibrated = true
            yawDriftOffsetDeg = 0
            poseFilterX.reset(to: 0.5)
            poseFilterY.reset(to: 0.5)
            lastHeldNormalizedX = 0.5
            lastHeldNormalizedY = 0.5
            hasSmoothedValues = false
            telemetry.lastGestureLabel = "Neutral & Gyro Bias Calibrated"
            return [.statusToast("Calibrated Neutral Pose (Gyro Bias: \(String(format: "%.3f", simd_length(safeBias))) rad/s)")]
        }
    }

    private func stepGuidedTiltUp(sample: MotionSample, dt: Double) -> [SteerAction] {
        guard let baseFrame = calibration else {
            calibrationPhase = .uncalibrated
            return []
        }

        let unbiasedBody = sample.rotationRate - baseFrame.gyroBiasBody
        let omegaWorld = sample.quaternion.normalized.act(unbiasedBody)
        // Project angular velocity onto horizontal XY plane — tilting UP rotates cleanly around screen rightWorld!
        let horizOmega = SIMD3<Double>(omegaWorld.x, omegaWorld.y, 0)
        if simd_length(horizOmega) > 0.08 {
            tiltIntegratedAxisWorld += horizOmega * dt
        }

        let accumulatedRad = simd_length(tiltIntegratedAxisWorld)
        let timedOut = (sample.timestamp - tiltStepStartTimestamp) > 4.0

        // Complete as soon as user has tilted ~8 degrees (~0.14 rad) or timed out
        if accumulatedRad >= 0.14 || timedOut {
            let discoveredRight: SIMD3<Double>
            if accumulatedRad >= 0.08 {
                discoveredRight = simd_normalize(tiltIntegratedAxisWorld)
            } else {
                discoveredRight = baseFrame.rightWorld
            }
            calibration = ScreenCalibrationFrame(
                neutralQuaternion: baseFrame.neutralQuaternion,
                rightWorld: discoveredRight,
                gyroBiasBody: baseFrame.gyroBiasBody
            )
            calibrationPhase = .calibrated
            telemetry.calibrationPhase = .calibrated
            telemetry.isCalibrated = true
            yawDriftOffsetDeg = 0
            poseFilterX.reset(to: 0.5)
            poseFilterY.reset(to: 0.5)
            lastHeldNormalizedX = 0.5
            lastHeldNormalizedY = 0.5
            hasSmoothedValues = false
            settleUntilTimestamp = sample.timestamp + 0.35
            let msg = accumulatedRad >= 0.08
                ? "Guided Case/Head Axis Locked! Works in any orientation."
                : "Guided step timed out — using upright default axis."
            telemetry.lastGestureLabel = msg
            return [.statusToast(msg)]
        }

        return []
    }

    // MARK: - Cursor Control Engine (Relative Pose / World Air-Mouse / Tilt Joystick)

    private func handleCursorMode(
        sample: MotionSample,
        dt: Double,
        relYawDeg: Double,
        relPitchDeg: Double,
        relRollDeg: Double,
        yawRightRate: Double,
        pitchUpRate: Double,
        rollRightRate: Double,
        yawSnapAccel: Double,
        surgeUpG: Double,
        isStationary: Bool,
        forwardG: Double,
        enablePushPullClick: Bool,
        isScrollSwipeHeld: Bool = false,
        forceSeamlessDelta: Bool = false,
        settings: SteerSettings
    ) -> [SteerAction] {
        var actions: [SteerAction] = []

        // 1. Hands-Free Smooth Head Scrolling (triggered by 3x Crown toggle, gentle Ear-Tilt ±14°, or Hold button)
        let earTiltEngaged = settings.enableEarTiltScroll && abs(relRollDeg) >= 14.0
        let scrollModeActive = isScrollSwipeHeld || earTiltEngaged
        telemetry.isScrollSwipeModeActive = scrollModeActive

        if scrollModeActive {
            if !wasScrollSwipeHeld {
                wasScrollSwipeHeld = true
                scrollAnchorPitchDeg = relPitchDeg
                scrollAnchorYawDeg = relYawDeg
                recordGesture(earTiltEngaged ? "📜 Ear-Tilt Smooth Scroll" : "📜 Hands-Free Head Scroll", at: sample.timestamp)
            }

            prevFilteredYawDeg = nil
            prevFilteredPitchDeg = nil

            let dPitch = relPitchDeg - scrollAnchorPitchDeg
            let pitchScroll = applyDeadzone(dPitch, deadzone: 2.0)
            if abs(pitchScroll) > 0.01 {
                let speed = signedPow(pitchScroll, 1.28) * 1.35 * settings.scrollSpeedMultiplier
                actions.append(.scrollPixels(dx: 0, dy: speed))
            }

            // While in scroll mode (via Crown toggle or Hold), turning Left/Right also swipes windows cleanly
            if isScrollSwipeHeld {
                let dYaw = relYawDeg - scrollAnchorYawDeg
                if sample.timestamp - lastWindowSwipeTimestamp >= 0.52 {
                    if dYaw >= 14.0 {
                        lastWindowSwipeTimestamp = sample.timestamp
                        scrollAnchorYawDeg = relYawDeg
                        let goRight = !settings.invertSwipeDirection
                        let key: SteerVirtualKey = (settings.windowSwipeStyle == .macOSSpaces)
                            ? (goRight ? .spaceRight : .spaceLeft)
                            : (goRight ? .nextWindow : .prevWindow)
                        actions.append(.pressKey(key))
                        recordGesture(goRight ? "➡️ Swipe Right Window/Space" : "⬅️ Swipe Left Window/Space", at: sample.timestamp)
                    } else if dYaw <= -14.0 {
                        lastWindowSwipeTimestamp = sample.timestamp
                        scrollAnchorYawDeg = relYawDeg
                        let goLeft = !settings.invertSwipeDirection
                        let key: SteerVirtualKey = (settings.windowSwipeStyle == .macOSSpaces)
                            ? (goLeft ? .spaceLeft : .spaceRight)
                            : (goLeft ? .prevWindow : .nextWindow)
                        actions.append(.pressKey(key))
                        recordGesture(goLeft ? "⬅️ Swipe Left Window/Space" : "➡️ Swipe Right Window/Space", at: sample.timestamp)
                    }
                }
            }
            return actions
        } else if wasScrollSwipeHeld {
            wasScrollSwipeHeld = false
            prevFilteredYawDeg = nil
            prevFilteredPitchDeg = nil
        }

        // 2. FAST NATURAL GESTURE ANALYZER (Zero awkward angle holds — clean separation between all 4 gestures!)
        if settings.enableClicksAndTyping {
            // 2A. Sudden Upward Head Surge (+Z linear acceleration) -> Swipe Up (Mission Control)
            // Checked first so vertical surge NEVER collides with Backward Nod (Double Click)!
            if settings.enableSwipeUpGesture &&
               sample.timestamp - lastWindowSwipeTimestamp >= 0.65 &&
               sample.timestamp - lastPitchGestureTimestamp >= 0.35 &&
               surgeUpG >= settings.surgeUpThresholdG {
                lastWindowSwipeTimestamp = sample.timestamp
                lastPitchGestureTimestamp = sample.timestamp
                cursorFreezeUntil = sample.timestamp + 0.24
                prevFilteredYawDeg = nil
                prevFilteredPitchDeg = nil
                actions.append(.pressKey(.missionControl))
                recordGesture("⬆️ Sudden Surge Up → Swipe Up (Mission Control)", at: sample.timestamp)
                return actions
            }

            // 2B. Sudden Quick Left/Right Snap-Flick -> Swipe Between Windows/Spaces!
            // Analyzes BOTH peak angular velocity AND crisp snap acceleration so smooth cursor panning never false-triggers!
            if settings.enableSnapWindowSwipe &&
               sample.timestamp - lastWindowSwipeTimestamp >= 0.58 &&
               abs(pitchUpRate) < 1.8 {
                let isSharpRightSnap = (yawRightRate >= settings.snapSwipeRateRadPerSec) && (yawSnapAccel >= settings.snapSwipeAccelRadPerSec2)
                let isSharpLeftSnap = (yawRightRate <= -settings.snapSwipeRateRadPerSec) && (yawSnapAccel <= -settings.snapSwipeAccelRadPerSec2)

                if isSharpRightSnap || isSharpLeftSnap {
                    lastWindowSwipeTimestamp = sample.timestamp
                    cursorFreezeUntil = sample.timestamp + 0.22
                    prevFilteredYawDeg = nil
                    prevFilteredPitchDeg = nil
                    let rawRight = isSharpRightSnap
                    let effectiveRight = settings.invertSwipeDirection ? !rawRight : rawRight
                    let key: SteerVirtualKey = (settings.windowSwipeStyle == .macOSSpaces)
                        ? (effectiveRight ? .spaceRight : .spaceLeft)
                        : (effectiveRight ? .nextWindow : .prevWindow)
                    actions.append(.pressKey(key))
                    recordGesture(effectiveRight ? "⚡ Flick Right → Right Window" : "⚡ Flick Left → Left Window", at: sample.timestamp)
                    return actions
                }
            }

            // Optional Ear-Tilt swipe (off by default, available in Tuning)
            if settings.enableHandsFreeEarTiltSwipe && sample.timestamp - lastWindowSwipeTimestamp >= 0.72 && abs(yawRightRate) < 1.5 {
                if relRollDeg >= 18.0 {
                    lastWindowSwipeTimestamp = sample.timestamp
                    let key: SteerVirtualKey = (settings.windowSwipeStyle == .macOSSpaces) ? .spaceRight : .nextWindow
                    actions.append(.pressKey(key))
                    recordGesture("🎧 Ear-Tilt → Next Space/Window", at: sample.timestamp)
                    return actions
                } else if relRollDeg <= -18.0 {
                    lastWindowSwipeTimestamp = sample.timestamp
                    let key: SteerVirtualKey = (settings.windowSwipeStyle == .macOSSpaces) ? .spaceLeft : .prevWindow
                    actions.append(.pressKey(key))
                    recordGesture("🎧 Ear-Tilt ← Prev Space/Window", at: sample.timestamp)
                    return actions
                }
            }
        }

        // 3. NATURAL NOD CLICK (Forward Nod = Click, Backward Nod = Double Click) — Zero Rebound Errors!
        if enablePushPullClick {
            let pushThresh = min(settings.clickPushThresholdG, settings.clickSensitivityPreset.pushG)
            let pullThresh = min(settings.clickPullThresholdG, settings.clickSensitivityPreset.pullG)
            let nodThresh = settings.clickSensitivityPreset.nodRateRadPerSec

            // Pre-freeze right before nod peak (0.88x threshold) so normal vertical cursor moves NEVER freeze!
            if settings.enableNodClick && abs(pitchUpRate) >= nodThresh * 0.88 && abs(yawRightRate) < 1.15 {
                cursorFreezeUntil = max(cursorFreezeUntil, sample.timestamp + settings.clickFreezeCursorSeconds)
                prevFilteredYawDeg = nil
                prevFilteredPitchDeg = nil
            } else if abs(forwardG) >= min(pushThresh, pullThresh) * 0.78 && surgeUpG < settings.surgeUpThresholdG * 0.85 {
                cursorFreezeUntil = max(cursorFreezeUntil, sample.timestamp + settings.clickFreezeCursorSeconds)
            }

            // Strict 0.44s pitch-gesture rebound lockout prevents returning your head upright from ever misfiring the opposite click!
            let nodReady = (sample.timestamp - lastPitchGestureTimestamp) >= 0.44
            let pushReady = (sample.timestamp - lastClickTimestamp) >= settings.clickCooldownSeconds

            if settings.enableNodClick && nodReady && abs(yawRightRate) < 1.15 && surgeUpG < settings.surgeUpThresholdG * 0.85 {
                if pitchUpRate <= -nodThresh {
                    lastPitchGestureTimestamp = sample.timestamp
                    lastClickTimestamp = sample.timestamp
                    cursorFreezeUntil = sample.timestamp + settings.clickFreezeCursorSeconds
                    prevFilteredYawDeg = nil
                    prevFilteredPitchDeg = nil
                    chinDipHoldStart = nil

                    if isDragging {
                        // Nod while holding drag -> smoothly release/drop!
                        isDragging = false
                        telemetry.isDraggingActive = false
                        actions.append(.endDrag)
                        recordGesture("🖐️ Nod → Drop Drag", at: sample.timestamp)
                    } else {
                        actions.append(.singleClick)
                        recordGesture("👇 Nod Forward → Single Click", at: sample.timestamp)
                    }
                } else if pitchUpRate >= nodThresh {
                    lastPitchGestureTimestamp = sample.timestamp
                    lastClickTimestamp = sample.timestamp
                    cursorFreezeUntil = sample.timestamp + settings.clickFreezeCursorSeconds
                    prevFilteredYawDeg = nil
                    prevFilteredPitchDeg = nil
                    chinDipHoldStart = nil

                    if isDragging {
                        isDragging = false
                        telemetry.isDraggingActive = false
                        actions.append(.endDrag)
                        recordGesture("🖐️ Nod → Drop Drag", at: sample.timestamp)
                    } else {
                        actions.append(.doubleClick)
                        recordGesture("👆👆 Nod Backward → Double Click", at: sample.timestamp)
                    }
                }
            } else if pushReady && nodReady && surgeUpG < settings.surgeUpThresholdG * 0.85 {
                // Wheel-grip forward push / back pull fallback when holding headphones in hands
                if forwardG >= pushThresh {
                    lastClickTimestamp = sample.timestamp
                    lastPitchGestureTimestamp = sample.timestamp
                    cursorFreezeUntil = sample.timestamp + settings.clickFreezeCursorSeconds
                    prevFilteredYawDeg = nil
                    prevFilteredPitchDeg = nil
                    actions.append(.singleClick)
                    recordGesture("👆 Push Forward → Single Click", at: sample.timestamp)
                } else if forwardG <= -pullThresh {
                    lastClickTimestamp = sample.timestamp
                    lastPitchGestureTimestamp = sample.timestamp
                    cursorFreezeUntil = sample.timestamp + settings.clickFreezeCursorSeconds
                    prevFilteredYawDeg = nil
                    prevFilteredPitchDeg = nil
                    actions.append(.doubleClick)
                    recordGesture("👆👆 Pull Back → Double Click", at: sample.timestamp)
                }
            }
        }

        // 3B. Hands-Free Gentle Chin-Dip Hold -> Smooth Cursor Hold & Drag!
        if enablePushPullClick && settings.enableNodHoldDrag && !isDragging {
            let isCalmChinDip = (relPitchDeg <= -10.5) && (abs(pitchUpRate) < 0.75) && (abs(yawRightRate) < 0.75)
            if isCalmChinDip {
                if let start = chinDipHoldStart {
                    if (sample.timestamp - start) >= settings.nodHoldDragSeconds {
                        chinDipHoldStart = nil
                        isDragging = true
                        telemetry.isDraggingActive = true
                        lastPitchGestureTimestamp = sample.timestamp
                        lastClickTimestamp = sample.timestamp
                        prevFilteredYawDeg = nil
                        prevFilteredPitchDeg = nil
                        actions.append(.beginDrag)
                        recordGesture("✊ Drag Hold ON (Nod or Crown to Drop)", at: sample.timestamp)
                        return actions
                    }
                } else {
                    chinDipHoldStart = sample.timestamp
                }
            } else {
                chinDipHoldStart = nil
            }
        } else {
            chinDipHoldStart = nil
        }

        let isFrozen = enablePushPullClick && (sample.timestamp < cursorFreezeUntil)
        telemetry.isCursorFrozenForClick = isFrozen
        guard !isFrozen else { return actions }

        // 4. Optional Auto-Dwell Click (move to target, pause steadily for dwellClickSeconds -> effortless click!)
        if enablePushPullClick && settings.enableDwellClick {
            if isStationary {
                if dwellMovedSinceLastClick {
                    if let start = dwellStartTimestamp {
                        if (sample.timestamp - start) >= settings.dwellClickSeconds {
                            dwellStartTimestamp = nil
                            dwellMovedSinceLastClick = false
                            lastClickTimestamp = sample.timestamp
                            actions.append(.singleClick)
                            recordGesture("🎯 Dwell Pause → Click", at: sample.timestamp)
                            return actions
                        }
                    } else {
                        dwellStartTimestamp = sample.timestamp
                    }
                }
            } else {
                dwellStartTimestamp = nil
                dwellMovedSinceLastClick = true
            }
        }

        let effectiveStyle: CursorControlStyle = forceSeamlessDelta ? .seamlessRelativeDelta : settings.cursorStyle

        switch effectiveStyle {
        case .seamlessRelativeDelta:
            // Pure Relative-Delta Cooperative Head Tracking:
            // - Ultra-responsive to small comfortable 6°-10° glances (never extreme motions!)
            // - Dead still (0.0 px) when head rests, completely immune to slow 6-DoF yaw drift!
            let rawH = settings.swapRollAndYawForSteering ? relRollDeg : relYawDeg
            let signedH = settings.invertHorizontalAxis ? -rawH : rawH
            let signedV = settings.invertVerticalAxis ? relPitchDeg : -relPitchDeg

            let filtH = deltaYawFilter.filter(
                value: signedH,
                dt: dt,
                minCutoff: settings.oneEuroMinCutoff,
                beta: settings.oneEuroBeta
            )
            let filtV = deltaPitchFilter.filter(
                value: signedV,
                dt: dt,
                minCutoff: settings.oneEuroMinCutoff,
                beta: settings.oneEuroBeta
            )

            defer {
                prevFilteredYawDeg = filtH
                prevFilteredPitchDeg = filtV
            }

            guard let lastH = prevFilteredYawDeg, let lastV = prevFilteredPitchDeg else {
                return actions
            }

            // Steady velocity gate (1.25 deg/s) keeps cursor rock-solid while aiming; smooth 15-20% slower glide!
            let dH = filtH - lastH
            let dV = filtV - lastV
            let speedDegPerSec = hypot(dH, dV) / max(dt, 0.002)
            let noiseGateDegPerSec = 1.25

            guard !isStationary && speedDegPerSec > noiseGateDegPerSec else {
                return actions
            }

            let gateScale = min(max((speedDegPerSec - noiseGateDegPerSec) / 2.6, 0.0), 1.0)

            // Calm, exact ~50% slower, super-controllable cursor curve (extra steady 0.85x precision while dragging!)
            let dragPrecisionFactor = isDragging ? 0.85 : 1.0
            let basePxPerDegH = (1180.0 / max(settings.poseHorizontalRangeDegrees, 5.0)) * settings.cursorSensitivity * dragPrecisionFactor
            let basePxPerDegV = (760.0 / max(settings.poseVerticalRangeDegrees, 4.0)) * settings.cursorSensitivity * dragPrecisionFactor
            let normalizedSpeed = min(speedDegPerSec / 40.0, 2.4)
            let accelMultiplier = 0.62 + min(settings.pointerAcceleration * pow(normalizedSpeed, 0.90), 1.85)

            let dx = dH * basePxPerDegH * accelMultiplier * gateScale
            let dy = dV * basePxPerDegV * accelMultiplier * gateScale
            if abs(dx) > 0.01 || abs(dy) > 0.01 {
                actions.append(.moveCursorDelta(dx: dx, dy: dy))
            }

        case .relativeHeadPose:
            // Maps calibrated relative pose around upright-forward neutral directly across the entire display!
            // Small comfortable ±16° horizontal & ±11° vertical reaches all 4 screen corners smoothly.
            let rawHorizDeg = settings.swapRollAndYawForSteering ? relRollDeg : relYawDeg
            let signedH = settings.invertHorizontalAxis ? -rawHorizDeg : rawHorizDeg
            // Pitch UP (+deg) moves toward top of screen (ny -> 0), so invert for macOS CG Y
            let signedV = settings.invertVerticalAxis ? relPitchDeg : -relPitchDeg

            let halfSpanH = max(settings.poseHorizontalRangeDegrees / max(settings.cursorSensitivity, 0.3), 5.0)
            let halfSpanV = max(settings.poseVerticalRangeDegrees / max(settings.cursorSensitivity, 0.3), 4.0)

            let targetNX = min(max(0.5 + (signedH / (halfSpanH * 2.0)), 0.0), 1.0)
            let targetNY = min(max(0.5 + (signedV / (halfSpanV * 2.0)), 0.0), 1.0)

            // Stationary micro-drift clamp: prevents subtle 6-DoF yaw drift from creeping while still!
            if isStationary && abs(targetNX - lastHeldNormalizedX) < 0.004 && abs(targetNY - lastHeldNormalizedY) < 0.004 {
                telemetry.pointerNormalizedX = lastHeldNormalizedX
                telemetry.pointerNormalizedY = lastHeldNormalizedY
                return actions
            }

            let filtX = poseFilterX.filter(
                value: targetNX,
                dt: dt,
                minCutoff: settings.oneEuroMinCutoff,
                beta: settings.oneEuroBeta
            )
            let filtY = poseFilterY.filter(
                value: targetNY,
                dt: dt,
                minCutoff: settings.oneEuroMinCutoff,
                beta: settings.oneEuroBeta
            )

            lastHeldNormalizedX = filtX
            lastHeldNormalizedY = filtY
            telemetry.pointerNormalizedX = filtX
            telemetry.pointerNormalizedY = filtY
            actions.append(.moveCursorNormalized(nx: filtX, ny: filtY))

        case .worldAirMouse:
            // Bias-subtracted World-Frame Gyro Air-Mouse with dynamic pointer acceleration (ballistics)!
            // Strictly zero movement when still; brisk 15° flick crosses a 4K display effortlessly.
            let noiseFloor = 0.038 // rad/s
            let rawRateH = settings.swapRollAndYawForSteering ? rollRightRate : yawRightRate
            let rawRateV = -pitchUpRate // Pitch UP (+rate) -> macOS cursor UP (-dy)

            let rh = applyDeadzone(settings.invertHorizontalAxis ? -rawRateH : rawRateH, deadzone: noiseFloor)
            let rv = applyDeadzone(settings.invertVerticalAxis ? -rawRateV : rawRateV, deadzone: noiseFloor)

            let speedMag = hypot(rh, rv)
            if speedMag > 0.001 {
                // Pointer acceleration curve: fine precision at slow speeds, fast traversal on brisk turns
                let accelBoost = 1.0 + settings.pointerAcceleration * pow(speedMag, 0.85)
                let baseGain = 560.0 * settings.cursorSensitivity * accelBoost * dt
                let dx = rh * baseGain
                let dy = rv * baseGain
                actions.append(.moveCursorDelta(dx: dx, dy: dy))
            }

        case .velocityJoystick:
            let rawH = settings.swapRollAndYawForSteering ? relRollDeg : relYawDeg
            let h = settings.invertHorizontalAxis ? -rawH : rawH
            let v = settings.invertVerticalAxis ? relPitchDeg : -relPitchDeg
            let dzH = applyDeadzone(h, deadzone: settings.cursorDeadzoneDegrees)
            let dzV = applyDeadzone(v, deadzone: settings.cursorDeadzoneDegrees)
            if abs(dzH) > 0.001 || abs(dzV) > 0.001 {
                let gain = 72.0 * settings.cursorSensitivity * dt
                let dx = signedPow(dzH, 1.25) * gain
                let dy = signedPow(dzV, 1.25) * gain
                actions.append(.moveCursorDelta(dx: dx, dy: dy))
            }
        }

        return actions
    }

    // MARK: - Magic Mouse Multi-Touch Processing (Works in Mid-Air!)

    public func processTouchFrame(
        _ frame: TouchFrame,
        mode: SteerModeID,
        settings: SteerSettings
    ) -> [SteerAction] {
        guard mode.usesMagicMouseTouch else { return [] }

        var actions: [SteerAction] = []
        let count = frame.fingers.count
        let centroid: SIMD2<Double>? = count > 0
            ? frame.fingers.reduce(SIMD2<Double>(0, 0)) { $0 + SIMD2($1.x, $1.y) } / Double(count)
            : nil

        let primaryID = frame.fingers.first?.id
        let isNewSingleFinger = (count == 1 && prevTouchCount == 1 && primaryID != prevPrimaryFingerID)
        if (count > 0 && prevTouchCount == 0) || isNewSingleFinger {
            touchDownTimestamp = frame.timestamp
            touchMaxFingers = count
            touchStartCentroid = centroid
            touchTotalTravel = 0
            touchVolumeAccumulator = 0
            touchSwipeTriggered = false
            prevTouchCentroid = centroid
            prevTouchCount = count
            prevPrimaryFingerID = primaryID
            return []
        }

        if count == 0 && prevTouchCount > 0 {
            let duration = frame.timestamp - touchDownTimestamp
            let startX = touchStartCentroid?.x ?? 0.5
            let isTap = duration < 0.24 && touchTotalTravel < 0.055 && !touchSwipeTriggered

            if isTap && settings.enableClicksAndTyping {
                switch mode {
                case .mouseMidAirTrackpad:
                    if touchMaxFingers == 1 {
                        actions.append(.singleClick)
                        recordGesture("Mid-Air Tap → Click", at: frame.timestamp)
                    } else if touchMaxFingers == 2 {
                        actions.append(.doubleClick)
                        recordGesture("2-Finger Tap → Double Click", at: frame.timestamp)
                    } else if touchMaxFingers >= 3 {
                        actions.append(.middleClick)
                        recordGesture("3-Finger Tap → Middle Click", at: frame.timestamp)
                    }

                case .hybridAirMouse:
                    if touchMaxFingers == 1 {
                        actions.append(.singleClick)
                        recordGesture("Hybrid Tap → Click", at: frame.timestamp)
                    } else if touchMaxFingers == 2 {
                        actions.append(.doubleClick)
                        recordGesture("Hybrid 2-Tap → Double Click", at: frame.timestamp)
                    }

                case .mouseCouchRemote:
                    if touchMaxFingers == 1 {
                        actions.append(.mediaCommand(.playPause))
                        recordGesture("Couch Tap → Play/Pause", at: frame.timestamp)
                    } else if touchMaxFingers >= 2 {
                        actions.append(.mediaCommand(.mute))
                        recordGesture("2-Finger Tap → Mute", at: frame.timestamp)
                    }

                case .mouseFidgetScrub:
                    if startX < 0.38 {
                        actions.append(.pressKey(.leftArrow))
                        recordGesture("Left Edge Tap → ←", at: frame.timestamp)
                    } else if startX > 0.62 {
                        actions.append(.pressKey(.rightArrow))
                        recordGesture("Right Edge Tap → →", at: frame.timestamp)
                    } else {
                        actions.append(.mediaCommand(.playPause))
                        recordGesture("Center Tap → Play/Pause", at: frame.timestamp)
                    }

                case .mouseMacroPad:
                    if touchMaxFingers == 3 {
                        actions.append(.pressKey(.missionControl))
                        recordGesture("3-Finger Tap → Mission Control", at: frame.timestamp)
                    } else if touchMaxFingers >= 4 {
                        actions.append(.pressKey(.screenshotArea))
                        recordGesture("4-Finger Tap → Screenshot", at: frame.timestamp)
                    }

                default:
                    break
                }
            }

            prevTouchCount = 0
            prevPrimaryFingerID = nil
            prevTouchCentroid = nil
            touchStartCentroid = nil
            touchMaxFingers = 0
            return actions
        }

        if count > 0, let cur = centroid, let prev = prevTouchCentroid {
            touchMaxFingers = max(touchMaxFingers, count)
            let dx = cur.x - prev.x
            let dy = cur.y - prev.y
            let stepDist = hypot(dx, dy)
            touchTotalTravel += stepDist

            if count == prevTouchCount && stepDist < 0.25 {
                let sens = settings.magicMouseTouchSensitivity
                switch mode {
                case .mouseMidAirTrackpad:
                    if count == 1 {
                        let scaleX = 920.0 * sens
                        let scaleY = 1100.0 * sens
                        actions.append(.moveCursorDelta(dx: dx * scaleX, dy: -dy * scaleY))
                    } else if count == 2 {
                        actions.append(.scrollPixels(dx: dx * 320.0 * sens, dy: dy * 380.0 * sens))
                    }

                case .hybridAirMouse:
                    if count == 2 {
                        actions.append(.scrollPixels(dx: dx * 320.0 * sens, dy: dy * 380.0 * sens))
                    }

                case .mouseCouchRemote:
                    if count == 1 {
                        touchVolumeAccumulator += dy
                        if touchVolumeAccumulator >= 0.08 {
                            touchVolumeAccumulator = 0
                            touchSwipeTriggered = true
                            actions.append(.mediaCommand(.volumeUp))
                            recordGesture("Couch Swipe Up → Volume +", at: frame.timestamp)
                        } else if touchVolumeAccumulator <= -0.08 {
                            touchVolumeAccumulator = 0
                            touchSwipeTriggered = true
                            actions.append(.mediaCommand(.volumeDown))
                            recordGesture("Couch Swipe Down → Volume -", at: frame.timestamp)
                        }
                        if let start = touchStartCentroid, !touchSwipeTriggered {
                            let netX = cur.x - start.x
                            if netX >= 0.24 {
                                touchSwipeTriggered = true
                                actions.append(.mediaCommand(.nextTrack))
                                recordGesture("Couch Swipe Right → Next", at: frame.timestamp)
                            } else if netX <= -0.24 {
                                touchSwipeTriggered = true
                                actions.append(.mediaCommand(.previousTrack))
                                recordGesture("Couch Swipe Left → Prev", at: frame.timestamp)
                            }
                        }
                    }

                case .mouseFidgetScrub:
                    if count == 1 {
                        actions.append(.scrollPixels(dx: dx * 260.0 * sens, dy: dy * 460.0 * sens))
                    }

                case .mouseMacroPad:
                    if count == 1 && cur.x > 0.78 {
                        touchVolumeAccumulator += dy
                        if touchVolumeAccumulator >= 0.07 {
                            touchVolumeAccumulator = 0
                            touchSwipeTriggered = true
                            actions.append(.mediaCommand(.volumeUp))
                            recordGesture("Right Edge → Volume +", at: frame.timestamp)
                        } else if touchVolumeAccumulator <= -0.07 {
                            touchVolumeAccumulator = 0
                            touchSwipeTriggered = true
                            actions.append(.mediaCommand(.volumeDown))
                            recordGesture("Right Edge → Volume -", at: frame.timestamp)
                        }
                    } else if count == 3 && settings.enableClicksAndTyping, let start = touchStartCentroid, !touchSwipeTriggered {
                        let netX = cur.x - start.x
                        if netX >= 0.20 {
                            touchSwipeTriggered = true
                            actions.append(.pressKey(.spaceRight))
                            recordGesture("3-Finger Swipe → Space Right", at: frame.timestamp)
                        } else if netX <= -0.20 {
                            touchSwipeTriggered = true
                            actions.append(.pressKey(.spaceLeft))
                            recordGesture("3-Finger Swipe → Space Left", at: frame.timestamp)
                        }
                    }

                default:
                    break
                }
            }
            prevTouchCentroid = cur
        }

        prevTouchCount = count
        prevPrimaryFingerID = primaryID
        return actions
    }

    // MARK: - Math Helpers

    public func normalizeSteering(angleDegrees: Double, deadzone: Double, maxLock: Double) -> Double {
        let effectiveMax = max(maxLock, deadzone + 1.0)
        let absAngle = abs(angleDegrees)
        if absAngle <= deadzone { return 0.0 }
        let ratio = (absAngle - deadzone) / (effectiveMax - deadzone)
        let clamped = min(max(ratio, 0.0), 1.0)
        return angleDegrees >= 0 ? clamped : -clamped
    }

    private func applyDeadzone(_ value: Double, deadzone: Double) -> Double {
        if abs(value) <= deadzone { return 0.0 }
        return value > 0 ? (value - deadzone) : (value + deadzone)
    }

    private func signedPow(_ value: Double, _ exp: Double) -> Double {
        let mag = pow(abs(value), exp)
        return value >= 0 ? mag : -mag
    }

    private func recordGesture(_ label: String, at timestamp: TimeInterval) {
        telemetry.lastGestureLabel = label
        telemetry.lastGestureTimestamp = timestamp
    }
}
