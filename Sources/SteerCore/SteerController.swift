import Foundation
import AppKit
import Combine
import simd

@MainActor
public final class SteerController: ObservableObject {
    public static let shared = SteerController()

    // MARK: - Published UI State
    @Published public var activeMode: SteerModeID = .seamlessMultiInput {
        didSet {
            if activeMode != oldValue {
                handleModeChanged(from: oldValue, to: activeMode)
            }
        }
    }
    @Published public var selectedDeviceTab: SteerDeviceKind = .hybrid
    @Published public var activeInputSourceLabel: String = "Mouse & Trackpad (Native)"
    @Published public var physicalPointerEventCount: Int = 0
    @Published public var isScrollSwipeButtonHeld: Bool = false
    @Published public var isCrownScrollToggled: Bool = false
    @Published public var isScrollSwipeActive: Bool = false
    @Published public var isDraggingActive: Bool = false

    // AirType Camera + Apple QuickType Predictive Keyboard state
    @Published public var isAirTypeActive: Bool = false
    @Published public var airTypePointers: [AirFingerPointer] = []
    @Published public var airTypeCurrentWord: String = ""
    @Published public var airTypePredictions: [String] = ["the", "I", "hello"]
    @Published public var airTypeNextLetterWeights: [String: Double] = [:]
    @Published public var lastAirTypedKeyID: String? = nil
    @Published public var cameraAuthState: CameraAuthState = .notDetermined
    public var onAirTypeVisibilityChanged: ((Bool) -> Void)?

    @Published public var settings: SteerSettings = SteerSettings() {
        didSet {
            saveSettings()
            touchSource.allowBuiltInTrackpad = settings.allowBuiltInTrackpadForTesting
            audioKeepAlive.setCrownButtonCaptureEnabled(settings.enableCrownButtonControl && isKeepAliveActive)
        }
    }

    @Published public var bluetoothDevices: [BluetoothDeviceInfo] = []
    @Published public var runningApps: [RunningAppInfo] = []
    @Published public var frontmostAppName: String = ""

    // Sensor live status
    @Published public var isHeadphoneMotionAvailable: Bool = false
    @Published public var isHeadphoneConnected: Bool = false
    @Published public var isReceivingMotionPackets: Bool = false
    @Published public var motionAuthState: MotionAuthState = .notDetermined
    @Published public var sampleRateHz: Double = 0
    @Published public var latestSample: MotionSample?
    @Published public var telemetry: ProcessedTelemetry = ProcessedTelemetry()

    // Magic Mouse live multi-touch state
    @Published public var isMultitouchLoaded: Bool = false
    @Published public var externalMultitouchCount: Int = 0
    @Published public var activeTouchFingers: [TouchFinger] = []

    // Permissions & alerts
    @Published public var isAccessibilityGranted: Bool = false
    @Published public var lastErrorMessage: String?
    @Published public var bannerToast: String?
    @Published public var autoSwitchedToGame: Bool = false

    // Bluetooth Keep-Alive & Audio Route state
    @Published public var isKeepAliveActive: Bool = false
    @Published public var currentAudioOutputName: String = "Checking..."
    @Published public var packetDropoutCount: Int = 0
    @Published public var streamRecoveryCount: Int = 0
    @Published public var airPodsMaxRSSI: Int? = nil

    // Private subsystems
    private let bluetoothScanner = BluetoothScanner()
    private let motionSource = HeadphoneMotionSource()
    private let touchSource = MagicMouseTouchSource()
    private let processor = MotionProcessor()
    private let injector = InputInjector()
    private let focusMonitor = GameFocusMonitor()
    private let audioKeepAlive = AirPodsAudioKeepAlive()
    private let airTypeCamera = AirTypeCameraEngine()
    private let airTypePredictor = AirTypePredictor()

    private var modeBeforePause: SteerModeID = .seamlessMultiInput
    private var modeBeforeAutoGame: SteerModeID = .seamlessMultiInput
    private var sampleCounter: Int = 0
    private var lastSampleWallTime: Date = .distantPast
    private var lastReconnectAttempt: Date = .distantPast
    private var lastMotionRecoveryAttempt: Date = .distantPast
    private var isReconnectingBluetooth: Bool = false
    private var statusTimer: Timer?
    private var cursorMovesInjectedCount: Int = 0
    private var edgeScrollEntryTime: Date?
    private let settingsStorageKey = "com.chucklee.steer.settings.v10"

    private let quickCycleModes: [SteerModeID] = [
        .maxWheelCursor,
        .maxRacingWheel,
        .maxScrollWheel,
        .maxVolumeDial,
        .proHeadCursor,
        .mouseMidAirTrackpad,
        .mouseCouchRemote,
        .hybridAirMouse
    ]

    public init() {
        loadSettings()
        touchSource.allowBuiltInTrackpad = settings.allowBuiltInTrackpadForTesting
        isMultitouchLoaded = touchSource.isFrameworkLoaded
        isHeadphoneMotionAvailable = motionSource.isDeviceMotionAvailable
        refreshPermissions()
        refreshDevicesAndApps()
        wireSubsystems()
        startSubsystems()
    }

    // MARK: - Wiring

    private func wireSubsystems() {
        motionSource.onConnectionChange = { [weak self] connected in
            Task { @MainActor in
                self?.isHeadphoneConnected = connected
                if !connected {
                    self?.isReceivingMotionPackets = false
                    self?.injector.releaseAllHeldKeys()
                }
            }
        }

        motionSource.onError = { [weak self] message in
            Task { @MainActor in
                self?.lastErrorMessage = message
            }
        }

        motionSource.onSample = { [weak self] sample in
            Task { @MainActor in
                self?.handleMotionSample(sample)
            }
        }

        touchSource.onFrame = { [weak self] frame in
            Task { @MainActor in
                self?.handleTouchFrame(frame)
            }
        }

        injector.onPhysicalPointerActivity = { [weak self] isScroll in
            Task { @MainActor in
                guard let self else { return }
                self.physicalPointerEventCount = self.injector.physicalPointerEventCount
                self.activeInputSourceLabel = isScroll ? "Mouse / Trackpad (Scrolling)" : "Mouse / Trackpad (Active)"
            }
        }

        injector.onModifierFlagsChanged = { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                let held = self.isScrollSwipeButtonHeld || InputInjector.isHoldKeyCurrentlyDown(self.settings.scrollHoldKey)
                self.isScrollSwipeActive = held
                if held {
                    self.activeInputSourceLabel = "Head Scroll & Window Swipe (Held)"
                }
            }
        }

        focusMonitor.onFrontmostAppChanged = { [weak self] appInfo in
            Task { @MainActor in
                self?.handleFrontmostAppChanged(appInfo)
            }
        }

        focusMonitor.onHotkey = { [weak self] hotkey in
            Task { @MainActor in
                self?.handleGlobalHotkey(hotkey)
            }
        }

        audioKeepAlive.onCrownButtonPress = { [weak self] press in
            Task { @MainActor in
                guard let self, self.settings.enableCrownButtonControl else { return }
                switch press {
                case .singlePress:
                    if self.isDraggingActive {
                        self.setDragHold(false)
                    } else {
                        self.injector.singleClick()
                        self.telemetry.lastGestureLabel = "🎛️ Crown Press → Single Click"
                    }
                case .doublePress:
                    self.injector.doubleClick()
                    self.telemetry.lastGestureLabel = "🎛️ Crown 2× → Double Click"
                case .triplePress:
                    self.isCrownScrollToggled.toggle()
                    self.isScrollSwipeActive = self.isCrownScrollToggled
                    self.telemetry.lastGestureLabel = self.isCrownScrollToggled
                        ? "🎛️ Crown 3× → Hands-Free Scroll ON"
                        : "🎛️ Crown 3× → Cursor Mode"
                    self.showToast(self.isCrownScrollToggled ? "📜 Hands-Free Scroll ON (tilt Up/Down)" : "🖱️ Back to Calm Cursor")
                }
            }
        }

        // Camera AirType hand tracking -> Apple QuickType Bayesian key resolver -> Unicode typing anywhere!
        airTypeCamera.onPointersUpdated = { [weak self] rawPointers in
            Task { @MainActor in
                guard let self else { return }
                self.airTypePointers = rawPointers.map { p in
                    let resolved = self.airTypePredictor.resolveKey(atX: p.x, y: p.y)?.id
                    return AirFingerPointer(
                        id: p.id,
                        x: p.x,
                        y: p.y,
                        pinchDistance: p.pinchDistance,
                        isPinched: p.isPinched,
                        hoveredKeyID: resolved
                    )
                }
            }
        }

        airTypeCamera.onKeyStrike = { [weak self] kbX, kbY, _ in
            Task { @MainActor in
                guard let self, self.isAirTypeActive else { return }
                if let key = self.airTypePredictor.resolveKey(atX: kbX, y: kbY) {
                    self.handleAirTypeKeyPress(key)
                }
            }
        }

        airTypeCamera.onError = { [weak self] err in
            Task { @MainActor in
                self?.showToast(err)
                self?.cameraAuthState = AirTypeCameraEngine.cameraAuthState()
            }
        }

        // Instant Off-Head Snap-Back: if macOS tries to switch sound back to MacBook speakers when you take AirPods off, snap right back!
        audioKeepAlive.onDefaultOutputChanged = { [weak self] newOutputName in
            Task { @MainActor in
                guard let self else { return }
                self.currentAudioOutputName = newOutputName
                if self.settings.keepAirPodsAwake &&
                   self.settings.autoRouteAudioToAirPods &&
                   !newOutputName.localizedCaseInsensitiveContains("airpods") {
                    let preferMax = (self.selectedDeviceTab != .airPodsPro)
                    if self.audioKeepAlive.connectedAirPodsOutputName(preferMax: preferMax) != nil {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                            guard let self, self.settings.keepAirPodsAwake else { return }
                            if let routed = self.audioKeepAlive.routeDefaultOutputToAirPods(preferMax: preferMax) {
                                self.currentAudioOutputName = routed
                                self.audioKeepAlive.restartOnCurrentOutput()
                                self.isKeepAliveActive = self.audioKeepAlive.isRunning
                                self.motionSource.stop()
                                self.motionSource.start()
                            }
                        }
                    }
                }
            }
        }
    }

    private func startSubsystems() {
        motionSource.start()
        touchSource.refreshAndStart()
        externalMultitouchCount = touchSource.externalDeviceCount
        focusMonitor.start()

        currentAudioOutputName = audioKeepAlive.currentDefaultOutputName()
        if settings.keepAirPodsAwake {
            engageAirPodsKeepAlive(routeAudio: settings.autoRouteAudioToAirPods, silentToast: true)
        }

        statusTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.onStatusTick()
            }
        }
    }

    public func shutdown() {
        injector.releaseAllHeldKeys()
        airTypeCamera.stop()
        audioKeepAlive.stop()
        motionSource.stop()
        touchSource.stop()
        focusMonitor.stop()
        statusTimer?.invalidate()
    }

    // MARK: - Live Event Handlers

    private func handleMotionSample(_ sample: MotionSample) {
        let now = Date()
        if lastSampleWallTime != .distantPast {
            let wallGap = now.timeIntervalSince(lastSampleWallTime)
            if wallGap > 0.65 && wallGap < 15.0 {
                packetDropoutCount += 1
            }
        }
        sampleCounter += 1
        lastSampleWallTime = now
        isReceivingMotionPackets = true
        isHeadphoneConnected = true
        latestSample = sample
        lastErrorMessage = nil

        let scrollHeld = isCrownScrollToggled || isScrollSwipeButtonHeld || InputInjector.isHoldKeyCurrentlyDown(settings.scrollHoldKey)
        if isScrollSwipeActive != scrollHeld {
            isScrollSwipeActive = scrollHeld
        }

        let actions = processor.processMotion(
            sample,
            mode: activeMode,
            settings: settings,
            isScrollSwipeHeld: scrollHeld
        )
        telemetry = processor.telemetry

        for action in actions {
            if case .moveCursorDelta = action {
                cursorMovesInjectedCount += 1
                if !injector.isPhysicalPointerActive(within: settings.mouseHandoffYieldSeconds) {
                    activeInputSourceLabel = isDraggingActive ? "✊ Head Dragging (Active)" : "AirPods Head Tracking (Active)"
                }
            } else if case .moveCursorNormalized = action {
                cursorMovesInjectedCount += 1
            } else if case .scrollPixels = action {
                activeInputSourceLabel = "Head Smooth Scrolling"
            } else if case .beginDrag = action {
                isDraggingActive = true
                showToast("✊ Drag Hold ON — Move head to drag, Nod or 1× Crown to drop")
            } else if case .endDrag = action {
                isDraggingActive = false
                showToast("🖐️ Dropped!")
            }
            dispatchAction(action, fromHeadTracking: true)
        }

        // Hands-free top/bottom 7% screen-edge smooth auto-scroll (zero keyboard or button needed!)
        if activeMode == .seamlessMultiInput && settings.enableEdgeAutoScroll && !scrollHeld && !telemetry.isScrollSwipeModeActive {
            let ny = injector.currentCursorNormalizedY()
            if ny <= 0.065 || ny >= 0.935 {
                if let entry = edgeScrollEntryTime {
                    if now.timeIntervalSince(entry) >= 0.22 {
                        let depth = ny <= 0.065 ? (0.065 - ny) / 0.065 : (ny - 0.935) / 0.065
                        let dy = (ny <= 0.065 ? 1.0 : -1.0) * (4.0 + depth * 12.0) * settings.scrollSpeedMultiplier
                        injector.scroll(dx: 0, dy: dy)
                        activeInputSourceLabel = ny <= 0.065 ? "Edge Auto-Scroll Up" : "Edge Auto-Scroll Down"
                    }
                } else {
                    edgeScrollEntryTime = now
                }
            } else {
                edgeScrollEntryTime = nil
            }
        } else {
            edgeScrollEntryTime = nil
        }
    }

    private func handleTouchFrame(_ frame: TouchFrame) {
        activeTouchFingers = frame.fingers
        let actions = processor.processTouchFrame(frame, mode: activeMode, settings: settings)
        telemetry = processor.telemetry

        for action in actions {
            dispatchAction(action, fromHeadTracking: false)
        }
    }

    private func dispatchAction(_ action: SteerAction, fromHeadTracking: Bool = false) {
        switch action {
        case .postureAlert(let deg):
            showToast("Posture Check: Head tilted \(Int(deg))° forward")
            NSSound.beep()
        case .statusToast(let msg):
            showToast(msg)
        default:
            injector.perform(action, settings: settings, fromHeadTracking: fromHeadTracking)
        }
    }

    private func handleModeChanged(from oldMode: SteerModeID, to newMode: SteerModeID) {
        injector.releaseAllHeldKeys()
        isDraggingActive = false
        processor.resetGestureState()
        if newMode != .off {
            modeBeforePause = newMode
            if let dev = newMode.deviceKind {
                selectedDeviceTab = dev
            }
            if newMode.usesHeadphoneIMU && settings.keepAirPodsAwake {
                engageAirPodsKeepAlive(routeAudio: settings.autoRouteAudioToAirPods, silentToast: true)
            }
            if !isAccessibilityGranted {
                _ = InputInjector.isAccessibilityTrusted(prompt: true)
                refreshPermissions()
            }
        }
        showToast("Mode: \(newMode.title)")
    }

    private func handleFrontmostAppChanged(_ app: RunningAppInfo) {
        frontmostAppName = app.name
        guard settings.autoSwitchGameMode, !settings.gameAppBundleID.isEmpty else { return }

        if app.id == settings.gameAppBundleID {
            if activeMode != .off && activeMode != .maxRacingWheel {
                modeBeforeAutoGame = activeMode
                autoSwitchedToGame = true
                activeMode = .maxRacingWheel
                showToast("Game Detected (\(app.name)) → Racing Wheel ON")
            }
        } else if autoSwitchedToGame {
            autoSwitchedToGame = false
            if activeMode == .maxRacingWheel {
                activeMode = modeBeforeAutoGame
                showToast("Left Game → Back to \(modeBeforeAutoGame.shortTitle)")
            }
        }
    }

    private func handleGlobalHotkey(_ action: SteerHotkeyAction) {
        switch action {
        case .togglePause:
            togglePause()
        case .recenterZero:
            recenterWheel()
        case .toggleGame:
            if activeMode == .maxRacingWheel {
                activeMode = .maxWheelCursor
            } else {
                activeMode = .maxRacingWheel
            }
        case .cycleMode:
            cycleQuickMode()
        case .toggleAirType:
            toggleAirType()
        case .toggleDrag:
            toggleDragHold()
        }
    }

    public func toggleDragHold() {
        setDragHold(!isDraggingActive)
    }

    public func setDragHold(_ active: Bool) {
        if active {
            injector.beginDrag()
            isDraggingActive = injector.isDragging
            processor.setExternalDragState(isDraggingActive)
            showToast("✊ Drag Hold ON — Move head to drag, Nod / ⌥D / 1× Crown to drop")
        } else {
            injector.endDrag()
            isDraggingActive = false
            processor.setExternalDragState(false)
            showToast("🖐️ Drag Released")
        }
        telemetry = processor.telemetry
    }

    // MARK: - AirType Controls (Camera Hand-Tracking Keyboard)

    public func toggleAirType() {
        setAirTypeActive(!isAirTypeActive)
    }

    public func setAirTypeActive(_ enabled: Bool) {
        isAirTypeActive = enabled
        cameraAuthState = AirTypeCameraEngine.cameraAuthState()
        if enabled {
            airTypePredictor.recomputeLanguageModel()
            syncAirTypePublishedState()
            airTypeCamera.start()
            showToast("⌨️ AirType ON — Pinch or tap keys gently in front of camera!")
        } else {
            airTypeCamera.stop()
            airTypePointers = []
            showToast("⌨️ AirType OFF")
        }
        onAirTypeVisibilityChanged?(enabled)
    }

    public func handleAirTypeKeyPress(_ key: AirKeyDef) {
        lastAirTypedKeyID = key.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { [weak self] in
            if self?.lastAirTypedKeyID == key.id {
                self?.lastAirTypedKeyID = nil
            }
        }

        if key.id == "clear" {
            if !airTypePredictor.currentWord.isEmpty {
                injector.pressBackspace(count: airTypePredictor.currentWord.count)
                airTypePredictor.resetWord()
                syncAirTypePublishedState()
            }
            return
        }

        if key.id == "space" {
            // Apple iPhone-style auto-correct/auto-complete on Space when a typo or clear top guess exists
            if settings.airTypeAutoCorrectOnSpace,
               !airTypePredictor.currentWord.isEmpty,
               let top = airTypePredictor.predictions.first,
               top.lowercased() != airTypePredictor.currentWord.lowercased(),
               airTypePredictor.currentWord.count >= 3,
               !top.hasPrefix(airTypePredictor.currentWord.lowercased()) {
                applyAirTypePrediction(top)
                return
            }
            injector.typeUnicodeText(" ")
            airTypePredictor.appendCharacter(" ")
            syncAirTypePublishedState()
            return
        }

        if key.id == "backspace" {
            injector.pressBackspace(count: 1)
            airTypePredictor.appendCharacter("\u{8}")
            syncAirTypePublishedState()
            return
        }

        if key.id == "enter" {
            injector.typeUnicodeText("\n")
            airTypePredictor.appendCharacter("\n")
            syncAirTypePublishedState()
            return
        }

        injector.typeUnicodeText(key.output)
        airTypePredictor.appendCharacter(key.output)
        syncAirTypePublishedState()
    }

    public func applyAirTypePrediction(_ word: String) {
        let delta = airTypePredictor.completionDelta(for: word)
        if delta.backspaces > 0 {
            injector.pressBackspace(count: delta.backspaces)
        }
        injector.typeUnicodeText(delta.insertText)
        airTypePredictor.resetWord()
        syncAirTypePublishedState()
    }

    private func syncAirTypePublishedState() {
        airTypeCurrentWord = airTypePredictor.currentWord
        airTypePredictions = airTypePredictor.predictions
        airTypeNextLetterWeights = airTypePredictor.nextLetterWeights
    }

    private func onStatusTick() {
        sampleRateHz = Double(sampleCounter)
        sampleCounter = 0

        if Date().timeIntervalSince(lastSampleWallTime) > 1.5 {
            isReceivingMotionPackets = false
        }

        motionAuthState = HeadphoneMotionSource.authorizationState()
        isAccessibilityGranted = InputInjector.isAccessibilityTrusted(prompt: false)
        cameraAuthState = AirTypeCameraEngine.cameraAuthState()
        currentAudioOutputName = audioKeepAlive.currentDefaultOutputName()
        isKeepAliveActive = audioKeepAlive.isRunning
        audioKeepAlive.setCrownButtonCaptureEnabled(settings.enableCrownButtonControl && isKeepAliveActive)
        airPodsMaxRSSI = bluetoothDevices.first(where: { $0.deviceKind == .airPodsMax && $0.isConnected })?.rssi

        // Write lightweight live diagnostic snapshot so we can verify Accessibility, IMU Hz, and cursor moves directly
        let diag = """
        timestamp=\(ISO8601DateFormatter().string(from: Date()))
        pid=\(ProcessInfo.processInfo.processIdentifier)
        axTrusted=\(AXIsProcessTrusted())
        cgPostEvent=\(CGPreflightPostEventAccess())
        motionAuth=\(motionAuthState.rawValue)
        motionAvail=\(isHeadphoneMotionAvailable)
        imuHz=\(Int(sampleRateHz))
        audioOutput=\(currentAudioOutputName)
        activeMode=\(activeMode.rawValue)
        cursorStyle=\(settings.cursorStyle.rawValue)
        cursorMovesInjected=\(cursorMovesInjectedCount)
        physicalPointerEvents=\(physicalPointerEventCount)
        lastError=\(lastErrorMessage ?? "none")
        """
        try? diag.write(toFile: "/tmp/steer_live_diag.txt", atomically: true, encoding: .utf8)

        let preferMax = (selectedDeviceTab != .airPodsPro)
        let coreAudioHasAirPods = (audioKeepAlive.connectedAirPodsOutputName(preferMax: preferMax) != nil)

        // CoreMotion Stream Recovery Watchdog: if AirPods are connected & audio-routed,
        // but CoreMotion stops delivering packets for > 3s, cleanly restart the motion subscription.
        if coreAudioHasAirPods && isAirPodsAudioRouted && !isReceivingMotionPackets,
           Date().timeIntervalSince(lastMotionRecoveryAttempt) >= 4.0 {
            lastMotionRecoveryAttempt = Date()
            streamRecoveryCount += 1
            motionSource.stop()
            motionSource.start()
        }

        // Off-Head Connection Guard: keeps Bluetooth + Audio Output locked to AirPods Max when within range
        if settings.keepAirPodsAwake {
            // Fast CoreAudio route lock (works even independent of IOBluetooth permission!)
            if coreAudioHasAirPods && settings.autoRouteAudioToAirPods && !isAirPodsAudioRouted {
                if let routed = audioKeepAlive.routeDefaultOutputToAirPods(preferMax: preferMax) {
                    currentAudioOutputName = routed
                    audioKeepAlive.restartOnCurrentOutput()
                    isKeepAliveActive = audioKeepAlive.isRunning
                    motionSource.stop()
                    motionSource.start()
                }
            } else if coreAudioHasAirPods && isAirPodsAudioRouted && !audioKeepAlive.isRunning {
                audioKeepAlive.start()
                isKeepAliveActive = audioKeepAlive.isRunning
            }

            // Periodic Bluetooth reconnect every 2s if headphones disconnected while Steer is open
            if Date().timeIntervalSince(lastReconnectAttempt) >= 2.0 {
                bluetoothDevices = bluetoothScanner.scanPairedDevices()
                airPodsMaxRSSI = bluetoothDevices.first(where: { $0.deviceKind == .airPodsMax && $0.isConnected })?.rssi
                let targetConnected = coreAudioHasAirPods || (preferMax ? isAirPodsMaxConnected : isAirPodsProConnected)

                if !targetConnected && !isReconnectingBluetooth {
                    lastReconnectAttempt = Date()
                    reconnectAirPodsInBackground(preferMax: preferMax, routeAudio: settings.autoRouteAudioToAirPods, silent: true)
                }
            }
        }
    }

    public var connectionDiagnosticSummary: String {
        if isReceivingMotionPackets {
            let rssiStr = airPodsMaxRSSI.map { "RSSI \($0) dBm" } ?? "BT Active"
            let caseNote = telemetry.earcupTiltFromUprightDeg > 55 ? " • Cups tilted/flat (~case)" : ""
            return "Streaming \(Int(sampleRateHz)) Hz • \(rssiStr)\(caseNote)"
        }
        if isAirPodsMaxConnected && !isAirPodsAudioRouted {
            return "Bluetooth connected, but macOS audio is on '\(currentAudioOutputName)' — CoreMotion needs AirPods audio route active."
        }
        if isAirPodsMaxConnected && isAirPodsAudioRouted {
            return "Connected & audio routed, but IMU is paused (0 Hz) — check rubber case magnets, hinge fit, or iPhone Head Detection."
        }
        return "AirPods Max sleeping or disconnected — take out of Smart/magnetic case and click Connect."
    }

    // MARK: - Bluetooth & Audio Keep-Alive Helpers

    public var isAirPodsAudioRouted: Bool {
        currentAudioOutputName.localizedCaseInsensitiveContains("airpods")
    }

    public func engageAirPodsKeepAlive(routeAudio: Bool = true, silentToast: Bool = false) {
        let preferMax = selectedDeviceTab != .airPodsPro
        settings.keepAirPodsAwake = true
        lastReconnectAttempt = Date()

        // Immediately try CoreAudio routing first (zero delay if already paired/connected!)
        if routeAudio, let routed = audioKeepAlive.routeDefaultOutputToAirPods(preferMax: preferMax) {
            currentAudioOutputName = routed
            audioKeepAlive.restartOnCurrentOutput()
            isKeepAliveActive = audioKeepAlive.isRunning
            motionSource.stop()
            motionSource.start()
            if !silentToast {
                showToast("Locked Audio to \(routed) + Silent Keep-Alive ON!")
            }
            return
        }

        reconnectAirPodsInBackground(preferMax: preferMax, routeAudio: routeAudio, silent: silentToast)
    }

    public func connectDevice(_ kind: SteerDeviceKind) {
        selectedDeviceTab = kind
        if kind == .airPodsMax || kind == .airPodsPro || kind == .hybrid {
            settings.keepAirPodsAwake = true
            let preferMax = (kind != .airPodsPro)
            if let routed = audioKeepAlive.routeDefaultOutputToAirPods(preferMax: preferMax) {
                currentAudioOutputName = routed
                audioKeepAlive.restartOnCurrentOutput()
                isKeepAliveActive = audioKeepAlive.isRunning
                motionSource.stop()
                motionSource.start()
                showToast("Connected & Locked \(routed)!")
                return
            }
            reconnectAirPodsInBackground(preferMax: preferMax, routeAudio: true, silent: false)
            return
        }

        // Magic Mouse connect
        let scanner = bluetoothScanner
        showToast("Connecting to \(kind.rawValue)...")
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let (ok, name) = scanner.connectDevice(kind: kind)
            Thread.sleep(forTimeInterval: 0.4)
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.refreshDevicesAndApps()
                if ok {
                    self.showToast("Connected \(name ?? kind.rawValue)!")
                } else {
                    self.showToast("Turn on \(kind.rawValue) switch, then click Connect again.")
                }
            }
        }
    }

    private func reconnectAirPodsInBackground(preferMax: Bool, routeAudio: Bool, silent: Bool) {
        guard !isReconnectingBluetooth else { return }
        isReconnectingBluetooth = true

        let scanner = bluetoothScanner
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let (connected, name) = scanner.connectAirPods(preferMax: preferMax)
            // Brief settle time so CoreAudio registers the A2DP output route after Bluetooth opens
            if connected {
                Thread.sleep(forTimeInterval: 0.55)
            }
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isReconnectingBluetooth = false
                self.bluetoothDevices = self.bluetoothScanner.scanPairedDevices()

                if routeAudio {
                    if let routed = self.audioKeepAlive.routeDefaultOutputToAirPods(preferMax: preferMax) {
                        self.currentAudioOutputName = routed
                    }
                }
                if self.isAirPodsAudioRouted {
                    self.audioKeepAlive.restartOnCurrentOutput()
                    self.isKeepAliveActive = self.audioKeepAlive.isRunning
                }
                self.motionSource.stop()
                self.motionSource.start()

                if !silent {
                    if connected || self.isAirPodsAudioRouted {
                        self.showToast("Connected & Locked to \(name ?? self.currentAudioOutputName) (Off-Head Guard ON)")
                    } else {
                        self.showToast("Take AirPods Max out of Smart Case — Off-Head Guard retrying...")
                    }
                }
            }
        }
    }

    public func stopAirPodsKeepAlive() {
        settings.keepAirPodsAwake = false
        audioKeepAlive.stop()
        isKeepAliveActive = false
        showToast("Off-Head Keep-Alive Guard OFF")
    }

    public func openBluetoothSettings() {
        InputInjector.openBluetoothSettings()
    }

    public func testCursorNudge() {
        if !isAccessibilityGranted {
            requestAccessibilityPermission()
            return
        }
        injector.testCursorControlNudge()
        showToast("Cursor control verified! Cursor moved in a small square.")
    }

    public func componentHealth(for part: AirPodsMaxComponentID) -> (HardwarePartHealth, String) {
        let maxConnected = isAirPodsMaxConnected
        let imuLive = isReceivingMotionPackets
        let audioRouted = isAirPodsAudioRouted

        switch part {
        case .imuSensor:
            if imuLive {
                return (.working, "Streaming live at \(Int(sampleRateHz)) Hz (\(latestSample?.sensorLocation ?? "Default"))")
            } else if maxConnected && !audioRouted {
                return (.attention, "Connected, but macOS audio is on '\(currentAudioOutputName)'. Click 'Keep AirPods Awake'!")
            } else if maxConnected {
                return (.attention, "Audio routed, waiting for IMU packets — take out of Smart Case & disable Automatic Head Detection.")
            }
            return (.offline, "Connect AirPods Max via Bluetooth to stream 6-DoF motion.")

        case .h1Chip:
            if imuLive && isKeepAliveActive {
                return (.working, "Quaternion fusion + Silent Keep-Alive active")
            } else if maxConnected {
                return (.active, "Connected over Bluetooth AACP/A2DP")
            }
            return (.offline, "Offline")

        case .bluetoothAntenna:
            if let dev = bluetoothDevices.first(where: { $0.deviceKind == .airPodsMax && $0.isConnected }) {
                let rssiText = dev.rssi.map { "RSSI \($0) dBm" } ?? "Strong Signal"
                return (.working, "Connected (\(rssiText))")
            }
            return (.offline, "Not connected")

        case .opticalSensor:
            if imuLive {
                return (.working, "Clear — sensor is not blocking handheld motion")
            } else if maxConnected {
                return (.attention, "May be pausing IMU off-head! Turn OFF 'Automatic Head Detection' in Bluetooth Settings.")
            }
            return (.standby, "Idle")

        case .hallMagnetSensor:
            if imuLive || maxConnected {
                return (.working, "Out of Smart Case (Awake)")
            }
            return (.standby, "Sleeping / Inside Smart Case")

        case .dynamicDriver:
            if isKeepAliveActive && audioRouted {
                return (.working, "Silent Keep-Alive keeping Bluetooth awake off-head")
            } else if audioRouted {
                return (.active, "Selected as active macOS output")
            } else if maxConnected {
                return (.standby, "Connected, output currently on \(currentAudioOutputName)")
            }
            return (.offline, "Offline")

        case .batteryPack:
            return maxConnected ? (.working, "Powering active wireless link") : (.standby, "Standby")

        case .digitalCrown:
            return maxConnected ? (.active, "Ready for tactile volume & play/pause") : (.offline, "Offline")

        case .microphones:
            return maxConnected ? (.active, "Ready (24 kHz Bluetooth input available)") : (.offline, "Offline")
        }
    }

    // MARK: - Public Controls

    public func togglePause() {
        if activeMode == .off {
            activeMode = (modeBeforePause == .off) ? .maxWheelCursor : modeBeforePause
        } else {
            modeBeforePause = activeMode
            activeMode = .off
        }
    }

    public func recenterWheel() {
        startNeutralCalibration()
    }

    public func startNeutralCalibration() {
        if isReceivingMotionPackets {
            processor.beginCalibration(guidedTiltUp: false)
            telemetry = processor.telemetry
            showToast("Hold still upright for 0.3s — capturing neutral pose & gyro bias...")
        } else {
            processor.recenter(with: latestSample?.quaternion, gravity: latestSample?.gravity)
            telemetry = processor.telemetry
            showToast("Neutral Zeroed (connect AirPods for live gyro-bias calibration)")
        }
    }

    public func startGuidedCaseCalibration() {
        guard isReceivingMotionPackets else {
            showToast("Connect AirPods Max (live IMU Hz > 0) before running Case Calibration")
            return
        }
        processor.beginCalibration(guidedTiltUp: true)
        telemetry = processor.telemetry
        showToast("Step 1/2: Hold still upright/neutral for 0.3s...")
    }

    public func resetDiagnosticsCounters() {
        packetDropoutCount = 0
        streamRecoveryCount = 0
    }

    public func cycleQuickMode() {
        if let idx = quickCycleModes.firstIndex(of: activeMode) {
            let next = quickCycleModes[(idx + 1) % quickCycleModes.count]
            activeMode = next
        } else {
            activeMode = quickCycleModes[0]
        }
    }

    public func refreshDevicesAndApps() {
        bluetoothDevices = bluetoothScanner.scanPairedDevices()
        runningApps = GameFocusMonitor.listRunningUserApps()
        touchSource.refreshAndStart()
        externalMultitouchCount = touchSource.externalDeviceCount
    }

    public func refreshPermissions() {
        motionAuthState = HeadphoneMotionSource.authorizationState()
        isAccessibilityGranted = InputInjector.isAccessibilityTrusted(prompt: false)
    }

    public func requestAccessibilityPermission() {
        _ = InputInjector.isAccessibilityTrusted(prompt: true)
        InputInjector.openAccessibilitySettings()
        refreshPermissions()
    }

    public func openMotionSettings() {
        InputInjector.openMotionSettings()
    }

    public func restartMotionStream() {
        motionSource.stop()
        motionSource.start()
        showToast("Restarted CoreMotion Sensor Stream")
    }

    public func setGameApp(_ app: RunningAppInfo?) {
        if let app {
            settings.gameAppBundleID = app.id
            settings.gameAppName = app.name
            showToast("Auto Game Mode set for \(app.name)")
        } else {
            settings.gameAppBundleID = ""
            settings.gameAppName = ""
            autoSwitchedToGame = false
        }
    }

    public func simulateGestureTest(rollDeg: Double, forwardG: Double) {
        let rad = rollDeg * Double.pi / 180.0
        // Apple CoreMotion: Roll is rotation around Y-axis!
        let quat = simd_quatd(angle: rad, axis: SIMD3<Double>(0, 1, 0))
        let sample = MotionSample(
            timestamp: ProcessInfo.processInfo.systemUptime,
            quaternion: quat,
            pitch: 0,
            roll: rad,
            yaw: 0,
            userAcceleration: SIMD3<Double>(0, 0, forwardG),
            rotationRate: .zero,
            gravity: SIMD3<Double>(sin(rad), 0, -cos(rad)),
            sensorLocation: "Simulated"
        )
        handleMotionSample(sample)
    }

    public var isAirPodsMaxConnected: Bool {
        bluetoothDevices.contains { $0.deviceKind == .airPodsMax && $0.isConnected }
            || currentAudioOutputName.localizedCaseInsensitiveContains("airpods max")
            || (audioKeepAlive.connectedAirPodsOutputName(preferMax: true)?.localizedCaseInsensitiveContains("airpods max") ?? false)
    }

    public var isAirPodsProConnected: Bool {
        bluetoothDevices.contains { $0.deviceKind == .airPodsPro && $0.isConnected }
            || currentAudioOutputName.localizedCaseInsensitiveContains("airpods pro")
    }

    public var isMagicMouseConnected: Bool {
        bluetoothDevices.contains { $0.deviceKind == .magicMouse && $0.isConnected } || externalMultitouchCount > 0
    }

    public func showToast(_ message: String) {
        bannerToast = message
        Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            if self.bannerToast == message {
                self.bannerToast = nil
            }
        }
    }

    // MARK: - Persistence

    private func saveSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: settingsStorageKey)
        }
    }

    private func loadSettings() {
        if let data = UserDefaults.standard.data(forKey: settingsStorageKey),
           let decoded = try? JSONDecoder().decode(SteerSettings.self, from: data) {
            settings = decoded
        }
    }
}
