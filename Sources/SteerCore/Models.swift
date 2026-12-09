import Foundation
import simd

public enum SteerDeviceKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case airPodsMax = "AirPods Max"
    case airPodsPro = "AirPods Pro"
    case magicMouse = "Magic Mouse"
    case hybrid = "Hybrid Combo"

    public var id: String { rawValue }

    public var symbolName: String {
        switch self {
        case .airPodsMax: return "airpodsmax"
        case .airPodsPro: return "airpodspro"
        case .magicMouse: return "magicmouse"
        case .hybrid: return "sparkles"
        }
    }

    public var hardwareNote: String {
        switch self {
        case .airPodsMax:
            return "6-DoF IMU via CoreMotion (out of Smart Case; disable Automatic Head Detection if handheld pauses)."
        case .airPodsPro:
            return "6-DoF IMU via CoreMotion (lightweight wearable head gestures or single-bud micro-wand)."
        case .magicMouse:
            return "Capacitive multi-touch glass top (no IMU inside — mid-air modes use your thumb/fingers on the glass!)."
        case .hybrid:
            return "Combines AirPods 3D IMU aiming with Magic Mouse held in mid-air for click, drag & scroll."
        }
    }
}

public enum SteerModeID: String, CaseIterable, Codable, Identifiable, Sendable {
    case off

    // Unified Always-On Multi-Input Mode (Mouse + Trackpad + AirPods Head Tracking together!)
    case seamlessMultiInput

    // AirPods Max (8 live modes)
    case maxWheelCursor
    case maxRacingWheel
    case maxScrollWheel
    case maxVolumeDial
    case maxPresentationClicker
    case maxSpaceSwitcher
    case maxZoomLoupe
    case maxPostureCoach

    // AirPods Pro (5 live modes)
    case proHeadCursor
    case proNodShakeConfirm
    case proReaderScroller
    case proAirWand
    case proEarTiltTabs

    // Magic Mouse (4 live modes)
    case mouseMidAirTrackpad
    case mouseCouchRemote
    case mouseFidgetScrub
    case mouseMacroPad

    // Hybrid (1 live mode)
    case hybridAirMouse

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .off: return "Off (Paused)"
        case .seamlessMultiInput: return "Seamless Multi-Input (Mouse + Trackpad + Head)"
        case .maxWheelCursor: return "Wheel Cursor"
        case .maxRacingWheel: return "Racing Wheel"
        case .maxScrollWheel: return "Scroll Wheel"
        case .maxVolumeDial: return "Volume & Media Dial"
        case .maxPresentationClicker: return "Presentation Clicker"
        case .maxSpaceSwitcher: return "Space Switcher"
        case .maxZoomLoupe: return "Canvas Zoom Loupe"
        case .maxPostureCoach: return "Posture Coach"
        case .proHeadCursor: return "Head Cursor"
        case .proNodShakeConfirm: return "Nod / Shake Confirm"
        case .proReaderScroller: return "Reader Auto-Scroll"
        case .proAirWand: return "Air-Wand Pointer"
        case .proEarTiltTabs: return "Ear-Tilt Tab Switcher"
        case .mouseMidAirTrackpad: return "Mid-Air Thumb Pad"
        case .mouseCouchRemote: return "Couch Media Remote"
        case .mouseFidgetScrub: return "Fidget Scrub Deck"
        case .mouseMacroPad: return "3-Finger Macro Pad"
        case .hybridAirMouse: return "Hybrid Air Mouse"
        }
    }

    public var shortTitle: String {
        switch self {
        case .off: return "Off"
        case .seamlessMultiInput: return "Seamless"
        case .maxWheelCursor: return "Wheel Cursor"
        case .maxRacingWheel: return "Game Wheel"
        case .maxScrollWheel: return "Scroll Wheel"
        case .maxVolumeDial: return "Volume Dial"
        case .maxPresentationClicker: return "Slide Clicker"
        case .maxSpaceSwitcher: return "Spaces"
        case .maxZoomLoupe: return "Zoom Loupe"
        case .maxPostureCoach: return "Posture"
        case .proHeadCursor: return "Head Cursor"
        case .proNodShakeConfirm: return "Nod Confirm"
        case .proReaderScroller: return "Auto-Scroll"
        case .proAirWand: return "Air-Wand"
        case .proEarTiltTabs: return "Tilt Tabs"
        case .mouseMidAirTrackpad: return "Mid-Air Pad"
        case .mouseCouchRemote: return "Couch Remote"
        case .mouseFidgetScrub: return "Scrub Deck"
        case .mouseMacroPad: return "Macro Pad"
        case .hybridAirMouse: return "Hybrid Air"
        }
    }

    public var deviceKind: SteerDeviceKind? {
        switch self {
        case .off: return nil
        case .seamlessMultiInput, .hybridAirMouse:
            return .hybrid
        case .maxWheelCursor, .maxRacingWheel, .maxScrollWheel, .maxVolumeDial,
             .maxPresentationClicker, .maxSpaceSwitcher, .maxZoomLoupe, .maxPostureCoach:
            return .airPodsMax
        case .proHeadCursor, .proNodShakeConfirm, .proReaderScroller, .proAirWand, .proEarTiltTabs:
            return .airPodsPro
        case .mouseMidAirTrackpad, .mouseCouchRemote, .mouseFidgetScrub, .mouseMacroPad:
            return .magicMouse
        }
    }

    public var symbolName: String {
        switch self {
        case .off: return "steeringwheel.slash"
        case .seamlessMultiInput: return "cursorarrow.and.square.on.square.dashed"
        case .maxWheelCursor: return "cursorarrow.motionlines"
        case .maxRacingWheel: return "steeringwheel"
        case .maxScrollWheel: return "scroll"
        case .maxVolumeDial: return "dial.medium"
        case .maxPresentationClicker: return "play.rectangle.on.rectangle"
        case .maxSpaceSwitcher: return "squares.leading.rectangle"
        case .maxZoomLoupe: return "magnifyingglass"
        case .maxPostureCoach: return "figure.seated.side"
        case .proHeadCursor: return "person.crop.circle.badge.checkmark"
        case .proNodShakeConfirm: return "checkmark.bubble"
        case .proReaderScroller: return "book.pages"
        case .proAirWand: return "wand.and.stars"
        case .proEarTiltTabs: return "rectangle.stack"
        case .mouseMidAirTrackpad: return "hand.point.up.left"
        case .mouseCouchRemote: return "tv.and.mediabox"
        case .mouseFidgetScrub: return "slider.horizontal.below.rectangle"
        case .mouseMacroPad: return "hand.raised.fingers.spread"
        case .hybridAirMouse: return "sparkles"
        }
    }

    public var summary: String {
        switch self {
        case .off:
            return "All motion and multi-touch control injection is paused. Native mouse and trackpad continue normally."
        case .seamlessMultiInput:
            return "Mouse & Trackpad stay 100% native and fast; AirPods head tracking joins smoothly via relative deltas with zero fighting or jumps."
        case .maxWheelCursor:
            return "Hold AirPods Max like a wheel to move cursor. Push forward = Single Click. Pull back = Double Click."
        case .maxRacingWheel:
            return "Turn AirPods Max left or right like a steering wheel to drive games. Auto-activates when clicking into your game!"
        case .maxScrollWheel:
            return "Twist wheel left/right or tilt forward/back for buttery variable-speed scrolling."
        case .maxVolumeDial:
            return "Rotate like a studio knob for volume. Push forward = Play/Pause. Flick L/R = Prev/Next track."
        case .maxPresentationClicker:
            return "Flick right = Next slide (→), flick left = Prev slide (←), push forward = Click."
        case .maxSpaceSwitcher:
            return "Twist left/right to switch macOS Spaces (⌃← / ⌃→). Tilt up for Mission Control."
        case .maxZoomLoupe:
            return "Twist clockwise/counter-clockwise to zoom in/out (⌘+ / ⌘-) smoothly."
        case .maxPostureCoach:
            return "Wear on head — monitors forward neck tilt and alerts gently when slouching."
        case .proHeadCursor:
            return "Wear AirPods Pro to move cursor hands-free. Quick nod = Click; quick pull/double-nod = Double Click."
        case .proNodShakeConfirm:
            return "Comfortable nod confirms (Return), head shake cancels (Escape) hands-free."
        case .proReaderScroller:
            return "Tilt chin down gently to scroll articles/PDFs/code automatically; level head to pause."
        case .proAirWand:
            return "Hold one AirPod Pro bud in your fingers like a tiny laser wand to aim & push to click."
        case .proEarTiltTabs:
            return "Quick ear-to-shoulder tilt right/left switches browser/IDE tabs (⌃Tab / ⌃⇧Tab)."
        case .mouseMidAirTrackpad:
            return "Hold Magic Mouse in mid-air! Glide thumb on glass to move cursor, tap/click to click, 2-finger glide to scroll."
        case .mouseCouchRemote:
            return "Hold Magic Mouse from couch: swipe Up/Down = Volume, Left/Right = Seek/Track, Tap = Play/Pause, 2-finger tap = Mute."
        case .mouseFidgetScrub:
            return "Glide thumb up/down for precision timeline/video scrubbing; tap left/right edge for ←/→."
        case .mouseMacroPad:
            return "3-finger tap = Mission Control, 3-finger swipe L/R = Spaces, 4-finger tap = Screenshot, right-edge slide = Volume."
        case .hybridAirMouse:
            return "AirPods Max/Pro IMU aims cursor smoothly in 3D space while Magic Mouse held in mid-air handles click, drag & 2-finger scroll."
        }
    }

    public var usesHeadphoneIMU: Bool {
        switch deviceKind {
        case .airPodsMax, .airPodsPro, .hybrid: return true
        default: return false
        }
    }

    public var usesMagicMouseTouch: Bool {
        if self == .seamlessMultiInput { return false }
        switch deviceKind {
        case .magicMouse, .hybrid: return true
        default: return false
        }
    }

    public static func modes(for device: SteerDeviceKind) -> [SteerModeID] {
        allCases.filter { $0.deviceKind == device }
    }
}

public enum GameSteeringKeyScheme: String, CaseIterable, Codable, Identifiable, Sendable {
    case arrows = "Arrow Keys (← / →)"
    case wasd = "WASD (A / D)"
    case mouseX = "Mouse Horizontal"

    public var id: String { rawValue }
}

public enum GameSteeringStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case analogPWM = "Smooth Analog Pulse"
    case thresholdHold = "Direct Hold"

    public var id: String { rawValue }
}

public enum CursorControlStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case seamlessRelativeDelta = "Seamless Relative (Best w/ Mouse)"
    case relativeHeadPose = "Direct Screen Pose"
    case worldAirMouse = "World Gyro Air-Mouse"
    case velocityJoystick = "Tilt Joystick"

    public var id: String { rawValue }
}

public enum CalibrationPhase: String, Equatable, Sendable {
    case uncalibrated = "Not Calibrated"
    case samplingNeutral = "Hold Still — Capturing Neutral & Gyro Bias..."
    case waitingForTiltUp = "Gently Tilt / Look UP ~10° to Lock Screen Axis..."
    case calibrated = "Calibrated"
}

public enum ImpulseAxisChoice: String, CaseIterable, Codable, Identifiable, Sendable {
    case zAxis = "Forward / Back (Z)"
    case yAxis = "Up / Down (Y)"
    case xAxis = "Left / Right (X)"

    public var id: String { rawValue }
}

public enum ScrollHoldKeyChoice: String, CaseIterable, Codable, Identifiable, Sendable {
    case optionKey = "Hold ⌥ Option"
    case controlKey = "Hold ⌃ Control"
    case shiftKey = "Hold ⇧ Shift"
    case disabled = "Off (Ear-Tilt Only)"

    public var id: String { rawValue }
}

public enum WindowSwipeActionChoice: String, CaseIterable, Codable, Identifiable, Sendable {
    case macOSSpaces = "Swipe macOS Spaces (⌃← / ⌃→)"
    case appWindows = "Switch Windows / Apps (⌘Tab / ⌘`)"

    public var id: String { rawValue }
}

public enum GameSteerInputAxis: String, CaseIterable, Codable, Identifiable, Sendable {
    case autoBlend = "Head Turn + Wheel Tilt (Auto)"
    case headYaw = "Subtle Head Turn (±16°)"
    case wheelRoll = "Steering Wheel Roll (±26°)"

    public var id: String { rawValue }
}

public enum ClickSensitivityPreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case feather = "Feather (Micro-Motion)"
    case balanced = "Balanced (Subtle)"
    case firm = "Firm"

    public var id: String { rawValue }

    public var pushG: Double {
        switch self {
        case .feather: return 0.18
        case .balanced: return 0.24
        case .firm: return 0.38
        }
    }

    public var pullG: Double {
        switch self {
        case .feather: return 0.18
        case .balanced: return 0.24
        case .firm: return 0.38
        }
    }

    public var nodRateRadPerSec: Double {
        switch self {
        case .feather: return 1.12
        case .balanced: return 1.38
        case .firm: return 1.95
        }
    }
}

public struct SteerSettings: Codable, Equatable, Sendable {
    public var cursorStyle: CursorControlStyle = .seamlessRelativeDelta
    public var cursorSensitivity: Double = 0.68         // Exact ~50% slower than previous 1.32x — calm & effortless!
    public var cursorDeadzoneDegrees: Double = 1.6      // 0.5 ... 12 deg
    public var smoothingAlpha: Double = 0.44            // 0.08 ... 1.0

    // Calm, 50%-slower steady cursor curve
    public var poseHorizontalRangeDegrees: Double = 12.5
    public var poseVerticalRangeDegrees: Double = 8.5
    public var pointerAcceleration: Double = 1.15        // Smooth, predictable acceleration
    public var oneEuroMinCutoff: Double = 1.10           // Silky steady when aiming
    public var oneEuroBeta: Double = 0.08                // Calm, zero jitter
    public var mouseHandoffYieldSeconds: Double = 0.065  // Clean brief yield when touching physical Mouse/Trackpad

    // 100% Hands-Free Headphone-Only Final Controls (No keyboard required!)
    public var enableClicksAndTyping: Bool = true
    public var clickSensitivityPreset: ClickSensitivityPreset = .balanced
    public var enableNodClick: Bool = true               // Gentle Nod Forward = Click, Nod Backward = Double Click
    public var enableSwipeUpGesture: Bool = true         // Easy quick upward head surge (+Z accel) -> Swipe Up (Mission Control)
    public var surgeUpThresholdG: Double = 0.26          // Comfortable vertical surge threshold in G
    public var enableSnapWindowSwipe: Bool = true        // Quick left/right head flick -> Swipe Left/Right Window/Space
    public var snapSwipeRateRadPerSec: Double = 2.35     // Comfortable fast flick (~135°/s)
    public var snapSwipeAccelRadPerSec2: Double = 11.0   // Clean snap acceleration check (ignores calm cursor panning!)
    public var invertSwipeDirection: Bool = false        // Custom direction toggle for Left/Right window swipe
    public var enableCrownButtonControl: Bool = true     // AirPods Max Digital Crown: 1x=Click, 2x=Double Click, 3x=Toggle Hands-Free Scroll!
    public var enableEdgeAutoScroll: Bool = true         // Hands-free top/bottom 7% screen-edge smooth scroll!
    public var enableEarTiltScroll: Bool = true          // Gentle sideways ear-tilt (±14°) -> smooth hands-free head scroll!
    public var enableNodHoldDrag: Bool = true            // Gentle chin-dip hold (0.38s) -> Holds left mouse button for smooth dragging!
    public var nodHoldDragSeconds: Double = 0.38         // 0.25 ... 0.80 s hold time to engage drag
    public var enableDwellClick: Bool = false            // Optional hands-free gaze dwell click
    public var dwellClickSeconds: Double = 0.70          // 0.40 ... 1.50 s
    public var scrollHoldKey: ScrollHoldKeyChoice = .disabled // 100% no-hand default (still selectable if ever wanted)
    public var windowSwipeStyle: WindowSwipeActionChoice = .macOSSpaces
    public var scrollSpeedMultiplier: Double = 1.25      // 0.4 ... 3.0
    public var enableHandsFreeEarTiltSwipe: Bool = false // Replaced by quick left/right flick
    public var airTypeAutoCorrectOnSpace: Bool = true    // iPhone-style auto-correct/complete on Space

    // Game Mode full Left/Right steering (comfortable lock range!)
    public var gameSteerAxis: GameSteerInputAxis = .autoBlend
    public var steeringMaxAngleDegrees: Double = 26.0   // 12 ... 60 deg — easy full 100% Left/Right lock!
    public var steeringDeadzoneDegrees: Double = 3.5    // 1 ... 15 deg
    public var gameKeyScheme: GameSteeringKeyScheme = .arrows
    public var gameSteeringStyle: GameSteeringStyle = .thresholdHold
    public var autoSwitchGameMode: Bool = true
    public var gameAppBundleID: String = ""
    public var gameAppName: String = ""

    public var clickPushThresholdG: Double = 0.24       // Subtle forward push threshold
    public var clickPullThresholdG: Double = 0.24       // Subtle back pull threshold
    public var clickCooldownSeconds: Double = 0.30      // Prevents rebound false triggers
    public var clickFreezeCursorSeconds: Double = 0.18  // Holds cursor still during click impulse
    public var impulseAxis: ImpulseAxisChoice = .zAxis

    // Axis customization for different AirPods Max grip orientations
    public var swapRollAndYawForSteering: Bool = false
    public var invertHorizontalAxis: Bool = false
    public var invertVerticalAxis: Bool = false
    public var invertSteeringAxis: Bool = false
    public var invertImpulseSign: Bool = false

    // Magic Mouse mid-air tuning
    public var magicMouseTouchSensitivity: Double = 1.5 // 0.5 ... 3.5
    public var allowBuiltInTrackpadForTesting: Bool = false

    // Posture coach
    public var postureSlouchAngleDegrees: Double = 18.0

    // Bluetooth & Audio Keep-Alive (prevents AirPods Max from sleeping when taken off-head)
    public var keepAirPodsAwake: Bool = true
    public var autoRouteAudioToAirPods: Bool = true

    public init() {}
}

public enum VisualInspectionMode: String, CaseIterable, Identifiable, Sendable {
    case exterior = "Outside"
    case xray = "X-Ray"
    case exploded = "Internals"

    public var id: String { rawValue }
}

public enum HardwarePartHealth: String, Sendable {
    case working = "WORKING"
    case active = "ACTIVE"
    case standby = "STANDBY"
    case attention = "CHECK SETTING"
    case offline = "OFFLINE"
}

public enum AirPodsMaxComponentID: String, CaseIterable, Identifiable, Sendable {
    case imuSensor
    case h1Chip
    case bluetoothAntenna
    case opticalSensor
    case hallMagnetSensor
    case dynamicDriver
    case batteryPack
    case digitalCrown
    case microphones

    public var id: String { rawValue }

    public var emoji: String {
        switch self {
        case .imuSensor: return "🧭"
        case .h1Chip: return "🧠"
        case .bluetoothAntenna: return "📡"
        case .opticalSensor: return "👁️"
        case .hallMagnetSensor: return "🧲"
        case .dynamicDriver: return "🔊"
        case .batteryPack: return "🔋"
        case .digitalCrown: return "🎛️"
        case .microphones: return "🎙️"
        }
    }

    public var title: String {
        switch self {
        case .imuSensor: return "6-DoF Gyro + Accelerometer"
        case .h1Chip: return "Apple H1 Dual-Cup Chip"
        case .bluetoothAntenna: return "Bluetooth 5.0 Antenna"
        case .opticalSensor: return "Optical Head Sensor"
        case .hallMagnetSensor: return "Smart Case Magnet Sensor"
        case .dynamicDriver: return "40mm Dynamic Driver"
        case .batteryPack: return "Dual-Cell Li-Ion Battery"
        case .digitalCrown: return "Digital Crown & ANC Button"
        case .microphones: return "Beamforming & ANC Mics"
        }
    }

    public var locationLabel: String {
        switch self {
        case .imuSensor: return "Left & Right Cups"
        case .h1Chip: return "Both Earcups (10 Cores)"
        case .bluetoothAntenna: return "Upper Earcup Rim"
        case .opticalSensor: return "Inner Earcup Window"
        case .hallMagnetSensor: return "Lower Cup Rim"
        case .dynamicDriver: return "Center Acoustic Chamber"
        case .batteryPack: return "Right Earcup Core"
        case .digitalCrown: return "Top-Right Aluminum Shell"
        case .microphones: return "Outer & Inner Mesh Ports"
        }
    }

    public var steerRole: String {
        switch self {
        case .imuSensor:
            return "Powers steering wheel angle, cursor glide, forward-push single clicks, and back-pull double clicks at ~50–100 Hz."
        case .h1Chip:
            return "Fuses raw gyro/accel into drift-free 3D quaternions and keeps the wireless audio + sensor stream alive."
        case .bluetoothAntenna:
            return "Maintains low-latency Bluetooth connection to your Mac and exposes live RSSI signal strength."
        case .opticalSensor:
            return "Detects on-head vs handheld. Turn OFF 'Automatic Head Detection' in macOS Bluetooth settings so handheld steering never pauses!"
        case .hallMagnetSensor:
            return "Triggers ultra-low-power sleep inside the Smart Case. Keep headphones out of the Smart Case while using Steer."
        case .dynamicDriver:
            return "Receives Steer's silent Keep-Alive stream so macOS keeps AirPods Max locked as the active device off-head."
        case .batteryPack:
            return "Powers up to 20 hours of continuous wireless IMU streaming and audio."
        case .digitalCrown:
            return "Tactile top dial for native volume, play/pause, and skipping tracks alongside Steer's motion controls."
        case .microphones:
            return "9 total microphones for Transparency/ANC and hands-free voice commands."
        }
    }
}

public enum GuidePreviewGesture: String, CaseIterable, Identifiable, Sendable {
    case liveIMU = "Live Hardware"
    case turnLeft = "⬅️ Turn Left"
    case turnRight = "➡️ Turn Right"
    case pushClick = "👆 Push = Click"
    case pullDoubleClick = "👆👆 Pull = 2× Click"
    case tiltUpDown = "↕️ Tilt = Move Up/Down"
    case volumeTwist = "🔊 Twist = Volume"
    case slideFlick = "📽️ Flick = Slides"

    public var id: String { rawValue }
}

public struct BluetoothDeviceInfo: Identifiable, Equatable, Sendable {
    public let id: String          // Bluetooth MAC address
    public let name: String
    public let isConnected: Bool
    public let rssi: Int?
    public let deviceKind: SteerDeviceKind?
    public let productHint: String

    public init(id: String, name: String, isConnected: Bool, rssi: Int?, deviceKind: SteerDeviceKind?, productHint: String) {
        self.id = id
        self.name = name
        self.isConnected = isConnected
        self.rssi = rssi
        self.deviceKind = deviceKind
        self.productHint = productHint
    }
}

public struct MotionSample: Sendable {
    public let timestamp: TimeInterval
    public let quaternion: simd_quatd
    public let pitch: Double       // radians
    public let roll: Double        // radians
    public let yaw: Double         // radians
    public let userAcceleration: SIMD3<Double> // G
    public let rotationRate: SIMD3<Double>     // rad/s
    public let gravity: SIMD3<Double>          // G
    public let sensorLocation: String

    public init(
        timestamp: TimeInterval,
        quaternion: simd_quatd,
        pitch: Double,
        roll: Double,
        yaw: Double,
        userAcceleration: SIMD3<Double>,
        rotationRate: SIMD3<Double>,
        gravity: SIMD3<Double>,
        sensorLocation: String = "Default"
    ) {
        self.timestamp = timestamp
        self.quaternion = quaternion
        self.pitch = pitch
        self.roll = roll
        self.yaw = yaw
        self.userAcceleration = userAcceleration
        self.rotationRate = rotationRate
        self.gravity = gravity
        self.sensorLocation = sensorLocation
    }
}

public struct TouchFinger: Identifiable, Equatable, Sendable {
    public let id: Int32
    public let x: Double          // Normalized 0...1
    public let y: Double          // Normalized 0...1
    public let vx: Double
    public let vy: Double
    public let size: Double
    public let angle: Double
    public let state: Int32       // 4 = touching

    public init(id: Int32, x: Double, y: Double, vx: Double, vy: Double, size: Double, angle: Double, state: Int32) {
        self.id = id
        self.x = x
        self.y = y
        self.vx = vx
        self.vy = vy
        self.size = size
        self.angle = angle
        self.state = state
    }
}

public struct TouchFrame: Sendable {
    public let timestamp: TimeInterval
    public let deviceID: UInt64
    public let isBuiltIn: Bool
    public let fingers: [TouchFinger]

    public init(timestamp: TimeInterval, deviceID: UInt64, isBuiltIn: Bool, fingers: [TouchFinger]) {
        self.timestamp = timestamp
        self.deviceID = deviceID
        self.isBuiltIn = isBuiltIn
        self.fingers = fingers
    }
}

public enum SteerAction: Equatable, Sendable {
    case moveCursorDelta(dx: Double, dy: Double)
    case moveCursorNormalized(nx: Double, ny: Double)
    case singleClick
    case doubleClick
    case middleClick
    case beginDrag
    case endDrag
    case scrollPixels(dx: Double, dy: Double)
    case steerGame(normalized: Double) // -1.0 (left) ... +1.0 (right)
    case pressKey(SteerVirtualKey)
    case mediaCommand(SteerMediaCommand)
    case postureAlert(slouchDegrees: Double)
    case statusToast(String)
}

public enum SteerVirtualKey: String, Equatable, Sendable {
    case leftArrow
    case rightArrow
    case keyA
    case keyD
    case returnKey
    case escapeKey
    case spaceLeft       // Ctrl + Left
    case spaceRight      // Ctrl + Right
    case nextWindow      // Cmd + Tab (or Cmd + `)
    case prevWindow      // Cmd + Shift + Tab
    case missionControl  // Ctrl + Up
    case nextTab         // Ctrl + Tab
    case prevTab         // Ctrl + Shift + Tab
    case zoomIn          // Cmd + =
    case zoomOut         // Cmd + -
    case screenshotArea  // Cmd + Shift + 4
}

public enum SteerMediaCommand: String, Equatable, Sendable {
    case volumeUp
    case volumeDown
    case mute
    case playPause
    case nextTrack
    case previousTrack
}

public struct ProcessedTelemetry: Sendable {
    public var relativeRollDegrees: Double = 0
    public var relativePitchDegrees: Double = 0
    public var relativeYawDegrees: Double = 0
    public var steeringNormalized: Double = 0      // -1 ... +1
    public var forwardImpulseG: Double = 0         // + push, - pull
    public var isCursorFrozenForClick: Bool = false
    public var lastGestureLabel: String = "Ready"
    public var lastGestureTimestamp: TimeInterval = 0
    public var isSlouching: Bool = false

    // Calibration & tracking diagnostics
    public var calibrationPhase: CalibrationPhase = .uncalibrated
    public var isCalibrated: Bool = false
    public var isStationary: Bool = false
    public var gyroBiasMagnitudeRadPerSec: Double = 0
    public var earcupTiltFromUprightDeg: Double = 0
    public var pointerNormalizedX: Double = 0.5
    public var pointerNormalizedY: Double = 0.5
    public var isScrollSwipeModeActive: Bool = false
    public var isDraggingActive: Bool = false

    public init() {}
}
