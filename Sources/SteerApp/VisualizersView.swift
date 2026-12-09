import SwiftUI
import SteerCore

struct SteeringWheelGaugeView: View {
    let steeringNormalized: Double      // -1 ... +1
    let rollDegrees: Double
    let pitchDegrees: Double
    let forwardImpulseG: Double
    let pushThreshold: Double
    let pullThreshold: Double
    let lastGestureLabel: String
    let isReceivingMotion: Bool

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Label("AirPods Steering Wheel", systemImage: "steeringwheel")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(isReceivingMotion ? "LIVE IMU" : "WAITING FOR IMU")
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(isReceivingMotion ? Color.green.opacity(0.2) : Color.orange.opacity(0.2), in: Capsule())
                    .foregroundStyle(isReceivingMotion ? .green : .orange)
            }

            ZStack {
                // Outer ring & Left/Right turn indicators
                Circle()
                    .stroke(Color.secondary.opacity(0.18), lineWidth: 14)
                    .frame(width: 156, height: 156)

                // Active steering arc
                if abs(steeringNormalized) > 0.02 {
                    Circle()
                        .trim(
                            from: steeringNormalized >= 0 ? 0 : max(0, 1.0 + steeringNormalized * 0.25),
                            to: steeringNormalized >= 0 ? min(0.25, steeringNormalized * 0.25) : 1.0
                        )
                        .stroke(
                            steeringNormalized >= 0 ? Color.blue : Color.purple,
                            style: StrokeStyle(lineWidth: 14, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 156, height: 156)
                        .animation(.interactiveSpring(response: 0.12, dampingFraction: 0.8), value: steeringNormalized)
                }

                // AirPods Max styled rotating wheel silhouette
                ZStack {
                    // Headband top arc
                    Circle()
                        .trim(from: 0.55, to: 0.95)
                        .stroke(Color.primary.opacity(0.75), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .frame(width: 112, height: 112)

                    // Left & Right earcups
                    HStack(spacing: 52) {
                        Capsule()
                            .fill(LinearGradient(colors: [.blue.opacity(0.8), .indigo], startPoint: .top, endPoint: .bottom))
                            .frame(width: 24, height: 42)
                        Capsule()
                            .fill(LinearGradient(colors: [.blue.opacity(0.8), .indigo], startPoint: .top, endPoint: .bottom))
                            .frame(width: 24, height: 42)
                    }
                    .offset(y: 12)

                    // Center marker needle
                    Capsule()
                        .fill(Color.accentColor)
                        .frame(width: 4, height: 18)
                        .offset(y: -48)
                }
                .rotationEffect(.degrees(max(-75, min(75, rollDegrees))))
                .animation(.interactiveSpring(response: 0.1, dampingFraction: 0.82), value: rollDegrees)

                // Center readout
                VStack(spacing: 1) {
                    Text("\(Int(rollDegrees.rounded()))°")
                        .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                    Text(steeringDirectionLabel)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(abs(steeringNormalized) > 0.05 ? Color.accentColor : .secondary)
                }
                .offset(y: 12)
            }
            .frame(height: 168)

            // Forward Push (Click) / Back Pull (Double Click) Impulse Meter
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Pull Back (2x Click)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(String(format: "%+.2f G", forwardImpulseG))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("Push Forward (Click)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                GeometryReader { geo in
                    let mid = geo.size.width / 2
                    let clamped = min(max(forwardImpulseG / max(pushThreshold * 1.6, 0.5), -1.0), 1.0)
                    let barW = abs(clamped) * mid

                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.secondary.opacity(0.15))

                        Rectangle()
                            .fill(Color.secondary.opacity(0.5))
                            .frame(width: 2)
                            .offset(x: mid - 1)

                        Capsule()
                            .fill(clamped >= 0 ? Color.green : Color.orange)
                            .frame(width: max(barW, 2))
                            .offset(x: clamped >= 0 ? mid : (mid - barW))
                    }
                }
                .frame(height: 8)
            }

            HStack {
                Image(systemName: "bolt.horizontal.fill")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text("Last: \(lastGestureLabel)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Text(String(format: "Pitch %+.0f°", pitchDegrees))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.secondary.opacity(0.15)))
    }

    private var steeringDirectionLabel: String {
        if steeringNormalized < -0.05 { return "LEFT \(Int(abs(steeringNormalized) * 100))%" }
        if steeringNormalized > 0.05 { return "RIGHT \(Int(abs(steeringNormalized) * 100))%" }
        return "CENTER"
    }
}

struct MagicMouseTouchPadView: View {
    let fingers: [TouchFinger]
    let externalCount: Int
    let isFrameworkLoaded: Bool

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Label("Magic Mouse Multi-Touch", systemImage: "magicmouse")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(externalCount > 0 ? "CONNECTED" : (isFrameworkLoaded ? "READY (NO MOUSE)" : "UNAVAILABLE"))
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(externalCount > 0 ? Color.green.opacity(0.2) : Color.secondary.opacity(0.18), in: Capsule())
                    .foregroundStyle(externalCount > 0 ? .green : .secondary)
            }

            // Live Magic Mouse capacitive glass silhouette
            GeometryReader { geo in
                let padWidth = min(geo.size.width * 0.54, 118)
                let padHeight = geo.size.height - 6

                ZStack {
                    // Mouse glass shell
                    RoundedRectangle(cornerRadius: padWidth * 0.44)
                        .fill(
                            LinearGradient(
                                colors: [Color.primary.opacity(0.08), Color.primary.opacity(0.03)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: padWidth * 0.44)
                                .stroke(Color.secondary.opacity(0.35), lineWidth: 1.5)
                        )
                        .frame(width: padWidth, height: padHeight)

                    // Subtle zone guides
                    RoundedRectangle(cornerRadius: padWidth * 0.44)
                        .stroke(Color.accentColor.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .frame(width: padWidth - 16, height: padHeight - 16)

                    if fingers.isEmpty {
                        VStack(spacing: 4) {
                            Image(systemName: "hand.tap")
                                .font(.title3)
                                .foregroundStyle(.secondary.opacity(0.6))
                            Text("Touch glass\nin mid-air")
                                .font(.caption2)
                                .multilineTextAlignment(.center)
                                .foregroundStyle(.secondary)
                        }
                    }

                    // Active finger blobs
                    ForEach(fingers) { finger in
                        let px = (finger.x - 0.5) * (padWidth - 18)
                        let py = (0.5 - finger.y) * (padHeight - 24)
                        Circle()
                            .fill(Color.accentColor.opacity(0.75))
                            .overlay(Circle().stroke(.white, lineWidth: 1.5))
                            .frame(width: max(18, min(32, finger.size * 12)), height: max(18, min(32, finger.size * 12)))
                            .offset(x: px, y: py)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(height: 168)

            HStack {
                Text("Fingers: \(fingers.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                Text("No IMU • Capacitive Mid-Air Pad")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.secondary.opacity(0.15)))
    }
}
