import Foundation
import AppKit
import ApplicationServices
import Carbon

public final class InputInjector {
    private static let syntheticEventTag: Int64 = 0x53544552 // 'STER'

    private let eventSource: CGEventSource?
    private var cachedBounds: CGRect = CGRect(x: 0, y: 0, width: 1440, height: 900)
    private var screenObserver: NSObjectProtocol?
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var globalFlagsMonitor: Any?
    private var localFlagsMonitor: Any?

    private var heldKeyCodes: Set<CGKeyCode> = []
    private var pwmTimer: DispatchSourceTimer?
    private var currentSteeringTarget: Double = 0.0
    private var currentKeyScheme: GameSteeringKeyScheme = .arrows
    private var currentSteeringStyle: GameSteeringStyle = .analogPWM
    private var pwmPhase: Int = 0
    private let pwmSteps = 10 // 10 steps * 6ms = 60ms PWM cycle
    private var subpixelX: Double = 0
    private var subpixelY: Double = 0

    // Passive Mouse/Trackpad handoff tracking (never intercepts or blocks native input!)
    public private(set) var lastPhysicalPointerTime: TimeInterval = 0
    public private(set) var physicalPointerEventCount: Int = 0
    public private(set) var isDragging: Bool = false
    private var lastSyntheticLocation: CGPoint?
    private var lastSyntheticTime: TimeInterval = 0
    public var onPhysicalPointerActivity: ((Bool) -> Void)? // true if scroll, false if move/drag
    public var onModifierFlagsChanged: ((NSEvent.ModifierFlags) -> Void)?

    public init() {
        let src = CGEventSource(stateID: .hidSystemState)
        // Crucial: 0.0 suppression interval ensures synthetic cursor deltas NEVER lag or block native Mouse/Trackpad!
        src?.localEventsSuppressionInterval = 0.0
        self.eventSource = src
        refreshDisplayBounds()
        installObservers()
    }

    deinit {
        releaseAllHeldKeys()
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
        }
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
        }
        if let globalFlagsMonitor {
            NSEvent.removeMonitor(globalFlagsMonitor)
        }
        if let localFlagsMonitor {
            NSEvent.removeMonitor(localFlagsMonitor)
        }
    }

    private func installObservers() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshDisplayBounds()
        }

        // Passive read-only observers for native Magic Mouse & Trackpad events (zero interception/latency!)
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .scrollWheel]
        ) { [weak self] event in
            self?.recordPhysicalPointerIfNative(event)
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .scrollWheel]
        ) { [weak self] event in
            self?.recordPhysicalPointerIfNative(event)
            return event
        }

        // Passive modifier key hold monitor (for Hold ⌥ Option / ⌃ Control + Head Scroll & Window Swipe!)
        globalFlagsMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.onModifierFlagsChanged?(event.modifierFlags)
        }
        localFlagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.onModifierFlagsChanged?(event.modifierFlags)
            return event
        }
    }

    private func recordPhysicalPointerIfNative(_ event: NSEvent) {
        let now = ProcessInfo.processInfo.systemUptime
        // Ignore macOS WindowServer's immediate echo of our own synthetic CGEvent (WindowServer strips userData!)
        if let cg = event.cgEvent,
           cg.getIntegerValueField(.eventSourceUserData) == Self.syntheticEventTag {
            return
        }
        if (now - lastSyntheticTime) < 0.045 {
            if let lastSynth = lastSyntheticLocation {
                let live = currentMouseLocationCG()
                // If cursor is still within 4px of where Steer just moved it, it's our own synthetic echo!
                if hypot(live.x - lastSynth.x, live.y - lastSynth.y) <= 4.5 {
                    return
                }
            } else {
                return
            }
        }
        lastPhysicalPointerTime = now
        physicalPointerEventCount += 1
        onPhysicalPointerActivity?(event.type == .scrollWheel)
    }

    public static func isHoldKeyCurrentlyDown(_ choice: ScrollHoldKeyChoice) -> Bool {
        let flags = CGEventSource.flagsState(.combinedSessionState)
        switch choice {
        case .optionKey:
            return flags.contains(.maskAlternate) && !flags.contains(.maskCommand)
        case .controlKey:
            return flags.contains(.maskControl) && !flags.contains(.maskCommand)
        case .shiftKey:
            return flags.contains(.maskShift) && !flags.contains(.maskCommand)
        case .disabled:
            return false
        }
    }

    public func refreshDisplayBounds() {
        var displayCount: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &displayCount)
        guard displayCount > 0 else {
            cachedBounds = CGRect(x: 0, y: 0, width: 1440, height: 900)
            return
        }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(displayCount))
        CGGetActiveDisplayList(displayCount, &displays, &displayCount)
        var union = CGRect.null
        for d in displays {
            union = union.union(CGDisplayBounds(d))
        }
        cachedBounds = union.isNull ? CGRect(x: 0, y: 0, width: 1440, height: 900) : union
    }

    /// True ONLY if a genuine native physical Mouse or Trackpad event arrived within `yieldSeconds`.
    /// Never compares async cursor coordinates so synthetic head-tracking moves can never self-throttle!
    public func isPhysicalPointerActive(within yieldSeconds: Double) -> Bool {
        let now = ProcessInfo.processInfo.systemUptime
        return (now - lastPhysicalPointerTime) < yieldSeconds
    }

    // MARK: - Accessibility Permissions

    public static func isAccessibilityTrusted(prompt: Bool = false) -> Bool {
        if prompt {
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            let options = [key: true] as CFDictionary
            let ax = AXIsProcessTrustedWithOptions(options)
            if !ax { _ = CGRequestPostEventAccess() }
            return ax || CGPreflightPostEventAccess()
        }
        return AXIsProcessTrusted() || CGPreflightPostEventAccess()
    }

    public static func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    public static func openMotionSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Motion") {
            NSWorkspace.shared.open(url)
        }
    }

    public static func openBluetoothSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Cursor Control (Zero-Lag, Zero-Suppression Relative Delta)

    /// Returns normalized Y cursor position on the active screen (0.0 = very top edge, 1.0 = very bottom edge).
    public func currentCursorNormalizedY() -> Double {
        let pos = currentMouseLocationCG()
        let b = cachedBounds
        guard b.height > 10 else { return 0.5 }
        return min(max((pos.y - b.minY) / b.height, 0.0), 1.0)
    }

    private func currentMouseLocationCG() -> CGPoint {
        CGEvent(source: nil)?.location ?? CGPoint(x: 400, y: 400)
    }

    public func moveCursor(dx: Double, dy: Double, yieldWindowSeconds: Double = 0.0) {
        if yieldWindowSeconds > 0 && isPhysicalPointerActive(within: yieldWindowSeconds) {
            return
        }

        subpixelX += dx
        subpixelY += dy
        let stepX = trunc(subpixelX)
        let stepY = trunc(subpixelY)
        guard stepX != 0 || stepY != 0 else { return }
        subpixelX -= stepX
        subpixelY -= stepY

        let cur = currentMouseLocationCG()
        let bounds = cachedBounds
        let nx = min(max(cur.x + stepX, bounds.minX + 1), bounds.maxX - 1)
        let ny = min(max(cur.y + stepY, bounds.minY + 1), bounds.maxY - 1)
        let target = CGPoint(x: nx, y: ny)

        lastSyntheticLocation = target
        lastSyntheticTime = ProcessInfo.processInfo.systemUptime

        // Critical: post .leftMouseDragged while holding cursor for dragging so macOS windows, files, text & sliders actually drag!
        let moveType: CGEventType = isDragging ? .leftMouseDragged : .mouseMoved
        if let ev = CGEvent(mouseEventSource: eventSource, mouseType: moveType, mouseCursorPosition: target, mouseButton: .left) {
            ev.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
            ev.setDoubleValueField(.mouseEventDeltaX, value: stepX)
            ev.setDoubleValueField(.mouseEventDeltaY, value: stepY)
            ev.post(tap: .cghidEventTap)
        }
    }

    public func beginDrag() {
        guard !isDragging else { return }
        let pos = currentMouseLocationCG()
        if let down = CGEvent(mouseEventSource: eventSource, mouseType: .leftMouseDown, mouseCursorPosition: pos, mouseButton: .left) {
            down.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
            down.setIntegerValueField(.mouseEventClickState, value: 1)
            down.post(tap: .cghidEventTap)
            isDragging = true
        }
    }

    public func endDrag() {
        guard isDragging else { return }
        isDragging = false
        let pos = currentMouseLocationCG()
        if let up = CGEvent(mouseEventSource: eventSource, mouseType: .leftMouseUp, mouseCursorPosition: pos, mouseButton: .left) {
            up.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
            up.setIntegerValueField(.mouseEventClickState, value: 1)
            up.post(tap: .cghidEventTap)
        }
    }

    public func moveCursorNormalized(nx: Double, ny: Double, yieldWindowSeconds: Double = 0.0) {
        if yieldWindowSeconds > 0 && isPhysicalPointerActive(within: yieldWindowSeconds) {
            return
        }
        let bounds = cachedBounds
        let clampedX = min(max(nx, 0.0), 1.0)
        let clampedY = min(max(ny, 0.0), 1.0)
        let target = CGPoint(
            x: bounds.minX + clampedX * bounds.width,
            y: bounds.minY + clampedY * bounds.height
        )
        if let ev = CGEvent(mouseEventSource: eventSource, mouseType: .mouseMoved, mouseCursorPosition: target, mouseButton: .left) {
            ev.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
            ev.post(tap: .cghidEventTap)
            lastSyntheticLocation = target
            lastSyntheticTime = ProcessInfo.processInfo.systemUptime
        }
    }

    public func testCursorControlNudge() {
        let steps: [(Double, Double)] = [(18, 0), (0, 18), (-18, 0), (0, -18)]
        for (i, step) in steps.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.055) { [weak self] in
                self?.moveCursor(dx: step.0, dy: step.1, yieldWindowSeconds: 0)
            }
        }
    }

    public func singleClick() {
        let pos = currentMouseLocationCG()
        guard let down = CGEvent(mouseEventSource: eventSource, mouseType: .leftMouseDown, mouseCursorPosition: pos, mouseButton: .left),
              let up = CGEvent(mouseEventSource: eventSource, mouseType: .leftMouseUp, mouseCursorPosition: pos, mouseButton: .left) else {
            return
        }
        down.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
        up.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
        down.setIntegerValueField(.mouseEventClickState, value: 1)
        up.setIntegerValueField(.mouseEventClickState, value: 1)
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    public func doubleClick() {
        let pos = currentMouseLocationCG()
        for clickState in [1, 2] {
            guard let down = CGEvent(mouseEventSource: eventSource, mouseType: .leftMouseDown, mouseCursorPosition: pos, mouseButton: .left),
                  let up = CGEvent(mouseEventSource: eventSource, mouseType: .leftMouseUp, mouseCursorPosition: pos, mouseButton: .left) else {
                return
            }
            down.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
            up.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
            down.setIntegerValueField(.mouseEventClickState, value: Int64(clickState))
            up.setIntegerValueField(.mouseEventClickState, value: Int64(clickState))
            down.post(tap: .cghidEventTap)
            up.post(tap: .cghidEventTap)
        }
    }

    public func middleClick() {
        let pos = currentMouseLocationCG()
        guard let down = CGEvent(mouseEventSource: eventSource, mouseType: .otherMouseDown, mouseCursorPosition: pos, mouseButton: .center),
              let up = CGEvent(mouseEventSource: eventSource, mouseType: .otherMouseUp, mouseCursorPosition: pos, mouseButton: .center) else {
            return
        }
        down.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
        up.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    public func scroll(dx: Double, dy: Double) {
        let iy = Int32(dy.rounded())
        let ix = Int32(dx.rounded())
        guard iy != 0 || ix != 0 else { return }
        if let ev = CGEvent(scrollWheelEvent2Source: eventSource, units: .pixel, wheelCount: 2, wheel1: iy, wheel2: ix, wheel3: 0) {
            ev.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
            ev.post(tap: .cghidEventTap)
        }
    }

    // MARK: - Game Mode Steering

    public func updateGameSteering(
        normalized: Double,
        scheme: GameSteeringKeyScheme,
        style: GameSteeringStyle
    ) {
        currentSteeringTarget = min(max(normalized, -1.0), 1.0)
        currentKeyScheme = scheme
        currentSteeringStyle = style

        if scheme == .mouseX {
            stopPWMTimer()
            releaseAllHeldKeys()
            if abs(currentSteeringTarget) > 0.01 {
                moveCursor(dx: currentSteeringTarget * 18.0, dy: 0)
            }
            return
        }

        let leftCode: CGKeyCode = (scheme == .wasd) ? CGKeyCode(kVK_ANSI_A) : CGKeyCode(kVK_LeftArrow)
        let rightCode: CGKeyCode = (scheme == .wasd) ? CGKeyCode(kVK_ANSI_D) : CGKeyCode(kVK_RightArrow)

        if style == .thresholdHold {
            stopPWMTimer()
            if currentSteeringTarget < -0.05 {
                setKeyHeld(rightCode, held: false)
                setKeyHeld(leftCode, held: true)
            } else if currentSteeringTarget > 0.05 {
                setKeyHeld(leftCode, held: false)
                setKeyHeld(rightCode, held: true)
            } else {
                setKeyHeld(leftCode, held: false)
                setKeyHeld(rightCode, held: false)
            }
        } else {
            ensurePWMTimerRunning()
        }
    }

    private func ensurePWMTimerRunning() {
        guard pwmTimer == nil else { return }
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now(), repeating: .milliseconds(6))
        timer.setEventHandler { [weak self] in
            self?.stepPWM()
        }
        pwmTimer = timer
        timer.resume()
    }

    private func stopPWMTimer() {
        pwmTimer?.cancel()
        pwmTimer = nil
    }

    private func stepPWM() {
        let leftCode: CGKeyCode = (currentKeyScheme == .wasd) ? CGKeyCode(kVK_ANSI_A) : CGKeyCode(kVK_LeftArrow)
        let rightCode: CGKeyCode = (currentKeyScheme == .wasd) ? CGKeyCode(kVK_ANSI_D) : CGKeyCode(kVK_RightArrow)
        let mag = abs(currentSteeringTarget)

        if mag < 0.04 {
            setKeyHeld(leftCode, held: false)
            setKeyHeld(rightCode, held: false)
            return
        }

        let dutySteps = mag >= 0.85 ? pwmSteps : max(1, Int((mag * Double(pwmSteps)).rounded()))
        let shouldHold = pwmPhase < dutySteps
        pwmPhase = (pwmPhase + 1) % pwmSteps

        if currentSteeringTarget < 0 {
            setKeyHeld(rightCode, held: false)
            setKeyHeld(leftCode, held: shouldHold)
        } else {
            setKeyHeld(leftCode, held: false)
            setKeyHeld(rightCode, held: shouldHold)
        }
    }

    private func setKeyHeld(_ keyCode: CGKeyCode, held: Bool) {
        if held {
            guard !heldKeyCodes.contains(keyCode) else { return }
            heldKeyCodes.insert(keyCode)
            postKey(keyCode, keyDown: true, flags: [])
        } else {
            guard heldKeyCodes.contains(keyCode) else { return }
            heldKeyCodes.remove(keyCode)
            postKey(keyCode, keyDown: false, flags: [])
        }
    }

    public func releaseAllHeldKeys() {
        endDrag()
        stopPWMTimer()
        currentSteeringTarget = 0
        for code in heldKeyCodes {
            postKey(code, keyDown: false, flags: [])
        }
        heldKeyCodes.removeAll()
    }

    // MARK: - Virtual Keys & Media

    public func pressKey(_ key: SteerVirtualKey) {
        switch key {
        case .leftArrow: tapKey(CGKeyCode(kVK_LeftArrow))
        case .rightArrow: tapKey(CGKeyCode(kVK_RightArrow))
        case .keyA: tapKey(CGKeyCode(kVK_ANSI_A))
        case .keyD: tapKey(CGKeyCode(kVK_ANSI_D))
        case .returnKey: tapKey(CGKeyCode(kVK_Return))
        case .escapeKey: tapKey(CGKeyCode(kVK_Escape))
        case .spaceLeft: tapKey(CGKeyCode(kVK_LeftArrow), flags: .maskControl)
        case .spaceRight: tapKey(CGKeyCode(kVK_RightArrow), flags: .maskControl)
        case .nextWindow: tapKey(CGKeyCode(kVK_ANSI_Grave), flags: .maskCommand)
        case .prevWindow: tapKey(CGKeyCode(kVK_ANSI_Grave), flags: [.maskCommand, .maskShift])
        case .missionControl: tapKey(CGKeyCode(kVK_UpArrow), flags: .maskControl)
        case .nextTab: tapKey(CGKeyCode(kVK_Tab), flags: .maskControl)
        case .prevTab: tapKey(CGKeyCode(kVK_Tab), flags: [.maskControl, .maskShift])
        case .zoomIn: tapKey(CGKeyCode(kVK_ANSI_Equal), flags: .maskCommand)
        case .zoomOut: tapKey(CGKeyCode(kVK_ANSI_Minus), flags: .maskCommand)
        case .screenshotArea: tapKey(CGKeyCode(kVK_ANSI_4), flags: [.maskCommand, .maskShift])
        }
    }

    private func tapKey(_ code: CGKeyCode, flags: CGEventFlags = []) {
        postKey(code, keyDown: true, flags: flags)
        postKey(code, keyDown: false, flags: flags)
    }

    private func postKey(_ code: CGKeyCode, keyDown: Bool, flags: CGEventFlags) {
        if let ev = CGEvent(keyboardEventSource: eventSource, virtualKey: code, keyDown: keyDown) {
            ev.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
            ev.flags = flags
            ev.post(tap: .cghidEventTap)
        }
    }

    // MARK: - AirType Unicode Text Injection (Types into ANY focused macOS app!)

    public func typeUnicodeText(_ text: String) {
        for scalar in text.unicodeScalars {
            if scalar == "\n" {
                tapKey(CGKeyCode(kVK_Return))
                continue
            }
            if scalar == "\u{8}" {
                tapKey(CGKeyCode(kVK_Delete))
                continue
            }
            var utf16 = Array(String(scalar).utf16)
            if let down = CGEvent(keyboardEventSource: eventSource, virtualKey: 0, keyDown: true),
               let up = CGEvent(keyboardEventSource: eventSource, virtualKey: 0, keyDown: false) {
                down.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: &utf16)
                up.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: &utf16)
                down.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
                up.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
                down.post(tap: .cghidEventTap)
                up.post(tap: .cghidEventTap)
            }
        }
    }

    public func pressBackspace(count: Int = 1) {
        guard count > 0 else { return }
        for _ in 0..<count {
            tapKey(CGKeyCode(kVK_Delete))
        }
    }

    public func sendMediaCommand(_ cmd: SteerMediaCommand) {
        let keyType: Int32
        switch cmd {
        case .volumeUp: keyType = 0
        case .volumeDown: keyType = 1
        case .mute: keyType = 7
        case .playPause: keyType = 16
        case .nextTrack: keyType = 17
        case .previousTrack: keyType = 18
        }
        postAuxMediaKey(keyType)
    }

    private func postAuxMediaKey(_ keyType: Int32) {
        for isDown in [true, false] {
            let flags = NSEvent.ModifierFlags(rawValue: isDown ? 0xA00 : 0xB00)
            let data1 = Int((keyType << 16) | (isDown ? 0xA00 : 0xB00))
            if let event = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: flags,
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: data1,
                data2: -1
            ), let cgEvent = event.cgEvent {
                cgEvent.post(tap: .cghidEventTap)
            }
        }
    }

    // MARK: - Unified Action Dispatch (Respects Cooperative Mouse/Trackpad Yield)

    public func perform(_ action: SteerAction, settings: SteerSettings, fromHeadTracking: Bool = false) {
        let yieldWindow = fromHeadTracking ? settings.mouseHandoffYieldSeconds : 0.0
        switch action {
        case .moveCursorDelta(let dx, let dy):
            moveCursor(dx: dx, dy: dy, yieldWindowSeconds: yieldWindow)
        case .moveCursorNormalized(let nx, let ny):
            moveCursorNormalized(nx: nx, ny: ny, yieldWindowSeconds: yieldWindow)
        case .singleClick:
            singleClick()
        case .doubleClick:
            doubleClick()
        case .middleClick:
            middleClick()
        case .beginDrag:
            beginDrag()
        case .endDrag:
            endDrag()
        case .scrollPixels(let dx, let dy):
            scroll(dx: dx, dy: dy)
        case .steerGame(let normalized):
            updateGameSteering(
                normalized: normalized,
                scheme: settings.gameKeyScheme,
                style: settings.gameSteeringStyle
            )
        case .pressKey(let key):
            pressKey(key)
        case .mediaCommand(let cmd):
            sendMediaCommand(cmd)
        case .postureAlert, .statusToast:
            break
        }
    }
}
