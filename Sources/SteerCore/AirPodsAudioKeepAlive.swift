import Foundation
import CoreAudio
import AVFoundation
import MediaPlayer

public enum AirPodsCrownPress: Sendable {
    case singlePress   // Play/Pause button on Digital Crown -> Single Click
    case doublePress   // Double-press Digital Crown (Next Track) -> Double Click
    case triplePress   // Triple-press Digital Crown (Prev Track) -> Swipe Up (Mission Control)
}

public final class AirPodsAudioKeepAlive {
    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var configObserver: NSObjectProtocol?
    private var defaultOutputListenerBlock: AudioObjectPropertyListenerBlock?
    private let listenerQueue = DispatchQueue(label: "com.chucklee.steer.coreaudio.listener")
    private var crownHooked = false

    public private(set) var isRunning: Bool = false
    public var onDefaultOutputChanged: ((String) -> Void)?
    public var onCrownButtonPress: ((AirPodsCrownPress) -> Void)?

    public init() {
        installDefaultOutputListener()
    }

    deinit {
        removeDefaultOutputListener()
        stop()
    }

    // MARK: - CoreAudio Route Listener (Catches Off-Head Speaker Switches Instantly!)

    private func installDefaultOutputListener() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            guard let self else { return }
            let name = self.currentDefaultOutputName()
            DispatchQueue.main.async {
                self.onDefaultOutputChanged?(name)
            }
        }
        defaultOutputListenerBlock = block
        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            listenerQueue,
            block
        )
    }

    private func removeDefaultOutputListener() {
        guard let block = defaultOutputListenerBlock else { return }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectRemovePropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            listenerQueue,
            block
        )
        defaultOutputListenerBlock = nil
    }

    // MARK: - CoreAudio Output Routing

    public func currentDefaultOutputName() -> String {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        )
        guard status == noErr, deviceID != 0 else { return "Unknown" }
        return audioDeviceName(deviceID) ?? "Unknown"
    }

    public func connectedAirPodsOutputName(preferMax: Bool = true) -> String? {
        let devices = listOutputAudioDevices()
        if preferMax {
            return devices.first { $0.1.localizedCaseInsensitiveContains("airpods max") }?.1
                ?? devices.first { $0.1.localizedCaseInsensitiveContains("airpods") }?.1
        } else {
            return devices.first { $0.1.localizedCaseInsensitiveContains("airpods pro") }?.1
                ?? devices.first { $0.1.localizedCaseInsensitiveContains("airpods") }?.1
        }
    }

    /// Switches BOTH macOS Default Output and System Output to AirPods Max (or Pro).
    @discardableResult
    public func routeDefaultOutputToAirPods(preferMax: Bool = true) -> String? {
        let devices = listOutputAudioDevices()
        let preferredMatch: (AudioDeviceID, String)?
        if preferMax {
            preferredMatch = devices.first { $0.1.localizedCaseInsensitiveContains("airpods max") }
                ?? devices.first { $0.1.localizedCaseInsensitiveContains("airpods") }
        } else {
            preferredMatch = devices.first { $0.1.localizedCaseInsensitiveContains("airpods pro") }
                ?? devices.first { $0.1.localizedCaseInsensitiveContains("airpods") }
        }

        guard let (targetID, targetName) = preferredMatch else {
            return nil
        }

        var deviceID = targetID
        let size = UInt32(MemoryLayout<AudioDeviceID>.size)

        var outAddr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let st1 = AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &outAddr,
            0,
            nil,
            size,
            &deviceID
        )

        var sysAddr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultSystemOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        _ = AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &sysAddr,
            0,
            nil,
            size,
            &deviceID
        )

        return st1 == noErr ? targetName : nil
    }

    private func listOutputAudioDevices() -> [(AudioDeviceID, String)] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &dataSize) == noErr,
              dataSize > 0 else {
            return []
        }

        let count = Int(dataSize) / MemoryLayout<AudioDeviceID>.size
        var ids = [AudioDeviceID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &dataSize, &ids) == noErr else {
            return []
        }

        return ids.compactMap { id in
            guard hasOutputChannels(id), let name = audioDeviceName(id) else { return nil }
            return (id, name)
        }
    }

    private func hasOutputChannels(_ deviceID: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(deviceID, &address, 0, nil, &dataSize) == noErr,
              dataSize > 0 else {
            return false
        }
        let rawPtr = UnsafeMutableRawPointer.allocate(byteCount: Int(dataSize), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { rawPtr.deallocate() }
        let bufferList = rawPtr.assumingMemoryBound(to: AudioBufferList.self)
        guard AudioObjectGetPropertyData(deviceID, &address, 0, nil, &dataSize, bufferList) == noErr else {
            return false
        }
        let buffers = UnsafeMutableAudioBufferListPointer(bufferList)
        return buffers.reduce(0) { $0 + Int($1.mNumberChannels) } > 0
    }

    private func audioDeviceName(_ deviceID: AudioDeviceID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var unmanagedName: Unmanaged<CFString>?
        var dataSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &dataSize, &unmanagedName)
        guard status == noErr, let cfStr = unmanagedName?.takeRetainedValue() else { return nil }
        return cfStr as String
    }

    // MARK: - Inaudible Silent Audio Keep-Alive Stream

    /// Keeps Bluetooth A2DP + CMHeadphoneMotionManager IMU awake continuously with a true-zero silent PCM buffer.
    public func restartOnCurrentOutput() {
        stop()
        start()
    }

    public func start() {
        guard !isRunning else { return }

        let newEngine = AVAudioEngine()
        let outputFormat = newEngine.outputNode.outputFormat(forBus: 0)
        let sampleRate = outputFormat.sampleRate > 0 ? outputFormat.sampleRate : 48_000
        let channels = max(outputFormat.channelCount, 2)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: channels) else {
            return
        }

        // Write an inaudible -96 dBFS non-zero dither signal (±0.000015) so macOS coreaudiod / bluetoothaudiod
        // does NOT treat the stream as digital silence and suspend the Bluetooth A2DP connection!
        var ditherPhase: Float = 1.0
        let node = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let amp: Float = 0.000015 // -96 dBFS: completely silent to human ears, keeps A2DP transport awake
            for buffer in abl {
                guard let ptr = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
                let sampleCount = Int(frameCount)
                for i in 0..<sampleCount {
                    ditherPhase = -ditherPhase
                    ptr[i] = ditherPhase * amp
                }
            }
            return noErr
        }

        newEngine.attach(node)
        newEngine.connect(node, to: newEngine.mainMixerNode, format: format)
        newEngine.mainMixerNode.outputVolume = 1.0

        do {
            try newEngine.start()
            engine = newEngine
            sourceNode = node
            isRunning = true

            configObserver = NotificationCenter.default.addObserver(
                forName: .AVAudioEngineConfigurationChange,
                object: newEngine,
                queue: .main
            ) { [weak self] _ in
                guard let self, self.isRunning else { return }
                self.restartOnCurrentOutput()
            }
        } catch {
            isRunning = false
        }
    }

    public func setCrownButtonCaptureEnabled(_ enabled: Bool) {
        let cc = MPRemoteCommandCenter.shared()
        if enabled {
            guard !crownHooked else { return }
            crownHooked = true

            // Register lightweight Now Playing metadata so macOS routes AirPods Max Digital Crown presses to Steer
            MPNowPlayingInfoCenter.default().nowPlayingInfo = [
                MPMediaItemPropertyTitle: "Steer Control Active",
                MPMediaItemPropertyArtist: "AirPods Max Crown → Click / 2× Click / Swipe Up",
                MPNowPlayingInfoPropertyPlaybackRate: 1.0
            ]
            MPNowPlayingInfoCenter.default().playbackState = .playing

            cc.togglePlayPauseCommand.isEnabled = true
            cc.playCommand.isEnabled = true
            cc.pauseCommand.isEnabled = true
            cc.nextTrackCommand.isEnabled = true
            cc.previousTrackCommand.isEnabled = true

            cc.togglePlayPauseCommand.addTarget { [weak self] _ in
                self?.onCrownButtonPress?(.singlePress)
                return .success
            }
            cc.playCommand.addTarget { [weak self] _ in
                self?.onCrownButtonPress?(.singlePress)
                return .success
            }
            cc.pauseCommand.addTarget { [weak self] _ in
                self?.onCrownButtonPress?(.singlePress)
                return .success
            }
            cc.nextTrackCommand.addTarget { [weak self] _ in
                self?.onCrownButtonPress?(.doublePress)
                return .success
            }
            cc.previousTrackCommand.addTarget { [weak self] _ in
                self?.onCrownButtonPress?(.triplePress)
                return .success
            }
        } else {
            guard crownHooked else { return }
            crownHooked = false
            cc.togglePlayPauseCommand.removeTarget(nil)
            cc.playCommand.removeTarget(nil)
            cc.pauseCommand.removeTarget(nil)
            cc.nextTrackCommand.removeTarget(nil)
            cc.previousTrackCommand.removeTarget(nil)
            cc.togglePlayPauseCommand.isEnabled = false
            cc.playCommand.isEnabled = false
            cc.pauseCommand.isEnabled = false
            cc.nextTrackCommand.isEnabled = false
            cc.previousTrackCommand.isEnabled = false
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            MPNowPlayingInfoCenter.default().playbackState = .stopped
        }
    }

    public func stop() {
        setCrownButtonCaptureEnabled(false)
        if let configObserver {
            NotificationCenter.default.removeObserver(configObserver)
            self.configObserver = nil
        }
        engine?.stop()
        engine = nil
        sourceNode = nil
        isRunning = false
    }
}
