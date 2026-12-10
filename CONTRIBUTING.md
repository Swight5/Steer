# Contributing to Steer

Welcome! We'd love your help turning the Apple devices and Bluetooth hardware on everyone's desk into joyful, comfortable, accessible controllers.

## High-Impact Ways to Contribute
1. **Promote a Blueprint from the 215-Utility Catalog to a LIVE Mode:** Check [UtilityCatalog.swift](Sources/SteerCore/UtilityCatalog.swift) or [docs/APPLE_ECOSYSTEM_USE_CASES.md](docs/APPLE_ECOSYSTEM_USE_CASES.md) and pick a favorite!
2. **Add New Bluetooth / Continuity Drivers:**
   - iPhone / Apple Watch companion sender app (streaming 9-DoF CoreMotion UDP packets)
   - Apple TV Siri Remote HID remapper
   - DualSense / Joy-Con / BLE IMU drivers for Windows & Linux Companion
3. **Improve AirType Layouts & Ergonomics:** International keyboard layouts, thumb-pinch sensitivity presets, or accessibility profiles.
4. **Hardware Reports:** Tested Steer on an Intel Mac, AirPods 4, Beats Studio Pro, or Linux Wayland? Open an issue or PR updating [docs/HARDWARE_GUIDE.md](docs/HARDWARE_GUIDE.md)!

## Local Development Workflow (Zero Xcode Needed on macOS!)
```bash
# Run all 37 Swift unit tests
swift run SteerSelfTest

# Run all 13 Windows/Linux Cross-Platform Companion tests
python3 platforms/cross-platform/steer_companion.py --self-test

# Build & install local macOS app
./scripts/build-app.sh release
```

## Coding & Hardware Honesty Guidelines
- **Never fake sensor data or promise impossible Bluetooth guarantees.** Document real OS and firmware limits clearly.
- Keep `SteerCore` pure and deterministic so `SteerSelfTest` runs fast with zero GUI or TCC dependency.
- Keep macOS CLT compatibility: avoid Xcode-only macro plugins (such as `@State`/`@StateObject` on toolchains lacking `SwiftUIMacros`; use `ObservableObject` state models instead).
- Always run both `swift run SteerSelfTest` and `python3 platforms/cross-platform/steer_companion.py --self-test` before opening a PR.
