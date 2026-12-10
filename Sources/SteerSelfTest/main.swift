import Foundation
import simd
import SteerCore

var passed = 0
var failed = 0

func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
    if condition() {
        passed += 1
        print("  [PASS] \(message)")
    } else {
        failed += 1
        print("  [FAIL] \(message)")
    }
}

func makeWorldSample(
    t: TimeInterval,
    qWorld: simd_quatd,
    omegaBody: SIMD3<Double> = .zero,
    accelZ: Double = 0
) -> MotionSample {
    // Gravity in World is (0, 0, -1); express in body frame via qWorld⁻¹
    let gBody = qWorld.normalized.inverse.act(SIMD3<Double>(0, 0, -1))
    return MotionSample(
        timestamp: t,
        quaternion: qWorld.normalized,
        pitch: 0,
        roll: 0,
        yaw: 0,
        userAcceleration: SIMD3<Double>(0, 0, accelZ),
        rotationRate: omegaBody,
        gravity: gBody
    )
}

print("Running SteerCore World-Frame Calibration & Cursor Tracking Tests...")

// 1. Neutral Upright Calibration + Gyro Bias Subtraction eliminates static drift
do {
    let processor = MotionProcessor()
    var settings = SteerSettings()
    settings.cursorStyle = .worldAirMouse
    settings.smoothingAlpha = 1.0

    let neutralQ = simd_quatd(angle: 0.4, axis: SIMD3<Double>(0, 0, 1)) // Arbitrary desk facing angle
    let constantBias = SIMD3<Double>(0.06, -0.05, 0.08) // Realistic uncalibrated gyro bias

    processor.beginCalibration(guidedTiltUp: false)
    for i in 0..<18 {
        _ = processor.processMotion(
            makeWorldSample(t: Double(i) * 0.02, qWorld: neutralQ, omegaBody: constantBias),
            mode: .maxWheelCursor,
            settings: settings
        )
    }

    expect(processor.telemetry.isCalibrated, "Multi-sample neutral calibration completes cleanly")
    expect(abs(processor.telemetry.gyroBiasMagnitudeRadPerSec - simd_length(constantBias)) < 0.01, "Captures exact stationary gyro DC bias")

    // Holding still with constant gyro bias produces ZERO cursor movement!
    let stillActions = processor.processMotion(
        makeWorldSample(t: 0.50, qWorld: neutralQ, omegaBody: constantBias),
        mode: .maxWheelCursor,
        settings: settings
    )
    expect(stillActions.isEmpty, "Gyro bias cancellation produces ZERO cursor drift when still")
}

// 2. 90°-Swiveled Rubber Case Invariance via 2-Step Guided Tilt-Up Calibration!
do {
    let processor = MotionProcessor()
    var settings = SteerSettings()
    settings.cursorStyle = .worldAirMouse
    settings.smoothingAlpha = 1.0
    settings.cursorSensitivity = 1.0

    // Simulate earcups swiveled 90° flat + pitched 30° inside a rubber case!
    let qFlat = simd_quatd(angle: .pi / 2, axis: SIMD3<Double>(0, 1, 0))
    let qTurned = simd_quatd(angle: 0.7, axis: SIMD3<Double>(0, 0, 1))
    let qCaseNeutral = (qTurned * qFlat).normalized

    // True room Screen Right axis (e.g. pointing along +X in World)
    let trueScreenRight = SIMD3<Double>(1, 0, 0)
    let trueWorldUp = SIMD3<Double>(0, 0, 1)

    processor.beginCalibration(guidedTiltUp: true)
    // Step 1: Hold still in rubber case
    for i in 0..<16 {
        _ = processor.processMotion(
            makeWorldSample(t: Double(i) * 0.02, qWorld: qCaseNeutral),
            mode: .maxWheelCursor,
            settings: settings
        )
    }
    expect(processor.telemetry.calibrationPhase == .waitingForTiltUp, "Guided calibration enters Step 2 (Tilt UP)")

    // Step 2: User gently tilts case UP around trueScreenRight (+1 rad/s for 0.2s)
    let tiltBodyOmega = qCaseNeutral.inverse.act(trueScreenRight * 1.0)
    for i in 0..<12 {
        _ = processor.processMotion(
            makeWorldSample(t: 0.40 + Double(i) * 0.02, qWorld: qCaseNeutral, omegaBody: tiltBodyOmega),
            mode: .maxWheelCursor,
            settings: settings
        )
    }
    expect(processor.telemetry.calibrationPhase == .calibrated, "Guided Case Calibration locks screen axes automatically")

    // After settle window (t = 1.2s): turn case RIGHT in the room (-Z world rotation)
    let turnRightBodyOmega = qCaseNeutral.inverse.act(-trueWorldUp * 1.0)
    let rightMove = processor.processMotion(
        makeWorldSample(t: 1.20, qWorld: qCaseNeutral, omegaBody: turnRightBodyOmega),
        mode: .maxWheelCursor,
        settings: settings
    )
    if case .moveCursorDelta(let dx, let dy)? = rightMove.first {
        expect(dx > 5.0 && abs(dy) < 0.2, "90°-rotated rubber case: turning Right moves strictly Right (dx=\(String(format: "%.1f", dx)), dy=\(String(format: "%.2f", dy)))")
    } else {
        expect(false, "90°-rotated rubber case emits horizontal moveCursorDelta")
    }

    // Tilt case UP in the room (+trueScreenRight rotation) -> moves strictly UP (dy < 0, dx ≈ 0)
    let tiltUpBodyOmega = qCaseNeutral.inverse.act(trueScreenRight * 1.0)
    let upMove = processor.processMotion(
        makeWorldSample(t: 1.22, qWorld: qCaseNeutral, omegaBody: tiltUpBodyOmega),
        mode: .maxWheelCursor,
        settings: settings
    )
    if case .moveCursorDelta(let dx, let dy)? = upMove.first {
        expect(dy < -5.0 && abs(dx) < 0.2, "90°-rotated rubber case: tilting Up moves strictly Up (dx=\(String(format: "%.2f", dx)), dy=\(String(format: "%.1f", dy)))")
    } else {
        expect(false, "90°-rotated rubber case emits vertical moveCursorDelta")
    }
}

// 3. Relative Pose (Calibrated): comfortable ±16° / ±11° reaches entire screen cleanly
do {
    let processor = MotionProcessor()
    var settings = SteerSettings()
    settings.cursorStyle = .relativeHeadPose
    settings.cursorSensitivity = 1.0
    settings.poseHorizontalRangeDegrees = 16.0
    settings.poseVerticalRangeDegrees = 11.0
    settings.smoothingAlpha = 1.0
    settings.oneEuroMinCutoff = 100.0 // High cutoff to verify exact target mapping

    let qNeutral = simd_quatd(angle: 0, axis: SIMD3<Double>(0, 0, 1))
    processor.setCalibrationFrame(ScreenCalibrationFrame(neutralQuaternion: qNeutral, rightWorld: SIMD3(1, 0, 0)))

    // Turn 16° right (negative Z rotation) and tilt 11° up (positive X rotation)
    let qRight16 = simd_quatd(angle: -16.0 * .pi / 180.0, axis: SIMD3<Double>(0, 0, 1))
    let qUp11 = simd_quatd(angle: 11.0 * .pi / 180.0, axis: SIMD3<Double>(1, 0, 0))
    let qCorner = (qRight16 * qUp11).normalized

    let actions = processor.processMotion(
        makeWorldSample(t: 1.0, qWorld: qCorner, omegaBody: SIMD3(0.5, 0, -0.5)),
        mode: .maxWheelCursor,
        settings: settings
    )
    if case .moveCursorNormalized(let nx, let ny)? = actions.first {
        expect(nx > 0.90 && ny < 0.12, "Comfortable ±16°/±11° head turn reaches top-right screen corner (nx=\(String(format: "%.2f", nx)), ny=\(String(format: "%.2f", ny)))")
    } else {
        expect(false, "Relative Pose emits moveCursorNormalized")
    }
}

// 4. World Air-Mouse Dynamic Acceleration scales brisk turns faster than slow turns
do {
    let processor = MotionProcessor()
    var settings = SteerSettings()
    settings.cursorStyle = .worldAirMouse
    settings.smoothingAlpha = 1.0
    settings.pointerAcceleration = 1.5
    let qNeutral = simd_quatd(angle: 0, axis: SIMD3<Double>(0, 0, 1))
    processor.setCalibrationFrame(ScreenCalibrationFrame(neutralQuaternion: qNeutral, rightWorld: SIMD3(1, 0, 0)))

    _ = processor.processMotion(makeWorldSample(t: 1.0, qWorld: qNeutral), mode: .maxWheelCursor, settings: settings)
    let slow = processor.processMotion(makeWorldSample(t: 1.02, qWorld: qNeutral, omegaBody: SIMD3(0, 0, -0.3)), mode: .maxWheelCursor, settings: settings)
    let fast = processor.processMotion(makeWorldSample(t: 1.04, qWorld: qNeutral, omegaBody: SIMD3(0, 0, -1.5)), mode: .maxWheelCursor, settings: settings)

    if case .moveCursorDelta(let slowDx, _)? = slow.first,
       case .moveCursorDelta(let fastDx, _)? = fast.first {
        // 5x faster angular velocity should produce > 8x cursor delta due to pointer acceleration!
        expect(fastDx > slowDx * 8.0, "Dynamic pointer acceleration boosts brisk turns smoothly (slow=\(String(format: "%.1f", slowDx)), fast=\(String(format: "%.1f", fastDx)))")
    } else {
        expect(false, "World Air-Mouse emits moveCursorDelta for slow & fast turns")
    }
}

// 5. Natural Impulse Gestures: Forward Nod=Click, Backward Nod=Double Click, Sudden Surge Up=Swipe Up, Sudden Snap L/R=Window Swipe!
do {
    let processor = MotionProcessor()
    var settings = SteerSettings()
    settings.smoothingAlpha = 1.0
    let qNeutral = simd_quatd(angle: 0, axis: SIMD3<Double>(0, 0, 1))
    processor.setCalibrationFrame(ScreenCalibrationFrame(neutralQuaternion: qNeutral, rightWorld: SIMD3(1, 0, 0)))

    expect(settings.enableClicksAndTyping == true, "Natural clicks & gestures are ENABLED by default")

    // 5A. Forward Nod (-1.85 rad/s pitchUp) -> Single Click; immediate rebound (+1.85 rad/s 120ms later) MUST NOT trigger Double Click!
    let nodFwd = processor.processMotion(
        makeWorldSample(t: 1.00, qWorld: qNeutral, omegaBody: SIMD3(-1.85, 0, 0)),
        mode: .seamlessMultiInput,
        settings: settings
    )
    expect(nodFwd.contains(.singleClick), "Forward nod emits singleClick")
    let nodRebound = processor.processMotion(
        makeWorldSample(t: 1.12, qWorld: qNeutral, omegaBody: SIMD3(+1.85, 0, 0)),
        mode: .seamlessMultiInput,
        settings: settings
    )
    expect(!nodRebound.contains(.doubleClick), "Rebound after forward nod is strictly suppressed (zero clicking errors!)")

    // 5B. Backward Nod (+1.85 rad/s pitchUp, zero upward surge) -> Double Click!
    let nodBack = processor.processMotion(
        makeWorldSample(t: 1.70, qWorld: qNeutral, omegaBody: SIMD3(+1.85, 0, 0)),
        mode: .seamlessMultiInput,
        settings: settings
    )
    expect(nodBack.contains(.doubleClick), "Backward nod emits doubleClick cleanly")

    // 5C. Sudden Head Surge Upward (+0.42 G along World +Z) -> Swipe Up (Mission Control), NEVER Double Click!
    let surgeUp = processor.processMotion(
        makeWorldSample(t: 2.50, qWorld: qNeutral, accelZ: 0.42),
        mode: .seamlessMultiInput,
        settings: settings
    )
    expect(surgeUp.contains(.pressKey(.missionControl)) && !surgeUp.contains(.doubleClick), "Sudden upward head surge triggers Swipe Up (Mission Control) without false double-click")

    // 5D. Smooth normal cursor pan (1.4 rad/s) does NOT trigger window swipe; sudden crisp snap right (3.6 rad/s in 20ms) DOES!
    _ = processor.processMotion(makeWorldSample(t: 3.30, qWorld: qNeutral, omegaBody: SIMD3(0, 0, 0)), mode: .seamlessMultiInput, settings: settings)
    let smoothPan = processor.processMotion(makeWorldSample(t: 3.32, qWorld: qNeutral, omegaBody: SIMD3(0, 0, -1.4)), mode: .seamlessMultiInput, settings: settings)
    expect(!smoothPan.contains(.pressKey(.spaceRight)), "Smooth cursor panning does not false-trigger window swipe")

    _ = processor.processMotion(makeWorldSample(t: 3.50, qWorld: qNeutral, omegaBody: SIMD3(0, 0, 0)), mode: .seamlessMultiInput, settings: settings)
    let snapRight = processor.processMotion(makeWorldSample(t: 3.52, qWorld: qNeutral, omegaBody: SIMD3(0, 0, -3.6)), mode: .seamlessMultiInput, settings: settings)
    expect(snapRight.contains(.pressKey(.spaceRight)), "Sudden quick snap right immediately swipes to Right window/Space")

    // Custom swipe direction (inverted): snap right -> Left window/Space!
    settings.invertSwipeDirection = true
    _ = processor.processMotion(makeWorldSample(t: 4.30, qWorld: qNeutral, omegaBody: SIMD3(0, 0, 0)), mode: .seamlessMultiInput, settings: settings)
    let snapRightInv = processor.processMotion(makeWorldSample(t: 4.32, qWorld: qNeutral, omegaBody: SIMD3(0, 0, -3.6)), mode: .seamlessMultiInput, settings: settings)
    expect(snapRightInv.contains(.pressKey(.spaceLeft)), "Custom inverted swipe direction flips snap right to Left window/Space")
    settings.invertSwipeDirection = false

    // 5E. 100% Hands-Free Ear-Tilt Smooth Scroll (NO keyboard key held!)
    let qEarTilt = simd_quatd(angle: 16.0 * .pi / 180.0, axis: SIMD3<Double>(0, 1, 0))
    _ = processor.processMotion(makeWorldSample(t: 5.0, qWorld: qEarTilt), mode: .seamlessMultiInput, settings: settings, isScrollSwipeHeld: false)
    let qEarTiltAndPitchDown = (simd_quatd(angle: -8.0 * .pi / 180.0, axis: SIMD3<Double>(1, 0, 0)) * qEarTilt).normalized
    let scrollActs = processor.processMotion(makeWorldSample(t: 5.04, qWorld: qEarTiltAndPitchDown), mode: .seamlessMultiInput, settings: settings, isScrollSwipeHeld: false)
    let emittedScroll = scrollActs.contains { if case .scrollPixels(_, let dy) = $0 { return dy < 0 }; return false }
    expect(emittedScroll, "100% hands-free ear-tilt (±14°) + slight nod scrolls smoothly with zero keyboard")

    // 5F. Hands-Free Cursor Hold & Drag (gentle chin-dip hold 0.40s -> beginDrag, nod again -> endDrag!)
    let qChinDip = simd_quatd(angle: -12.0 * .pi / 180.0, axis: SIMD3<Double>(1, 0, 0))
    _ = processor.processMotion(makeWorldSample(t: 6.00, qWorld: qChinDip), mode: .seamlessMultiInput, settings: settings)
    let dragStart = processor.processMotion(makeWorldSample(t: 6.45, qWorld: qChinDip), mode: .seamlessMultiInput, settings: settings)
    expect(dragStart.contains(.beginDrag) && processor.telemetry.isDraggingActive, "Gentle chin-dip hold engages Cursor Hold & Drag (.beginDrag)")

    let dragEnd = processor.processMotion(makeWorldSample(t: 7.00, qWorld: qNeutral, omegaBody: SIMD3(-1.85, 0, 0)), mode: .seamlessMultiInput, settings: settings)
    expect(dragEnd.contains(.endDrag) && !processor.telemetry.isDraggingActive, "Nodding while dragging smoothly releases Drag (.endDrag)")
}

// 5b. AirType Predictor (Apple iPhone-style Bayesian Next-Letter Snapping + Word Prediction)
do {
    let predictor = AirTypePredictor()
    predictor.appendCharacter("t")
    predictor.appendCharacter("h")
    expect(predictor.predictions.contains("the"), "AirType predicts 'the' after prefix 'th'")
    expect((predictor.nextLetterWeights["e"] ?? 0) > 0.5, "AirType boosts next-letter magnet probability for 'e' after 'th'")

    // Touch midway between 'e' (x=0.25) and 'r' (x=0.35) -> Bayesian word similarity snaps to 'e' (for 'the')!
    let eKey = AirTypePredictor.keyboardKeys.first { $0.id == "e" }!
    let rKey = AirTypePredictor.keyboardKeys.first { $0.id == "r" }!
    let midX = (eKey.centerX + rKey.centerX) * 0.5 + 0.004 // Even slightly closer to 'r'!
    let snapped = predictor.resolveKey(atX: midX, y: eKey.centerY)
    expect(snapped?.id == "e", "iPhone-style Bayesian key magnet snaps boundary tap between 'e' and 'r' to 'e' (for 'the')")

    let delta = predictor.completionDelta(for: "the")
    expect(delta.backspaces == 0 && delta.insertText == "e ", "Word completion computes exact suffix delta cleanly")
}

// 6. Steering wheel deadzone & clamping in World Screen Frame
do {
    let processor = MotionProcessor()
    var settings = SteerSettings()
    settings.smoothingAlpha = 1.0
    settings.steeringDeadzoneDegrees = 6.0
    settings.steeringMaxAngleDegrees = 46.0

    let qNeutral = simd_quatd(angle: 0, axis: SIMD3<Double>(0, 0, 1))
    processor.setCalibrationFrame(ScreenCalibrationFrame(neutralQuaternion: qNeutral, rightWorld: SIMD3(1, 0, 0)))

    // Forward axis is +Y; clockwise roll around +Y by +26°
    let qSmall = simd_quatd(angle: 4.0 * .pi / 180.0, axis: SIMD3<Double>(0, 1, 0))
    let qHalf = simd_quatd(angle: 26.0 * .pi / 180.0, axis: SIMD3<Double>(0, 1, 0))
    let qFullLeft = simd_quatd(angle: -70.0 * .pi / 180.0, axis: SIMD3<Double>(0, 1, 0))

    expect(processor.processMotion(makeWorldSample(t: 0.1, qWorld: qSmall), mode: .maxRacingWheel, settings: settings) == [.steerGame(normalized: 0.0)], "Steering deadzone zeroes micro-tilt")
    if case .steerGame(let v)? = processor.processMotion(makeWorldSample(t: 0.2, qWorld: qHalf), mode: .maxRacingWheel, settings: settings).first {
        expect(abs(v - 0.5) < 0.02, "Steering half-lock normalizes to ~0.5")
    } else {
        expect(false, "Steering half-lock emits steerGame")
    }
    expect(processor.processMotion(makeWorldSample(t: 0.3, qWorld: qFullLeft), mode: .maxRacingWheel, settings: settings) == [.steerGame(normalized: -1.0)], "Steering clamps cleanly at -1.0")
}

// 7. Seamless Multi-Input Relative-Delta: rapid small head turns + zero drift + never teleports over Mouse/Trackpad!
do {
    let processor = MotionProcessor()
    var settings = SteerSettings()
    settings.cursorStyle = .seamlessRelativeDelta
    settings.smoothingAlpha = 1.0

    let qNeutral = simd_quatd(angle: 0, axis: SIMD3<Double>(0, 0, 1))
    processor.setCalibrationFrame(ScreenCalibrationFrame(neutralQuaternion: qNeutral, rightWorld: SIMD3(1, 0, 0)))

    // Prime filter at neutral
    let first = processor.processMotion(makeWorldSample(t: 1.0, qWorld: qNeutral), mode: .seamlessMultiInput, settings: settings)
    expect(first.isEmpty, "Seamless Multi-Input emits zero jump on first frame")

    // Stationary micro-drift (< 2 deg/s) produces ZERO movement -> never fights mouse/trackpad!
    let tinyDriftQ = simd_quatd(angle: -0.02 * .pi / 180.0, axis: SIMD3<Double>(0, 0, 1))
    let driftActions = processor.processMotion(makeWorldSample(t: 1.02, qWorld: tinyDriftQ), mode: .seamlessMultiInput, settings: settings)
    expect(driftActions.isEmpty, "Seamless Multi-Input ignores slow yaw drift and stays dead still")

    // Small crisp 10° right turn over 0.20s should accumulate rapid, smooth relative deltas (no teleport!)
    var totalDx = 0.0
    var emittedNormalized = false
    for step in 1...10 {
        let deg = Double(step) * 1.0 // 1° per 20ms = 50°/s comfortable turn -> 10° total
        let qStep = simd_quatd(angle: -deg * .pi / 180.0, axis: SIMD3<Double>(0, 0, 1))
        let acts = processor.processMotion(
            makeWorldSample(t: 1.02 + Double(step) * 0.02, qWorld: qStep, omegaBody: SIMD3(0, 0, -0.87)),
            mode: .seamlessMultiInput,
            settings: settings
        )
        for act in acts {
            if case .moveCursorDelta(let dx, _) = act { totalDx += dx }
            if case .moveCursorNormalized = act { emittedNormalized = true }
        }
    }
    expect(!emittedNormalized, "Seamless Multi-Input NEVER teleports via absolute coordinates (coexists cleanly with Mouse & Trackpad)")
    expect(totalDx > 500.0 && totalDx < 2200.0, "Calm 50%-slower 10° turn moves smoothly across display without overshooting (totalDx=\(String(format: "%.0f", totalDx)) px)")
}

// 8. Catalog + MultitouchSupport sanity (Magic Mouse + Trackpad framework check)
do {
    expect(UtilityCatalog.airPodsMaxIdeas.count >= 50, "AirPods Max catalog has 50+ utilities (\(UtilityCatalog.airPodsMaxIdeas.count))")
    expect(UtilityCatalog.airPodsProIdeas.count >= 50, "AirPods Pro catalog has 50+ utilities (\(UtilityCatalog.airPodsProIdeas.count))")
    expect(UtilityCatalog.magicMouseIdeas.count >= 50, "Magic Mouse catalog has 50+ utilities (\(UtilityCatalog.magicMouseIdeas.count))")
    expect(UtilityCatalog.appleEcosystemIdeas.count >= 50, "Apple Ecosystem catalog has 50+ utilities (\(UtilityCatalog.appleEcosystemIdeas.count))")
    expect(UtilityCatalog.allIdeas.count >= 215, "Total catalog has 215+ utilities (\(UtilityCatalog.allIdeas.count))")
    let mt = MagicMouseTouchSource()
    expect(mt.isFrameworkLoaded, "MultitouchSupport.framework dynamically loaded")
}

print("\nResult: \(passed) passed, \(failed) failed")
exit(failed == 0 ? 0 : 1)
