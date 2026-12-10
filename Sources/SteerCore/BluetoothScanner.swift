import Foundation
import IOBluetooth

public final class BluetoothScanner: @unchecked Sendable {
    public init() {}

    public func scanPairedDevices() -> [BluetoothDeviceInfo] {
        guard let paired = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] else {
            return []
        }

        let devices: [BluetoothDeviceInfo] = paired.map { device in
            let name = device.name ?? "Unknown Bluetooth Device"
            let address = device.addressString ?? UUID().uuidString
            let connected = device.isConnected()
            let rssiVal: Int? = connected ? Int(device.rawRSSI()) : nil
            let kind = classifyDevice(name: name)
            let hint: String
            switch kind {
            case .airPodsMax: hint = "6-DoF Headphone IMU"
            case .airPodsPro: hint = "6-DoF Earbud / Beats Spatial IMU"
            case .magicMouse: hint = "Capacitive Multi-Touch Surface"
            case .hybrid, .none: hint = "Bluetooth Peripheral"
            }

            return BluetoothDeviceInfo(
                id: address,
                name: name,
                isConnected: connected,
                rssi: (rssiVal == 127 || rssiVal == 0) ? nil : rssiVal,
                deviceKind: kind,
                productHint: hint
            )
        }

        // Put Steer-supported devices first, connected ones at the top
        return devices.sorted { lhs, rhs in
            let lhsSupported = lhs.deviceKind != nil
            let rhsSupported = rhs.deviceKind != nil
            if lhsSupported != rhsSupported { return lhsSupported }
            if lhs.isConnected != rhs.isConnected { return lhs.isConnected }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    /// Actively opens a Bluetooth connection to paired AirPods Max (or Pro) even when off-head.
    @discardableResult
    public func connectAirPods(preferMax: Bool = true) -> (success: Bool, deviceName: String?) {
        guard let paired = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] else {
            return (false, nil)
        }

        let target: IOBluetoothDevice?
        if preferMax {
            target = paired.first { ($0.name ?? "").lowercased().contains("airpods max") }
                ?? paired.first { ($0.name ?? "").lowercased().contains("airpods") }
        } else {
            target = paired.first { ($0.name ?? "").lowercased().contains("airpods pro") }
                ?? paired.first { ($0.name ?? "").lowercased().contains("airpods") }
        }

        guard let device = target else { return (false, nil) }
        let name = device.name ?? "AirPods"
        if device.isConnected() {
            return (true, name)
        }

        // Open Bluetooth ACL connection with 5s page timeout
        let result = device.openConnection(nil, withPageTimeout: 5000, authenticationRequired: false)
        return (result == kIOReturnSuccess || device.isConnected(), name)
    }

    /// Actively opens a Bluetooth connection to a specific device kind (AirPods Max, AirPods Pro, or Magic Mouse).
    @discardableResult
    public func connectDevice(kind: SteerDeviceKind) -> (success: Bool, deviceName: String?) {
        guard let paired = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] else {
            return (false, nil)
        }
        let target: IOBluetoothDevice?
        switch kind {
        case .airPodsMax, .hybrid:
            target = paired.first { ($0.name ?? "").lowercased().contains("airpods max") }
        case .airPodsPro:
            target = paired.first { ($0.name ?? "").lowercased().contains("airpods pro") }
        case .magicMouse:
            target = paired.first { ($0.name ?? "").lowercased().contains("magic mouse") }
        }
        guard let device = target else { return (false, nil) }
        let name = device.name ?? kind.rawValue
        if device.isConnected() { return (true, name) }
        let result = device.openConnection(nil, withPageTimeout: 5000, authenticationRequired: false)
        return (result == kIOReturnSuccess || device.isConnected(), name)
    }

    private func classifyDevice(name: String) -> SteerDeviceKind? {
        let lower = name.lowercased()
        if lower.contains("airpods max") || lower.contains("beats studio pro") {
            return .airPodsMax
        }
        if lower.contains("airpods pro") || lower.contains("airpods")
            || lower.contains("beats fit pro") || lower.contains("powerbeats pro 2") {
            return .airPodsPro
        }
        if lower.contains("magic mouse") {
            return .magicMouse
        }
        return nil
    }
}
