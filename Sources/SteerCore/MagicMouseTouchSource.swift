import Foundation
import Darwin

// Exact C ABI layout of MultitouchSupport.framework's MTTouch struct on 64-bit macOS
private struct RawMTTouch {
    var frame: Int32
    var timestamp: Double
    var identifier: Int32
    var state: Int32
    var fingerID: Int32
    var handID: Int32
    var normX: Float
    var normY: Float
    var normVX: Float
    var normVY: Float
    var size: Float
    var zero1: Int32
    var angle: Float
    var majorAxis: Float
    var minorAxis: Float
    var absX: Float
    var absY: Float
    var absVX: Float
    var absVY: Float
    var zero2A: Int32
    var zero2B: Int32
    var unknownZ: Float
}

private typealias MTContactCallback = @convention(c) (
    UnsafeMutableRawPointer?, // MTDeviceRef
    UnsafeMutableRawPointer?, // MTTouch*
    Int32,                    // numFingers
    Double,                   // timestamp
    Int32                     // frame
) -> Int32

private typealias MTDeviceCreateListFn = @convention(c) () -> Unmanaged<CFArray>?
private typealias MTDeviceStartFn = @convention(c) (UnsafeMutableRawPointer, Int32) -> Void
private typealias MTDeviceStopFn = @convention(c) (UnsafeMutableRawPointer) -> Void
private typealias MTRegisterCallbackFn = @convention(c) (UnsafeMutableRawPointer, MTContactCallback) -> Void
private typealias MTUnregisterCallbackFn = @convention(c) (UnsafeMutableRawPointer, MTContactCallback) -> Void
private typealias MTDeviceIsBuiltInFn = @convention(c) (UnsafeMutableRawPointer) -> Bool
private typealias MTDeviceGetDeviceIDFn = @convention(c) (UnsafeMutableRawPointer, UnsafeMutablePointer<UInt64>) -> Int32

private final class MultitouchCallbackRegistry {
    static let shared = MultitouchCallbackRegistry()
    private let lock = NSLock()
    weak var activeSource: MagicMouseTouchSource?
    var builtInByDevice: [UInt64: Bool] = [:]

    func setBuiltIn(_ isBuiltIn: Bool, for deviceID: UInt64) {
        lock.lock()
        builtInByDevice[deviceID] = isBuiltIn
        lock.unlock()
    }

    func isBuiltIn(deviceID: UInt64) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return builtInByDevice[deviceID] ?? true
    }
}

private let globalMTContactCallback: MTContactCallback = { devicePtr, touchesPtr, numFingers, timestamp, _ in
    guard let source = MultitouchCallbackRegistry.shared.activeSource,
          let devicePtr else {
        return 0
    }

    var deviceID: UInt64 = 0
    if let getID = source.mtGetDeviceID {
        _ = getID(devicePtr, &deviceID)
    }
    let isBuiltIn = MultitouchCallbackRegistry.shared.isBuiltIn(deviceID: deviceID)

    if isBuiltIn && !source.allowBuiltInTrackpad {
        return 0
    }

    var fingers: [TouchFinger] = []
    if let touchesPtr, numFingers > 0 {
        let count = min(Int(numFingers), 16)
        let typed = touchesPtr.assumingMemoryBound(to: RawMTTouch.self)
        fingers.reserveCapacity(count)
        for i in 0..<count {
            let t = typed[i]
            // state 3/4/5 represent active contact on glass
            guard t.state >= 3 && t.state <= 5 else { continue }
            let x = Double(t.normX)
            let y = Double(t.normY)
            guard x.isFinite && y.isFinite else { continue }
            fingers.append(
                TouchFinger(
                    id: t.identifier,
                    x: min(max(x, 0.0), 1.0),
                    y: min(max(y, 0.0), 1.0),
                    vx: Double(t.normVX.isFinite ? t.normVX : 0),
                    vy: Double(t.normVY.isFinite ? t.normVY : 0),
                    size: Double(t.size.isFinite ? t.size : 0),
                    angle: Double(t.angle.isFinite ? t.angle : 0),
                    state: t.state
                )
            )
        }
    }

    let frame = TouchFrame(
        timestamp: timestamp,
        deviceID: deviceID,
        isBuiltIn: isBuiltIn,
        fingers: fingers
    )
    source.onFrame?(frame)
    return 0
}

public final class MagicMouseTouchSource {
    private var libHandle: UnsafeMutableRawPointer?
    private var mtCreateList: MTDeviceCreateListFn?
    private var mtStart: MTDeviceStartFn?
    private var mtStop: MTDeviceStopFn?
    private var mtRegister: MTRegisterCallbackFn?
    private var mtUnregister: MTUnregisterCallbackFn?
    private var mtIsBuiltIn: MTDeviceIsBuiltInFn?
    fileprivate var mtGetDeviceID: MTDeviceGetDeviceIDFn?

    private var activeDevices: [UnsafeMutableRawPointer] = []

    public var allowBuiltInTrackpad: Bool = false
    public var onFrame: ((TouchFrame) -> Void)?
    public private(set) var externalDeviceCount: Int = 0
    public private(set) var totalDeviceCount: Int = 0
    public private(set) var isFrameworkLoaded: Bool = false

    public init() {
        loadFramework()
    }

    deinit {
        stop()
        if let libHandle {
            dlclose(libHandle)
        }
    }

    private func loadFramework() {
        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        guard let handle = dlopen(path, RTLD_LAZY) else {
            isFrameworkLoaded = false
            return
        }
        libHandle = handle
        mtCreateList = loadSym(handle, "MTDeviceCreateList", MTDeviceCreateListFn.self)
        mtStart = loadSym(handle, "MTDeviceStart", MTDeviceStartFn.self)
        mtStop = loadSym(handle, "MTDeviceStop", MTDeviceStopFn.self)
        mtRegister = loadSym(handle, "MTRegisterContactFrameCallback", MTRegisterCallbackFn.self)
        mtUnregister = loadSym(handle, "MTUnregisterContactFrameCallback", MTUnregisterCallbackFn.self)
        mtIsBuiltIn = loadSym(handle, "MTDeviceIsBuiltIn", MTDeviceIsBuiltInFn.self)
        mtGetDeviceID = loadSym(handle, "MTDeviceGetDeviceID", MTDeviceGetDeviceIDFn.self)
        isFrameworkLoaded = (mtCreateList != nil && mtStart != nil && mtRegister != nil)
    }

    private func loadSym<T>(_ handle: UnsafeMutableRawPointer, _ name: String, _ type: T.Type) -> T? {
        guard let sym = dlsym(handle, name) else { return nil }
        return unsafeBitCast(sym, to: T.self)
    }

    public func refreshAndStart() {
        stop()
        guard isFrameworkLoaded,
              let mtCreateList,
              let mtStart,
              let mtRegister else { return }

        MultitouchCallbackRegistry.shared.activeSource = self

        guard let cfArray = mtCreateList()?.takeRetainedValue() else {
            externalDeviceCount = 0
            totalDeviceCount = 0
            return
        }

        let count = CFArrayGetCount(cfArray)
        totalDeviceCount = count
        var externalCount = 0

        for idx in 0..<count {
            guard let rawPtr = CFArrayGetValueAtIndex(cfArray, idx) else { continue }
            let devPtr = UnsafeMutableRawPointer(mutating: rawPtr)
            let isBuiltIn = mtIsBuiltIn?(devPtr) ?? true
            var devID: UInt64 = UInt64(idx)
            _ = mtGetDeviceID?(devPtr, &devID)
            MultitouchCallbackRegistry.shared.setBuiltIn(isBuiltIn, for: devID)

            if !isBuiltIn {
                externalCount += 1
            }

            // Register callback on all devices; callback filters built-in unless test toggle enabled
            mtRegister(devPtr, globalMTContactCallback)
            mtStart(devPtr, 0)
            activeDevices.append(devPtr)
        }
        externalDeviceCount = externalCount
    }

    public func stop() {
        for devPtr in activeDevices {
            mtUnregister?(devPtr, globalMTContactCallback)
            mtStop?(devPtr)
        }
        activeDevices.removeAll()
    }
}
