import SwiftUI
import AppKit
import SteerCore

struct MenuBarPopoverView: View {
    @EnvironmentObject private var controller: SteerController
    @EnvironmentObject private var uiState: SteerUIState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header + Master Toggle
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(controller.activeMode == .off ? Color.secondary.opacity(0.18) : Color.accentColor.opacity(0.2))
                        .frame(width: 34, height: 34)
                    Image(systemName: controller.activeMode.symbolName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(controller.activeMode == .off ? .secondary : Color.accentColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Steer")
                        .font(.headline)
                    Text(controller.activeMode.title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    controller.togglePause()
                } label: {
                    Label(
                        controller.activeMode == .off ? "Resume" : "Pause",
                        systemImage: controller.activeMode == .off ? "play.fill" : "pause.fill"
                    )
                    .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(controller.activeMode == .off ? .green : .orange)
                .controlSize(.small)
            }

            // Quick Telemetry & Hardware Status Strip
            HStack(spacing: 8) {
                devicePill(
                    label: "Max",
                    connected: controller.isAirPodsMaxConnected,
                    active: controller.isReceivingMotionPackets
                )
                devicePill(
                    label: "Pro",
                    connected: controller.isAirPodsProConnected,
                    active: controller.isReceivingMotionPackets && controller.isAirPodsProConnected
                )
                devicePill(
                    label: "Mouse",
                    connected: controller.isMagicMouseConnected,
                    active: !controller.activeTouchFingers.isEmpty
                )

                Spacer()

                if controller.isReceivingMotionPackets {
                    Text("\(Int(controller.sampleRateHz)) Hz")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.green)
                }
            }

            // Permissions nudge if Accessibility not yet granted
            if !controller.isAccessibilityGranted {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.yellow)
                    Text("Grant Accessibility to control cursor/keys")
                        .font(.caption2)
                    Spacer()
                    Button("Grant") {
                        controller.requestAccessibilityPermission()
                    }
                    .controlSize(.mini)
                    .buttonStyle(.bordered)
                }
                .padding(8)
                .background(.yellow.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            }

            // Calibrate Neutral + AirType Keyboard + Keep-Alive buttons
            HStack(spacing: 6) {
                Button {
                    controller.startNeutralCalibration()
                } label: {
                    Label("Calibrate", systemImage: "scope")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    controller.toggleAirType()
                } label: {
                    Label(controller.isAirTypeActive ? "AirType ON" : "AirType", systemImage: "keyboard")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(controller.isAirTypeActive ? .cyan : .indigo)
                .controlSize(.small)

                Button {
                    if controller.isKeepAliveActive && controller.isAirPodsAudioRouted {
                        controller.stopAirPodsKeepAlive()
                    } else {
                        controller.engageAirPodsKeepAlive(routeAudio: true)
                    }
                } label: {
                    Label(
                        controller.isKeepAliveActive && controller.isAirPodsAudioRouted ? "Awake" : "Keep On",
                        systemImage: controller.isKeepAliveActive && controller.isAirPodsAudioRouted ? "bolt.shield.fill" : "bolt.shield"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(controller.isKeepAliveActive && controller.isAirPodsAudioRouted ? .green : .orange)
                .controlSize(.small)
            }

            Divider()

            // Device Picker for Instant Mode Switching
            Picker("Device", selection: $uiState.menuDeviceTab) {
                Text("Max").tag(SteerDeviceKind.airPodsMax)
                Text("Pro").tag(SteerDeviceKind.airPodsPro)
                Text("Mouse").tag(SteerDeviceKind.magicMouse)
                Text("Hybrid").tag(SteerDeviceKind.hybrid)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            // Quick Mode Buttons
            ScrollView {
                VStack(spacing: 5) {
                    ForEach(SteerModeID.modes(for: uiState.menuDeviceTab)) { mode in
                        Button {
                            controller.activeMode = (controller.activeMode == mode) ? .off : mode
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: mode.symbolName)
                                    .frame(width: 18)
                                    .foregroundStyle(controller.activeMode == mode ? .white : .accentColor)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(mode.title)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(controller.activeMode == mode ? .white : .primary)
                                    Text(mode.summary)
                                        .font(.caption2)
                                        .lineLimit(1)
                                        .foregroundStyle(controller.activeMode == mode ? .white.opacity(0.85) : .secondary)
                                }
                                Spacer()
                                if controller.activeMode == mode {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.white)
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(controller.activeMode == mode ? Color.accentColor : Color.secondary.opacity(0.09))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 225)

            // Auto Game Mode quick status
            if !controller.settings.gameAppName.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "gamecontroller.fill")
                        .font(.caption)
                        .foregroundStyle(.purple)
                    Text("Auto Game: \(controller.settings.gameAppName)")
                        .font(.caption2)
                        .lineLimit(1)
                    Spacer()
                    Toggle("", isOn: $controller.settings.autoSwitchGameMode)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(.purple.opacity(0.1), in: RoundedRectangle(cornerRadius: 7))
            }

            Divider()

            // Hotkey Cheat Sheet
            Text("Hotkeys: ⌥Space Pause • ⌥Z Zero • ⌥D Drag • ⌥T AirType • ⌥G Game")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)

            // Footer Actions
            HStack {
                Button {
                    openWindow(id: "studio")
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    Label("Open Steer Studio", systemImage: "macwindow")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Spacer()

                Button {
                    controller.refreshDevicesAndApps()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .help("Rescan Bluetooth & Multi-Touch Devices")
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Quit") {
                    controller.shutdown()
                    NSApp.terminate(nil)
                }
                .buttonStyle(.borderless)
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(width: 330)
        .onAppear {
            uiState.menuDeviceTab = controller.selectedDeviceTab
            controller.refreshPermissions()
        }
    }

    private func devicePill(label: String, connected: Bool, active: Bool) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(active ? Color.green : (connected ? Color.blue : Color.gray.opacity(0.45)))
                .frame(width: 7, height: 7)
            Text(label)
                .font(.caption2.weight(.medium))
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Color.secondary.opacity(0.12), in: Capsule())
    }
}
