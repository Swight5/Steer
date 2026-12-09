import Foundation
import AppKit
import Carbon

public enum SteerHotkeyAction: UInt32 {
    case togglePause = 1   // Option + Space
    case recenterZero = 2  // Option + Z
    case toggleGame = 3    // Option + G
    case cycleMode = 4     // Option + M
    case toggleAirType = 5 // Option + T
    case toggleDrag = 6    // Option + D
}

public struct RunningAppInfo: Identifiable, Hashable, Sendable {
    public let id: String     // bundleIdentifier
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

private final class HotkeyDispatcher {
    static let shared = HotkeyDispatcher()
    var onHotkey: ((SteerHotkeyAction) -> Void)?
}

private let carbonHotkeyHandler: EventHandlerUPP = { _, eventRef, _ in
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        eventRef,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )
    if status == noErr, let action = SteerHotkeyAction(rawValue: hotKeyID.id) {
        DispatchQueue.main.async {
            HotkeyDispatcher.shared.onHotkey?(action)
        }
    }
    return noErr
}

public final class GameFocusMonitor {
    private var workspaceObserver: NSObjectProtocol?
    private var hotKeyRefs: [EventHotKeyRef] = []
    private var eventHandlerRef: EventHandlerRef?

    public var onFrontmostAppChanged: ((RunningAppInfo) -> Void)?
    public var onHotkey: ((SteerHotkeyAction) -> Void)?

    public init() {}

    deinit {
        stop()
    }

    public func start() {
        // Watch active app switches so clicking into a game automatically triggers Game Mode
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  let bundleID = app.bundleIdentifier else {
                return
            }
            let info = RunningAppInfo(id: bundleID, name: app.localizedName ?? bundleID)
            self?.onFrontmostAppChanged?(info)
        }

        registerGlobalHotkeys()
    }

    public func stop() {
        if let workspaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(workspaceObserver)
            self.workspaceObserver = nil
        }
        for ref in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
    }

    public static func listRunningUserApps() -> [RunningAppInfo] {
        let selfID = Bundle.main.bundleIdentifier
        let apps = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app -> RunningAppInfo? in
                guard let bid = app.bundleIdentifier, bid != selfID else { return nil }
                return RunningAppInfo(id: bid, name: app.localizedName ?? bid)
            }
        var seen = Set<String>()
        return apps.filter { seen.insert($0.id).inserted }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func registerGlobalHotkeys() {
        HotkeyDispatcher.shared.onHotkey = { [weak self] action in
            self?.onHotkey?(action)
        }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        InstallEventHandler(
            GetApplicationEventTarget(),
            carbonHotkeyHandler,
            1,
            &eventType,
            nil,
            &eventHandlerRef
        )

        let signature: OSType = 0x53544552 // 'STER'
        let bindings: [(SteerHotkeyAction, UInt32, UInt32)] = [
            (.togglePause, UInt32(kVK_Space), UInt32(optionKey)),
            (.recenterZero, UInt32(kVK_ANSI_Z), UInt32(optionKey)),
            (.toggleGame, UInt32(kVK_ANSI_G), UInt32(optionKey)),
            (.cycleMode, UInt32(kVK_ANSI_M), UInt32(optionKey)),
            (.toggleAirType, UInt32(kVK_ANSI_T), UInt32(optionKey)),
            (.toggleDrag, UInt32(kVK_ANSI_D), UInt32(optionKey))
        ]

        for (action, keyCode, modifiers) in bindings {
            var ref: EventHotKeyRef?
            let hkID = EventHotKeyID(signature: signature, id: action.rawValue)
            if RegisterEventHotKey(keyCode, modifiers, hkID, GetApplicationEventTarget(), 0, &ref) == noErr,
               let ref {
                hotKeyRefs.append(ref)
            }
        }
    }
}
