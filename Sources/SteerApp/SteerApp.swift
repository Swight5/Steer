import SwiftUI
import AppKit
import SteerCore

final class SteerAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        Task { @MainActor in
            let ctrl = SteerController.shared
            ctrl.onAirTypeVisibilityChanged = { visible in
                AirTypeOverlayPanelController.shared.setVisible(visible, controller: ctrl)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        Task { @MainActor in
            SteerController.shared.shutdown()
        }
    }
}

@MainActor
final class SteerUIState: ObservableObject {
    static let shared = SteerUIState()
    @Published var menuDeviceTab: SteerDeviceKind = .airPodsMax
    @Published var section: StudioSection = .device3D
    @Published var catalogFilterDevice: SteerDeviceKind = .airPodsMax
    @Published var catalogSearch: String = ""
    @Published var visualInspectionMode: VisualInspectionMode = .xray
    @Published var show3DDemoHead: Bool = true
    @Published var selected3DComponent: AirPodsMaxComponentID? = .imuSensor
    @Published var activeGuidePreview: GuidePreviewGesture = .liveIMU
}

@main
struct SteerApp: App {
    @NSApplicationDelegateAdaptor(SteerAppDelegate.self) var appDelegate
    @ObservedObject private var controller = SteerController.shared
    @ObservedObject private var uiState = SteerUIState.shared

    var body: some Scene {
        Window("Steer Studio", id: "studio") {
            StudioContentView()
                .environmentObject(controller)
                .environmentObject(uiState)
                .frame(minWidth: 920, minHeight: 640)
        }
        .defaultSize(width: 1020, height: 720)
        .windowStyle(.automatic)

        MenuBarExtra {
            MenuBarPopoverView()
                .environmentObject(controller)
                .environmentObject(uiState)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: controller.activeMode.symbolName)
                if controller.activeMode != .off {
                    Text(controller.activeMode.shortTitle)
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}
