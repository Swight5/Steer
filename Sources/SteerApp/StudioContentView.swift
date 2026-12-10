import SwiftUI
import SteerCore

enum StudioSection: String, CaseIterable, Identifiable {
    case device3D = "3D AirPods Max"
    case deck = "Control Deck"
    case probe = "Hardware Probe"
    case catalog = "215+ Utilities"
    case tuning = "Tuning & Setup"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .device3D: return "cube.transparent"
        case .deck: return "steeringwheel"
        case .probe: return "waveform.path.ecg"
        case .catalog: return "sparkles.rectangle.stack"
        case .tuning: return "slider.horizontal.3"
        }
    }
}

struct StudioContentView: View {
    @EnvironmentObject private var controller: SteerController
    @EnvironmentObject private var uiState: SteerUIState

    var body: some View {
        NavigationSplitView {
            List(StudioSection.allCases, selection: $uiState.section) { item in
                Label(item.rawValue, systemImage: item.symbol)
                    .tag(item)
            }
            .navigationSplitViewColumnWidth(min: 175, ideal: 195)
            .safeAreaInset(edge: .bottom) {
                sidebarFooter
            }
        } detail: {
            ZStack(alignment: .bottom) {
                Group {
                    switch uiState.section {
                    case .device3D: AirPodsMax3DLabView()
                    case .deck: controlDeckView
                    case .probe: hardwareProbeView
                    case .catalog: catalogExplorerView
                    case .tuning: tuningView
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if let toast = controller.bannerToast {
                    HStack(spacing: 8) {
                        Image(systemName: "bolt.circle.fill")
                            .foregroundStyle(.yellow)
                        Text(toast)
                            .font(.callout.weight(.medium))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.ultraThickMaterial, in: Capsule())
                    .shadow(radius: 6)
                    .padding(.bottom, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeInOut(duration: 0.2), value: controller.bannerToast)
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    // 1-Click Mode Switcher right in the top bar (visible on every screen!)
                    Menu {
                        Button("⏸️ Off (Paused)") { controller.activeMode = .off }
                        Divider()
                        Section("🎧 AirPods Max") {
                            ForEach(SteerModeID.modes(for: .airPodsMax)) { mode in
                                Button {
                                    controller.activeMode = mode
                                } label: {
                                    Label(mode.title, systemImage: controller.activeMode == mode ? "checkmark.circle.fill" : mode.symbolName)
                                }
                            }
                        }
                        Section("🎧 AirPods Pro") {
                            ForEach(SteerModeID.modes(for: .airPodsPro)) { mode in
                                Button {
                                    controller.activeMode = mode
                                } label: {
                                    Label(mode.title, systemImage: controller.activeMode == mode ? "checkmark.circle.fill" : mode.symbolName)
                                }
                            }
                        }
                        Section("🖱️ Magic Mouse & Hybrid") {
                            ForEach(SteerModeID.modes(for: .magicMouse) + SteerModeID.modes(for: .hybrid)) { mode in
                                Button {
                                    controller.activeMode = mode
                                } label: {
                                    Label(mode.title, systemImage: controller.activeMode == mode ? "checkmark.circle.fill" : mode.symbolName)
                                }
                            }
                        }
                    } label: {
                        Label("Mode: \(controller.activeMode.shortTitle)", systemImage: controller.activeMode.symbolName)
                    }
                    .help("Switch active Steer control mode from anywhere")

                    // 1-Click Connect Device Menu right in the top bar!
                    Menu {
                        Button {
                            controller.connectDevice(.airPodsMax)
                        } label: {
                            Label("Connect & Lock AirPods Max", systemImage: "airpodsmax")
                        }
                        Button {
                            controller.connectDevice(.airPodsPro)
                        } label: {
                            Label("Connect & Lock AirPods Pro", systemImage: "airpodspro")
                        }
                        Button {
                            controller.connectDevice(.magicMouse)
                        } label: {
                            Label("Connect Chuck's Magic Mouse", systemImage: "magicmouse")
                        }
                        Divider()
                        Button {
                            controller.refreshDevicesAndApps()
                            controller.showToast("Rescanned Bluetooth & Audio devices")
                        } label: {
                            Label("Rescan All Devices", systemImage: "arrow.clockwise")
                        }
                        Button {
                            controller.openBluetoothSettings()
                        } label: {
                            Label("Open macOS Bluetooth Settings...", systemImage: "gear")
                        }
                    } label: {
                        Label("Connect Device", systemImage: "antenna.radiowaves.left.and.right")
                    }
                    .help("Connect and lock AirPods Max, AirPods Pro, or Magic Mouse")

                    Button {
                        controller.recenterWheel()
                    } label: {
                        Label("Zero Wheel", systemImage: "scope")
                    }
                    .help("Zero / Recenter wheel orientation (⌥Z)")

                    Button {
                        controller.togglePause()
                    } label: {
                        Label(
                            controller.activeMode == .off ? "Resume" : "Pause",
                            systemImage: controller.activeMode == .off ? "play.fill" : "pause.fill"
                        )
                    }
                    .tint(controller.activeMode == .off ? .green : .orange)
                    .help("Toggle control on/off (⌥Space)")
                }
            }
        }
    }

    // MARK: - Sidebar Status Footer

    private var sidebarFooter: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
            HStack {
                Circle()
                    .fill(controller.activeMode == .off ? Color.secondary : Color.green)
                    .frame(width: 8, height: 8)
                Text(controller.activeMode.shortTitle)
                    .font(.caption.weight(.semibold))
                Spacer()
                if controller.isReceivingMotionPackets {
                    Text("\(Int(controller.sampleRateHz))Hz")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.green)
                }
            }
            Text("Menu Bar icon stays active everywhere")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(12)
    }

    // MARK: - 1. Control Deck Tab

    private var controlDeckView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Permission Warning Banner
                if !controller.isAccessibilityGranted || controller.motionAuthState == .denied {
                    permissionBanner
                }

                // Connected Bluetooth Devices Strip
                bluetoothStrip

                // Live Visualizers Side-by-Side
                HStack(spacing: 14) {
                    SteeringWheelGaugeView(
                        steeringNormalized: controller.telemetry.steeringNormalized,
                        rollDegrees: controller.telemetry.relativeRollDegrees,
                        pitchDegrees: controller.telemetry.relativePitchDegrees,
                        forwardImpulseG: controller.telemetry.forwardImpulseG,
                        pushThreshold: controller.settings.clickPushThresholdG,
                        pullThreshold: controller.settings.clickPullThresholdG,
                        lastGestureLabel: controller.telemetry.lastGestureLabel,
                        isReceivingMotion: controller.isReceivingMotionPackets
                    )

                    MagicMouseTouchPadView(
                        fingers: controller.activeTouchFingers,
                        externalCount: controller.externalMultitouchCount,
                        isFrameworkLoaded: controller.isMultitouchLoaded
                    )
                    .frame(width: 280)
                }

                // Game Mode Auto-Switch Bar
                gameAutoSwitchCard

                // Mode Picker by Device
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Live Control Modes")
                            .font(.title3.weight(.semibold))
                        Spacer()
                        Picker("Device", selection: $controller.selectedDeviceTab) {
                            ForEach(SteerDeviceKind.allCases) { kind in
                                Label(kind.rawValue, systemImage: kind.symbolName).tag(kind)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(maxWidth: 460)
                    }

                    Text(controller.selectedDeviceTab.hardwareNote)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 235), spacing: 12)], spacing: 12) {
                        ForEach(SteerModeID.modes(for: controller.selectedDeviceTab)) { mode in
                            modeCard(mode)
                        }
                    }
                }
            }
            .padding(20)
        }
    }

    private var permissionBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "hand.raised.fill")
                .font(.title2)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 3) {
                Text("Permissions Needed for Full Control")
                    .font(.subheadline.weight(.semibold))
                Text("Grant Accessibility so Steer can move your cursor, click, and steer games. Grant Motion & Fitness to stream AirPods sensors.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if !controller.isAccessibilityGranted {
                Button("Grant Accessibility") {
                    controller.requestAccessibilityPermission()
                }
                .buttonStyle(.borderedProminent)
            }
            if controller.motionAuthState == .denied {
                Button("Motion Settings") {
                    controller.openMotionSettings()
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(12)
        .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    private var bluetoothStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Your Bluetooth Controllers")
                    .font(.headline)
                Spacer()
                Button {
                    controller.refreshDevicesAndApps()
                } label: {
                    Label("Rescan", systemImage: "arrow.clockwise")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            HStack(spacing: 10) {
                deviceStatusCard(
                    title: "AirPods Max",
                    subtitle: controller.isAirPodsMaxConnected ? (controller.isReceivingMotionPackets ? "Streaming \(Int(controller.sampleRateHz)) Hz" : "Connected — take out of Smart Case") : "Not Connected",
                    symbol: "airpodsmax",
                    connected: controller.isAirPodsMaxConnected,
                    active: controller.isReceivingMotionPackets && controller.isAirPodsMaxConnected
                )
                deviceStatusCard(
                    title: "AirPods Pro",
                    subtitle: controller.isAirPodsProConnected ? "Connected (6-DoF IMU)" : "Paired (Offline)",
                    symbol: "airpodspro",
                    connected: controller.isAirPodsProConnected,
                    active: controller.isReceivingMotionPackets && controller.isAirPodsProConnected
                )
                deviceStatusCard(
                    title: "Chuck's Magic Mouse",
                    subtitle: controller.isMagicMouseConnected ? "Multi-Touch Glass Live" : "Paired (Turn on for Mid-Air Pad)",
                    symbol: "magicmouse",
                    connected: controller.isMagicMouseConnected,
                    active: !controller.activeTouchFingers.isEmpty
                )
            }
        }
    }

    private func deviceStatusCard(title: String, subtitle: String, symbol: String, connected: Bool, active: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(active ? .green : (connected ? .blue : .secondary))
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    Circle()
                        .fill(active ? Color.green : (connected ? Color.blue : Color.gray.opacity(0.4)))
                        .frame(width: 7, height: 7)
                }
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(active ? Color.green.opacity(0.45) : Color.secondary.opacity(0.15)))
    }

    private var gameAutoSwitchCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Game Mode Auto-Switch (Click into Game → Steering Wheel)", systemImage: "gamecontroller.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.purple)
                Spacer()
                Toggle("Auto-Switch", isOn: $controller.settings.autoSwitchGameMode)
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            HStack(spacing: 12) {
                Picker("Target Game App", selection: Binding(
                    get: { controller.settings.gameAppBundleID },
                    set: { newID in
                        if let app = controller.runningApps.first(where: { $0.id == newID }) {
                            controller.setGameApp(app)
                        } else {
                            controller.setGameApp(nil)
                        }
                    }
                )) {
                    Text("None Selected").tag("")
                    ForEach(controller.runningApps) { app in
                        Text(app.name).tag(app.id)
                    }
                }
                .frame(maxWidth: 240)

                Picker("Steering Keys", selection: $controller.settings.gameKeyScheme) {
                    ForEach(GameSteeringKeyScheme.allCases) { scheme in
                        Text(scheme.rawValue).tag(scheme)
                    }
                }
                .frame(maxWidth: 210)

                Picker("Feel", selection: $controller.settings.gameSteeringStyle) {
                    ForEach(GameSteeringStyle.allCases) { style in
                        Text(style.rawValue).tag(style)
                    }
                }
                .frame(maxWidth: 190)

                Spacer()
            }
        }
        .padding(13)
        .background(.purple.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.purple.opacity(0.22)))
    }

    private func modeCard(_ mode: SteerModeID) -> some View {
        let isActive = controller.activeMode == mode
        return Button {
            controller.activeMode = isActive ? .off : mode
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: mode.symbolName)
                        .font(.title3)
                        .foregroundStyle(isActive ? .white : .accentColor)
                    Spacer()
                    Text(isActive ? "ACTIVE" : "SELECT")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(isActive ? Color.white.opacity(0.25) : Color.secondary.opacity(0.14), in: Capsule())
                        .foregroundStyle(isActive ? .white : .secondary)
                }
                Text(mode.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isActive ? .white : .primary)
                Text(mode.summary)
                    .font(.caption)
                    .foregroundStyle(isActive ? .white.opacity(0.88) : .secondary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isActive ? Color.accentColor : Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isActive ? Color.accentColor : Color.secondary.opacity(0.16))
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 2. Hardware Probe & Calibration Tab

    private var hardwareProbeView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Live Hardware Probe & Axis Calibration")
                            .font(.title2.weight(.bold))
                        Text("Inspect live AirPods Max / Pro CoreMotion sensors & Magic Mouse multi-touch contacts directly.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Restart Sensor Stream") {
                        controller.restartMotionStream()
                    }
                    .buttonStyle(.bordered)
                    Button("Zero Wheel (⌥Z)") {
                        controller.recenterWheel()
                    }
                    .buttonStyle(.borderedProminent)
                }

                // AirPods Max Handheld Checklist
                VStack(alignment: .leading, spacing: 6) {
                    Label("AirPods Max Handheld Streaming Checklist", systemImage: "checklist")
                        .font(.subheadline.weight(.semibold))
                    Text("1. Take AirPods Max OUT of the Smart Case (Smart Case magnets trigger low-power sleep).")
                        .font(.caption)
                    Text("2. Confirm AirPods Max are selected as active audio output in macOS Control Center.")
                        .font(.caption)
                    Text("3. If Hz drops to 0 when held in hands off your head, open System Settings → Bluetooth → AirPods Max → turn OFF 'Automatic Head Detection'.")
                        .font(.caption)
                }
                .padding(12)
                .background(.blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))

                // Raw Sensor Telemetry Grid
                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("CoreMotion Raw Stream")
                            .font(.headline)
                        metricRow("Available", controller.isHeadphoneMotionAvailable ? "Yes" : "No")
                        metricRow("Authorization", controller.motionAuthState.rawValue)
                        metricRow("Sample Rate", String(format: "%.0f Hz", controller.sampleRateHz))
                        metricRow("Sensor Location", controller.latestSample?.sensorLocation ?? "None")
                        Divider()
                        metricRow("Rel Roll", String(format: "%+.1f°", controller.telemetry.relativeRollDegrees))
                        metricRow("Rel Pitch", String(format: "%+.1f°", controller.telemetry.relativePitchDegrees))
                        metricRow("Rel Yaw", String(format: "%+.1f°", controller.telemetry.relativeYawDegrees))
                        metricRow("Earcup Tilt from Upright", String(format: "%.1f°", controller.telemetry.earcupTiltFromUprightDeg))
                        metricRow("Gyro Bias Removed", String(format: "%.4f rad/s", controller.telemetry.gyroBiasMagnitudeRadPerSec))
                        metricRow("Packet Dropouts / Recoveries", "\(controller.packetDropoutCount) / \(controller.streamRecoveryCount)")
                        metricRow("Bluetooth RSSI", controller.airPodsMaxRSSI.map { "\($0) dBm" } ?? "N/A")
                        Divider()
                        if let s = controller.latestSample {
                            metricRow("UserAccel X/Y/Z", String(format: "%+.2f / %+.2f / %+.2f G", s.userAcceleration.x, s.userAcceleration.y, s.userAcceleration.z))
                            metricRow("Gyro X/Y/Z", String(format: "%+.2f / %+.2f / %+.2f r/s", s.rotationRate.x, s.rotationRate.y, s.rotationRate.z))
                            metricRow("Gravity X/Y/Z", String(format: "%+.2f / %+.2f / %+.2f G", s.gravity.x, s.gravity.y, s.gravity.z))
                        } else {
                            Text("Waiting for first motion packet from AirPods...")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Grip Axis Calibration")
                            .font(.headline)
                        Text("If holding the AirPods Max in your preferred wheel grip flips an axis, toggle it live here:")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Toggle("Use Yaw instead of Roll for Steering", isOn: $controller.settings.swapRollAndYawForSteering)
                        Toggle("Invert Steering Left / Right", isOn: $controller.settings.invertSteeringAxis)
                        Toggle("Invert Cursor Horizontal (X)", isOn: $controller.settings.invertHorizontalAxis)
                        Toggle("Invert Cursor Vertical (Y)", isOn: $controller.settings.invertVerticalAxis)
                        Toggle("Invert Push / Pull Click Direction", isOn: $controller.settings.invertImpulseSign)

                        Picker("Click Impulse Axis", selection: $controller.settings.impulseAxis) {
                            ForEach(ImpulseAxisChoice.allCases) { axis in
                                Text(axis.rawValue).tag(axis)
                            }
                        }

                        Divider()
                        Text("Quick Dry-Run Simulator")
                            .font(.subheadline.weight(.semibold))
                        HStack(spacing: 8) {
                            Button("Turn Left") { controller.simulateGestureTest(rollDeg: -30, forwardG: 0) }
                            Button("Center") { controller.simulateGestureTest(rollDeg: 0, forwardG: 0) }
                            Button("Turn Right") { controller.simulateGestureTest(rollDeg: 30, forwardG: 0) }
                        }
                        .controlSize(.small)
                        HStack(spacing: 8) {
                            Button("Sim Push (Click)") { controller.simulateGestureTest(rollDeg: 0, forwardG: 0.65) }
                            Button("Sim Pull (2x Click)") { controller.simulateGestureTest(rollDeg: 0, forwardG: -0.65) }
                        }
                        .controlSize(.small)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                }

                // Paired Bluetooth Devices Table
                VStack(alignment: .leading, spacing: 8) {
                    Text("Paired Bluetooth Devices Found on This Mac")
                        .font(.headline)
                    ForEach(controller.bluetoothDevices) { dev in
                        HStack {
                            Image(systemName: dev.deviceKind?.symbolName ?? "dot.radiowaves.left.and.right")
                                .frame(width: 22)
                                .foregroundStyle(dev.isConnected ? .green : .secondary)
                            Text(dev.name)
                                .font(.subheadline.weight(.medium))
                            Text("(\(dev.productHint))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            if let rssi = dev.rssi {
                                Text("RSSI \(rssi) dBm")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            Text(dev.isConnected ? "Connected" : "Offline")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(dev.isConnected ? .green : .secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }
                .padding(14)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            }
            .padding(20)
        }
    }

    private func metricRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption.monospacedDigit().weight(.medium))
        }
    }

    // MARK: - 3. 165+ Utilities Catalog Explorer Tab

    private var catalogExplorerView: some View {
        let items = UtilityCatalog.ideas(for: uiState.catalogFilterDevice).filter { idea in
            uiState.catalogSearch.isEmpty ||
            idea.title.localizedCaseInsensitiveContains(uiState.catalogSearch) ||
            idea.description.localizedCaseInsensitiveContains(uiState.catalogSearch) ||
            idea.category.localizedCaseInsensitiveContains(uiState.catalogSearch)
        }

        return VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Creative Utility Catalog (215 Ideas • Full Apple Ecosystem)")
                        .font(.title2.weight(.bold))
                    Text("Click any LIVE badge to activate immediately — covers AirPods, Magic Mouse, iPhone, iPad, Watch, Trackpad, Siri Remote & Camera.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                TextField("Search utilities...", text: $uiState.catalogSearch)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 220)
            }
            .padding([.top, .horizontal], 20)

            Picker("Device", selection: $uiState.catalogFilterDevice) {
                Text("AirPods Max (55)").tag(SteerDeviceKind.airPodsMax)
                Text("AirPods Pro / 3 / 4 (55)").tag(SteerDeviceKind.airPodsPro)
                Text("Magic Mouse (55)").tag(SteerDeviceKind.magicMouse)
                Text("Apple Ecosystem (50)").tag(SteerDeviceKind.hybrid)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)

            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 10)], spacing: 10) {
                    ForEach(items) { idea in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("#\(idea.number) • \(idea.category)")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                if let live = idea.liveMode {
                                    Button {
                                        controller.activeMode = live
                                        uiState.section = .deck
                                    } label: {
                                        Text(controller.activeMode == live ? "ACTIVE" : "LAUNCH LIVE")
                                            .font(.caption2.weight(.bold))
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(controller.activeMode == live ? .green : .accentColor)
                                    .controlSize(.mini)
                                } else {
                                    Text("BLUEPRINT")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Text(idea.title)
                                .font(.subheadline.weight(.semibold))
                            Text(idea.description)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(11)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(idea.liveMode != nil ? Color.accentColor.opacity(0.35) : Color.secondary.opacity(0.14)))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
    }

    // MARK: - 4. Tuning & Setup Tab

    private var tuningView: some View {
        Form {
            Section("Cursor Tracking, Calibration & Feel") {
                Picker("Tracking Style", selection: $controller.settings.cursorStyle) {
                    ForEach(CursorControlStyle.allCases) { style in
                        Text(style.rawValue).tag(style)
                    }
                }
                sliderRow("Overall Sensitivity", value: $controller.settings.cursorSensitivity, range: 0.4...3.0, format: "%.2fx")
                sliderRow("Relative Pose Width (±deg = Full Screen)", value: $controller.settings.poseHorizontalRangeDegrees, range: 8...35, format: "±%.0f°")
                sliderRow("Relative Pose Height (±deg = Full Screen)", value: $controller.settings.poseVerticalRangeDegrees, range: 6...25, format: "±%.0f°")
                sliderRow("Air-Mouse Dynamic Acceleration", value: $controller.settings.pointerAcceleration, range: 0.0...3.0, format: "%.2fx")
                sliderRow("One-Euro Stability (Lower = Steadier Still)", value: $controller.settings.oneEuroMinCutoff, range: 0.4...3.5, format: "%.2f Hz")
                sliderRow("One-Euro Responsiveness (Higher = Snappier)", value: $controller.settings.oneEuroBeta, range: 0.02...0.30, format: "%.3f")
                sliderRow("Mouse / Trackpad Yield Window", value: $controller.settings.mouseHandoffYieldSeconds, range: 0.03...0.25, format: "%.2f s")
                sliderRow("Tilt Joystick Center Deadzone", value: $controller.settings.cursorDeadzoneDegrees, range: 0.5...12, format: "%.1f°")
                HStack {
                    Button("Calibrate Neutral Pose (⌥Z)") { controller.startNeutralCalibration() }
                    Button("2-Step Case / Tilt-Up Calibration") { controller.startGuidedCaseCalibration() }
                }
            }

            Section("Click, Double-Click, Smooth Scroll & Window Swipe") {
                Toggle("Enable Clicks, Double-Clicks & Window Swipes", isOn: $controller.settings.enableClicksAndTyping)
                Picker("Click Ease Preset", selection: $controller.settings.clickSensitivityPreset) {
                    ForEach(ClickSensitivityPreset.allCases) { preset in
                        Text(preset.rawValue).tag(preset)
                    }
                }
                .onChange(of: controller.settings.clickSensitivityPreset) { _, newPreset in
                    controller.settings.clickPushThresholdG = newPreset.pushG
                    controller.settings.clickPullThresholdG = newPreset.pullG
                }
                Toggle("Nod Forward = Click • Nod Backward = Double Click", isOn: $controller.settings.enableNodClick)
                Toggle("Sudden Upward Head Surge → Swipe Up (Mission Control)", isOn: $controller.settings.enableSwipeUpGesture)
                sliderRow("Upward Surge Sensitivity (Lower = Easier)", value: $controller.settings.surgeUpThresholdG, range: 0.20...0.70, format: "%.2f G")
                Toggle("Sudden Left / Right Snap-Flick → Swipe Windows / Spaces", isOn: $controller.settings.enableSnapWindowSwipe)
                Toggle("Invert Left / Right Window Swipe Direction", isOn: $controller.settings.invertSwipeDirection)
                sliderRow("Snap-Flick Speed Threshold", value: $controller.settings.snapSwipeRateRadPerSec, range: 2.0...5.0, format: "%.1f r/s")
                Toggle("AirPods Max Digital Crown → 1× Click / 2× Double Click / 3× Toggle Hands-Free Scroll", isOn: $controller.settings.enableCrownButtonControl)
                Toggle("Hands-Free Screen-Edge Auto-Scroll (Top / Bottom 7% Edge)", isOn: $controller.settings.enableEdgeAutoScroll)
                Toggle("Hands-Free Ear-Tilt Smooth Scroll (Gentle ±14° Side Tilt)", isOn: $controller.settings.enableEarTiltScroll)
                Toggle("Hands-Free Nod-and-Hold Drag (Dip Chin 0.38s → Drag, Nod → Drop)", isOn: $controller.settings.enableNodHoldDrag)
                if controller.settings.enableNodHoldDrag {
                    sliderRow("Drag Hold Time", value: $controller.settings.nodHoldDragSeconds, range: 0.25...0.80, format: "%.2f s")
                }
                Toggle("AirType iPhone-Style Auto-Correct on Space", isOn: $controller.settings.airTypeAutoCorrectOnSpace)
                Toggle("Optional Auto-Dwell Click (Pause Cursor Steadily to Click — Zero Nod)", isOn: $controller.settings.enableDwellClick)
                if controller.settings.enableDwellClick {
                    sliderRow("Dwell Pause Time", value: $controller.settings.dwellClickSeconds, range: 0.40...1.50, format: "%.2f s")
                }
                Picker("Long-Hold Button for Head Scroll & Window Swipe", selection: $controller.settings.scrollHoldKey) {
                    ForEach(ScrollHoldKeyChoice.allCases) { key in
                        Text(key.rawValue).tag(key)
                    }
                }
                Picker("Horizontal Swipe Action (While Held or Ear-Tilt)", selection: $controller.settings.windowSwipeStyle) {
                    ForEach(WindowSwipeActionChoice.allCases) { style in
                        Text(style.rawValue).tag(style)
                    }
                }
                sliderRow("Head Smooth Scroll Speed", value: $controller.settings.scrollSpeedMultiplier, range: 0.4...3.0, format: "%.2fx")
                Toggle("Hands-Free Ear-Tilt Window/Space Swipe (±20° Roll)", isOn: $controller.settings.enableHandsFreeEarTiltSwipe)
                sliderRow("Forward Push Threshold", value: $controller.settings.clickPushThresholdG, range: 0.16...0.90, format: "%.2f G")
                sliderRow("Back Pull Threshold", value: $controller.settings.clickPullThresholdG, range: 0.16...0.90, format: "%.2f G")
                sliderRow("Rebound Cooldown", value: $controller.settings.clickCooldownSeconds, range: 0.20...0.80, format: "%.2f s")
                sliderRow("Cursor Freeze During Click", value: $controller.settings.clickFreezeCursorSeconds, range: 0.05...0.35, format: "%.2f s")
            }

            Section("Steering Wheel (Game Mode — Full Left & Right)") {
                Picker("Game Steer Input", selection: $controller.settings.gameSteerAxis) {
                    ForEach(GameSteerInputAxis.allCases) { axis in
                        Text(axis.rawValue).tag(axis)
                    }
                }
                sliderRow("Full-Lock Steering Angle", value: $controller.settings.steeringMaxAngleDegrees, range: 12...60, format: "%.0f°")
                sliderRow("Steering Center Deadzone", value: $controller.settings.steeringDeadzoneDegrees, range: 1...15, format: "%.1f°")
            }

            Section("Magic Mouse Mid-Air Multi-Touch") {
                sliderRow("Thumb Trackpad Sensitivity", value: $controller.settings.magicMouseTouchSensitivity, range: 0.5...3.5, format: "%.2fx")
                Toggle("Allow Built-In MacBook Trackpad for Testing Magic Mouse Modes", isOn: $controller.settings.allowBuiltInTrackpadForTesting)
            }

            Section("AirPods Max Stay-Connected & Keep-Alive") {
                Toggle("Keep AirPods Max Awake Off-Head (Silent Audio Keep-Alive)", isOn: $controller.settings.keepAirPodsAwake)
                Toggle("Auto-Route Mac Sound Output to AirPods When Starting a Mode", isOn: $controller.settings.autoRouteAudioToAirPods)
                HStack {
                    Text("Current Mac Audio Output")
                    Spacer()
                    Text(controller.currentAudioOutputName)
                        .foregroundStyle(controller.isAirPodsAudioRouted ? .green : .orange)
                    Button("Lock to AirPods Now") {
                        controller.engageAirPodsKeepAlive(routeAudio: true)
                    }
                }
            }

            Section("Permissions & Global Shortcuts") {
                HStack {
                    Text("Accessibility Control")
                    Spacer()
                    Text(controller.isAccessibilityGranted ? "Granted" : "Required")
                        .foregroundStyle(controller.isAccessibilityGranted ? .green : .orange)
                    Button("Open Settings") { controller.requestAccessibilityPermission() }
                }
                HStack {
                    Text("Motion & Fitness (AirPods IMU)")
                    Spacer()
                    Text(controller.motionAuthState.rawValue)
                        .foregroundStyle(controller.motionAuthState == .authorized ? .green : .secondary)
                    Button("Open Settings") { controller.openMotionSettings() }
                }
                Text("Global Hotkeys: ⌥Space (Pause/Resume) • ⌥Z (Zero Wheel) • ⌥G (Toggle Game Mode) • ⌥M (Cycle Modes)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private func sliderRow(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, format: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Slider(value: value, in: range)
                .frame(width: 220)
            Text(String(format: format, value.wrappedValue))
                .font(.caption.monospacedDigit())
                .frame(width: 56, alignment: .trailing)
        }
    }
}
