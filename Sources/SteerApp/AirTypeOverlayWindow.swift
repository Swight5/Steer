import SwiftUI
import AppKit
import SteerCore

/// Floating non-activating compact AirType keyboard panel anchored at the bottom center of your screen.
/// NEVER steals focus from the app you're typing into — works across all apps & Spaces while your head steers the cursor!
@MainActor
final class AirTypeOverlayPanelController {
    static let shared = AirTypeOverlayPanelController()
    private var panel: NSPanel?

    func setVisible(_ visible: Bool, controller: SteerController) {
        if visible {
            show(controller: controller)
        } else {
            panel?.orderOut(nil)
        }
    }

    private func show(controller: SteerController) {
        if panel == nil {
            let width: CGFloat = 700
            let height: CGFloat = 248
            let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            let origin = NSPoint(
                x: screenFrame.midX - width / 2,
                y: screenFrame.minY + 18
            )

            let p = NSPanel(
                contentRect: NSRect(origin: origin, size: NSSize(width: width, height: height)),
                styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            p.isFloatingPanel = true
            p.level = .floating
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            p.backgroundColor = .clear
            p.isOpaque = false
            p.hasShadow = true
            p.isMovableByWindowBackground = true
            p.hidesOnDeactivate = false

            let hosting = NSHostingView(rootView: AirTypeFloatingKeyboardView().environmentObject(controller))
            hosting.frame = NSRect(origin: .zero, size: NSSize(width: width, height: height))
            p.contentView = hosting
            panel = p
        }
        panel?.orderFrontRegardless()
    }
}

struct AirTypeFloatingKeyboardView: View {
    @EnvironmentObject private var controller: SteerController

    var body: some View {
        VStack(spacing: 8) {
            // Top bar: Camera status + Apple QuickType top-3 word predictions + Close
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(controller.airTypePointers.isEmpty ? Color.orange : Color.green)
                        .frame(width: 8, height: 8)
                    Text(controller.airTypePointers.isEmpty ? "Show hands to camera" : "AirType Live (\(controller.airTypePointers.count) hand\(controller.airTypePointers.count == 1 ? "" : "s"))")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.9))
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(.white.opacity(0.10), in: Capsule())

                if !controller.airTypeCurrentWord.isEmpty {
                    Text("\"\(controller.airTypeCurrentWord)\"")
                        .font(.caption.monospaced().weight(.bold))
                        .foregroundStyle(.cyan)
                }

                Spacer()

                // Apple-iPhone-style Top 3 Predictive Word Pills
                HStack(spacing: 6) {
                    ForEach(controller.airTypePredictions, id: \.self) { word in
                        Button {
                            controller.applyAirTypePrediction(word)
                        } label: {
                            Text(word)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule()
                                        .fill(word == controller.airTypePredictions.first ? Color.blue.opacity(0.75) : Color.white.opacity(0.14))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Button {
                    controller.setAirTypeActive(false)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.7))
                }
                .buttonStyle(.plain)
                .help("Hide AirType Keyboard (⌥T)")
            }

            // Compact Visual Keyboard with Magnetic Next-Letter Glow + Live Left/Right Hand Fingertip Reticles!
            GeometryReader { geo in
                let W = geo.size.width
                let H = geo.size.height
                let hoveredIDs = Set(controller.airTypePointers.compactMap(\.hoveredKeyID))

                ZStack(alignment: .topLeading) {
                    // Keys
                    ForEach(AirTypePredictor.keyboardKeys) { key in
                        let keyW = max(24, key.width * W - 4)
                        let keyH = H * 0.22
                        let xPos = key.centerX * W - keyW / 2
                        let yPos = key.centerY * H - keyH / 2

                        let isHovered = hoveredIDs.contains(key.id)
                        let isFlashing = controller.lastAirTypedKeyID == key.id
                        let nextProb = controller.airTypeNextLetterWeights[key.id] ?? 0.0

                        Button {
                            controller.handleAirTypeKeyPress(key)
                        } label: {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(
                                        isFlashing ? Color.green :
                                        (isHovered ? Color.blue.opacity(0.88) :
                                            (nextProb > 0.35 ? Color.cyan.opacity(0.18 + nextProb * 0.22) :
                                                (key.isSpecial ? Color.white.opacity(0.16) : Color.white.opacity(0.10))))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(
                                                isHovered ? Color.white :
                                                (nextProb > 0.45 ? Color.cyan.opacity(0.75) : Color.white.opacity(0.16)),
                                                lineWidth: isHovered ? 2.0 : (nextProb > 0.45 ? 1.3 : 0.8)
                                            )
                                    )
                                Text(key.label)
                                    .font(.system(size: key.isSpecial ? 11 : 15, weight: isHovered || nextProb > 0.5 ? .bold : .semibold, design: .rounded))
                                    .foregroundStyle(.white)
                            }
                            .frame(width: keyW, height: keyH)
                            .scaleEffect(isFlashing ? 1.12 : (isHovered ? 1.07 : 1.0))
                            .animation(.easeOut(duration: 0.08), value: isHovered)
                            .animation(.easeOut(duration: 0.10), value: isFlashing)
                        }
                        .buttonStyle(.plain)
                        .offset(x: xPos, y: yPos)
                    }

                    // Live Two-Hand Fingertip Reticles floating right over the keys!
                    ForEach(controller.airTypePointers) { p in
                        let isLeft = (p.id == "left")
                        let color: Color = isLeft ? .cyan : .green
                        ZStack {
                            Circle()
                                .fill(color.opacity(p.isPinched ? 0.85 : 0.32))
                                .frame(width: p.isPinched ? 22 : 28, height: p.isPinched ? 22 : 28)
                            Circle()
                                .stroke(Color.white, lineWidth: 2)
                                .frame(width: p.isPinched ? 12 : 16, height: p.isPinched ? 12 : 16)
                        }
                        .position(x: p.x * W, y: p.y * H)
                        .animation(.linear(duration: 0.03), value: p.x)
                        .animation(.linear(duration: 0.03), value: p.y)
                        .allowsHitTesting(false)
                    }
                }
            }
            .frame(height: 184)

            Text("Pinch thumb+index (or tap finger down) over a key • Predicted next letters glow cyan • Head stays steady controlling cursor")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.65))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(red: 0.06, green: 0.09, blue: 0.16).opacity(0.92))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.cyan.opacity(0.35), lineWidth: 1.2))
        )
        .frame(width: 700, height: 248)
    }
}
