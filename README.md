<p align="center">
  <img src="Resources/AppIconSource.png" width="160" alt="Steer Logo" />
</p>

<h1 align="center">Steer</h1>
<p align="center">
  <strong>Turn your AirPods Max, AirPods, Magic Mouse &amp; Apple Ecosystem into a 6-DoF Air Cursor, Hands-Free Drag Controller, Racing Wheel &amp; Camera AirType Studio.</strong>
</p>
<p align="center">
  <a href="https://github.com/Swight5/Steer/releases"><img src="https://img.shields.io/badge/Releases-macOS%20%7C%20Windows%20%7C%20Linux-0A84FF?style=for-the-badge&logo=github" alt="Multi-Platform Releases" /></a>
  <img src="https://img.shields.io/badge/macOS-Apple%20Silicon%20%26%20Intel-000000?style=for-the-badge&logo=apple&logoColor=white" alt="macOS Apple Silicon & Intel" />
  <img src="https://img.shields.io/badge/Swift-6%20Native-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift 6 Native" />
  <img src="https://img.shields.io/badge/Tests-50%2F50%20Passing-2EA043?style=for-the-badge" alt="50/50 Tests Passing" />
  <img src="https://img.shields.io/badge/License-MIT-8B5CF6?style=for-the-badge" alt="MIT License" />
</p>
<p align="center">
  <strong>
    <a href="https://github.com/Swight5/Steer/releases">Download Release</a> ·
    <a href="docs/GESTURE_GUIDE.md">Gesture Guide</a> ·
    <a href="docs/HARDWARE_GUIDE.md">Hardware &amp; Limits</a> ·
    <a href="docs/APPLE_ECOSYSTEM_USE_CASES.md">215+ Apple Ecosystem Uses</a> ·
    <a href="docs/CROSS_PLATFORM_GUIDE.md">Windows &amp; Linux Setup</a>
  </strong>
</p>
<p align="center">
  <em>macOS-first native Swift, Metal &amp; Vision — with cross-platform Companion releases for Windows &amp; Linux. Zero dongles. Zero Xcode required.</em>
</p>

---

## Wait… You're Driving Your Computer With Your *Headphones*?!

Yes. Right now, sitting inside your **AirPods Max**, **AirPods Pro**, **AirPods 3 / 4**, and **Beats Spatial** headphones is a high-rate **6-DoF IMU** (3-axis gyroscope + 3-axis accelerometer) that Apple only ever lets you use for Spatial Audio.

**Steer** breaks those sensors out of jail and turns the Apple gear already on your desk into a ridiculously smooth, futuristic, **100% hands-free control suite**—living quietly in your **top macOS Menu Bar**:

* **Calm Air Cursor:** Glance gently to glide a drift-free cursor right alongside your physical mouse & trackpad (zero fighting, zero mode switching).
* **Natural Hands-Free Clicks & Drag:** **Nod forward** to click. **Nod backward** to double-click. **Dip & hold your chin for 0.38s** to lock **Hold & Drag** (`.leftMouseDragged`) and carry windows, files, or sliders smoothly across your screen!
* **Crisp Workspace Swipes & Scrolling:** **Snap-flick left/right** to fly between Spaces/windows. **Surge upward** for Mission Control. Rest cursor at the **top/bottom 7% screen edge** (or tilt **±14° toward either ear**) to smooth scroll.
* **AirPods Max 2-Hand Racing Wheel:** Grab your AirPods Max like a Formula 1 wheel and click into a racing game—Steer **auto-switches into Racing Wheel Mode** for full 100% Left/Right steering.
* **Camera-Powered AirType (`⌥T`):** Your Mac camera + Apple Vision tracks both hands in thin air over a compact floating glass keyboard with **iPhone-style Bayesian key magnets & word prediction**—so your head steers while your hands type in mid-air.
* **215+ Apple Ecosystem Utilities:** Built-in Explorer covering **AirPods Max**, **AirPods Pro / 3 / 4 / Beats**, **Magic Mouse (Mid-Air Capacitive Pebble!)**, **iPhone 9-DoF UDP Air Cursor**, **iPad + Apple Pencil**, **Apple Watch**, **Magic Trackpad**, **Magic Keyboard**, **Siri Remote**, **Mac Camera**, and **HomePod**.

---

## Download Prebuilt Releases (All Platforms)

Grab the latest release from **[GitHub Releases (`v1.0.0`)](https://github.com/Swight5/Steer/releases)**:

| Platform | Download Package | Notes |
| :--- | :--- | :--- |
| **macOS Apple Silicon (M1–M4+)** *(Primary Flagship)* | **`Steer-v1.0.0-macOS-AppleSilicon-arm64.zip`** | Native `arm64` `Steer.app` — full AirPods 6-DoF IMU, 3D X-Ray Inspector, Magic Mouse Glass, AirType & Racing Wheel |
| **macOS Intel** | **`Steer-v1.0.0-macOS-Intel-x86_64.zip`** | Native `x86_64` `Steer.app` compiled for Intel Macs |
| **macOS Universal (Any Mac)** | **`Steer-v1.0.0-macOS-Universal.zip`** | Single fat binary (`arm64 + x86_64`) `Steer.app` for any Mac |
| **Windows 10 / 11 (x64 & ARM64)** | **`Steer-v1.0.0-Windows-Companion.zip`** | Zero-dep native Windows `SendInput` Companion: **iPhone / Android / Mac-AirPods UDP IMU Bridge**, Webcam Air Cursor & Racing Wheel |
| **Linux (X11 & Wayland — x86_64 & arm64)** | **`Steer-v1.0.0-Linux-Companion.tar.gz`** | Native `xdotool` (X11) / `ydotool` (Wayland) Companion: **UDP IMU Bridge**, Webcam Air Cursor & Racing Wheel |

> **First Launch on macOS:** Since Steer is free open-source software without a paid Apple notarization fee, right-click `Steer.app` → **Open** (or run `xattr -dr com.apple.quarantine /Applications/Steer.app`). Full setup instructions for every OS are in **[docs/CROSS_PLATFORM_GUIDE.md](docs/CROSS_PLATFORM_GUIDE.md)**.

---

## Deep-Dive Documentation Handbooks

| Guide | What You'll Learn |
| :--- | :--- |
| **[Gesture & Ergonomics Guide](docs/GESTURE_GUIDE.md)** | Visual ASCII diagrams, exact timing thresholds, Hold & Drag drills, Rubber Case 2-Step Calibration, AirType tips & ergonomic rules |
| **[Hardware & Limitations Guide](docs/HARDWARE_GUIDE.md)** | Complete sensor anatomy for 14+ devices, **100% honest hardware limits** (AirPods, Magic Mouse, AirTag, Windows/Linux CoreMotion), and troubleshooting |
| **[215+ Apple Ecosystem Use Cases](docs/APPLE_ECOSYSTEM_USE_CASES.md)** | Air Cursor combos, AirPods 3/4/Pro/Max, Beats Spatial, Magic Mouse Mid-Air Pebble, iPhone 100 Hz 9-DoF Bridge, iPad+Pencil, Apple Watch, Siri Remote & more |
| **[Cross-Platform Setup Guide](docs/CROSS_PLATFORM_GUIDE.md)** | Step-by-step setup for macOS Apple Silicon, macOS Intel, Windows 10/11, Linux X11/Wayland, and the open JSON UDP IMU Bridge protocol |

---

## The 60-Second Hands-Free Challenge (Try These 4 Missions First!)

Once Steer is running in your Menu Bar, take your hands completely off your desk and try these four demos:

### Mission 1: The "No-Hands" Window Drag
1. Put on your **AirPods Max / Pro / 3 / 4**, look comfortably at the center of your screen, and press **`⌥Z`** once.
2. Gently turn your head to float the cursor onto any window title bar.
3. **Dip your chin slightly and hold still for 0.38 seconds** → Steer locks **Hold & Drag** (`.leftMouseDragged`) with extra-steady `0.85×` precision!
4. Glide your head anywhere across your screen to carry the window smoothly—then give a tiny **nod** (or **1× Digital Crown**) to drop it cleanly.

### Mission 2: The Sofa-to-Workspace Flyer
1. Rest your cursor in the **top or bottom 7% of the screen** (or tilt your head gently **±14° toward either ear**) to smoothly scroll articles or code.
2. Give a crisp **forward nod** to click a link, or a **backward nod** to double-click a word.
3. Do a quick **snap-flick left or right** to swipe Spaces/windows, or a quick **upward head surge** to open Mission Control!

### Mission 3: The AirPods Max Racing Wheel
1. Click into your favorite browser or desktop racing game (or press **`⌥G`**).
2. Turn **Automatic Head Detection OFF** in macOS Bluetooth Settings and hold your AirPods Max with both hands like a miniature Formula 1 wheel.
3. Steer left and right smoothly with zero dedicated wheel hardware!

### Mission 4: The Sci-Fi AirType + 3D X-Ray Flex
1. Press **`⌥T`** to summon the translucent **AirType** keyboard at the bottom of your screen—hold your hands comfortably in front of your Mac camera and pinch/tap in mid-air while watching likely next letters glow cyan!
2. Open **Steer Studio** → switch the live 60 FPS **3D AirPods Max** from **`Outside`** → **`X-Ray`** → **`Internals`** to watch the exploded earcups & translucent **3D Demo Head** mirror your every tilt live.

---

## Complete Hands-Free Controls Cheat Sheet

| Action | Hands-Free Headphone Gesture | Digital Crown / Hotkey Backup |
| :--- | :--- | :--- |
| **Calm Air Cursor** | Gentle, small head glance (World-Frame One-Euro filter, `0.0 px` idle drift) | Coexists natively with Mouse & Trackpad |
| **Single Click** | Crisp **Forward Nod** (`0.44s` rebound lockout eliminates clicking errors) | **1× Digital Crown press** |
| **Double Click** | Crisp **Backward Nod** | **2× Digital Crown press** |
| **Hold & Drag** | Gentle **Chin-Dip Hold (`0.38s`)** → `.leftMouseDragged`! Tiny nod drops | **`⌥D`** toggles drag, **1× Crown** drops |
| **Smooth Scroll** | Rest cursor in **top/bottom 7% screen edge**, OR gentle **±14° ear-tilt** | **3× Digital Crown** toggles Head Scroll |
| **Swipe Up** | Quick **upward head surge** (`+0.26 G` vertical accel → Mission Control) | — |
| **Swipe Windows / Spaces** | Sudden **crisp Left/Right snap-flick** (customizable direction!) | — |
| **Racing Wheel** | Hold AirPods Max like a wheel for 100% Left/Right steering | Auto-switches on game focus (`⌥G`) |

---

## Apple Ecosystem & Cross-Platform Device Matrix

| Device | Real Sensors Used | Status | Highlight Use Case |
| :--- | :--- | :---: | :--- |
| **AirPods Max** | 6-DoF IMU (`CMHeadphoneMotionManager`) + Digital Crown + RSSI | **Native macOS** | Air Cursor + Drag, 2-Hand Racing Wheel, 3D X-Ray Inspector |
| **AirPods Pro (1/2) & AirPods 3 / 4** | 6-DoF IMU + Left/Right bud location | **Native macOS** | All-Day Feather-Light Air Cursor, Single-Bud Air-Wand |
| **Beats Studio Pro / Fit Pro / Powerbeats Pro 2** | Apple Spatial 6-DoF IMU | **Native macOS** | Lightweight Wheel & Standing-Desk Head Mouse |
| **Magic Mouse (2 & USB-C)** | Raw Capacitive Multi-Touch Glass (`MultitouchSupport.framework`) | **Native macOS** | Mid-Air Thumb Trackpad, Hybrid Air Mouse, Couch Media Remote |
| **Mac FaceTime / Continuity Camera** | Apple Vision Hand-Pose Neural Engine | **Native macOS** | Floating **AirType (`⌥T`)** Predictive Mid-Air Keyboard |
| **iPhone / Android** | 100 Hz **9-DoF IMU (with Magnetometer!)** | **Win / Linux / Mac Bridge** | Zero-Drift 9-DoF Air Cursor & Pocket F1 Wheel over local Wi-Fi UDP |
| **iPad + Apple Pencil, Apple Watch, Trackpad, Siri Remote** | Continuity, Sidecar, HID Clickring, Force Touch | **Ecosystem Catalog** | See all 50 creative workflows in **[docs/APPLE_ECOSYSTEM_USE_CASES.md](docs/APPLE_ECOSYSTEM_USE_CASES.md)** |
| **Windows 10/11 & Linux (X11/Wayland)** | Native `SendInput` / `xdotool` / `ydotool` + UDP / Webcam | **Companion Release** | Full One-Euro DSP, Hold & Drag, Swipes & Wheel via UDP Bridge or Webcam |

> **Honest Hardware Notes:** AirPods Max have **no magnetometer and no radar/face-shape scanner**, their **Noise Control button is firmware-locked**, Smart Case magnets force firmware sleep, **Magic Mouse has no IMU inside**, **AirTag cannot stream IMU**, and **Apple locks direct AirPods CoreMotion to macOS/iOS** (which is why Windows & Linux use Steer Companion's UDP Bridge or Webcam Air Cursor!). Read the full technical breakdown in **[docs/HARDWARE_GUIDE.md](docs/HARDWARE_GUIDE.md)**.

---

## Under the Hood: 5 Fun Engineering Tricks Inside Steer

1. **Gravity-Aligned World-Frame Quaternions (Works Even Inside a 90°-Rotated Rubber Case!)**
   Computes `q_cur * q_neutral⁻¹`, projects angular velocity `q.act(ω - gyroBias)` into a gravity-aligned World Screen Frame, and supports **2-Step Guided Tilt-Up Case Calibration** so turning right ALWAYS moves strictly right—even inside a swiveled protective case.
2. **One-Euro Adaptive Filter + Stationary Gyro-Bias Subtraction**
   Calibrates exact DC gyro offset so your cursor stays dead still (`0.0 px` drift), while the One-Euro filter keeps fine aiming calm and crisp turns silky.
3. **The `-96 dBFS` Inaudible Dither Keep-Alive Trick**
   macOS `coreaudiod` suspends `CMHeadphoneMotionManager` during digital zero silence. Steer routes CoreAudio cleanly and feeds an inaudible `-96 dBFS` (`±0.000015`) dither signal via `AVAudioEngine`—keeping the IMU awake and enabling Digital Crown clicks silently.
4. **Zero-Suppression Native Mouse & Trackpad Coexistence**
   Uses `localEventsSuppressionInterval = 0.0` with `45ms / 4.5px` WindowServer echo filtering so your physical mouse, trackpad, and head cursor work together seamlessly with zero teleporting or tug-of-war.
5. **Bayesian iOS-Style Key Magnet for Mid-Air Typing**
   AirType multiplies 2D Gaussian fingertip proximity by Apple `NSSpellChecker` word-prefix probabilities so mid-air taps magnetically snap toward the letter your word wants next.

---

## Build From Source in 60 Seconds (No Xcode Needed!)

### macOS (Apple Silicon & Intel)
Requires **macOS 14+** and Xcode Command Line Tools (`xcode-select --install`):
```bash
git clone https://github.com/Swight5/Steer.git
cd Steer
swift run SteerSelfTest            # 37/37 Swift DSP, calibration, drag, AirType & catalog tests
./scripts/build-app.sh release     # Builds, signs, and installs /Applications/Steer.app
open /Applications/Steer.app
```
Build all 5 multi-platform release archives (`arm64`, `x86_64`, `universal`, Windows, Linux) + `SHA256SUMS.txt`:
```bash
./scripts/package-releases.sh v1.0.0
```

### Windows & Linux Companion
```bash
python3 platforms/cross-platform/steer_companion.py --self-test          # 13/13 Companion tests
python3 platforms/cross-platform/steer_companion.py --source udp --port 9876
```

---

## Global Hotkeys (macOS — Work From Anywhere)

| Hotkey | Action |
| :---: | :--- |
| **`⌥Space`** | Instant Emergency Pause / Resume |
| **`⌥Z`** | Calibrate Upright Neutral Pose & Subtract Gyro Bias |
| **`⌥D`** | Toggle Cursor Hold & Drag (`.leftMouseDragged`) |
| **`⌥T`** | Show / Hide Floating **AirType** Camera Keyboard |
| **`⌥G`** | Toggle **Game Steering Wheel** Mode |
| **`⌥M`** | Cycle Quick Modes |

---

## Architecture

```text
├── Sources/
│   ├── SteerCore/                  # World-Frame DSP, CoreMotion, CoreAudio keep-alive, Vision AirType, 215-Utility Catalog
│   ├── SteerApp/                   # MenuBarExtra, 60 FPS SceneKit 3D AirPods Max + Demo Head, AirType Overlay, Studio UI
│   └── SteerSelfTest/              # 37 deterministic Swift unit tests
├── platforms/
│   └── cross-platform/             # Windows (SendInput) & Linux (X11/Wayland) Companion + UDP IMU Bridge + 13 self-tests
├── docs/
│   ├── HARDWARE_GUIDE.md           # Full hardware anatomy, sensor matrix & honest limits
│   ├── GESTURE_GUIDE.md            # Visual gesture handbook, Hold & Drag, calibration & ergonomics
│   ├── APPLE_ECOSYSTEM_USE_CASES.md# 215+ Apple ecosystem ideas (Air Cursor, iPhone, iPad, Watch, Siri Remote & more)
│   └── CROSS_PLATFORM_GUIDE.md     # macOS Silicon/Intel, Windows & Linux install + UDP Bridge protocol
└── scripts/
    ├── build-app.sh                # Local persistent-signed /Applications/Steer.app builder
    ├── trust-cert-once.sh          # One-time local cert trust for permanent Accessibility across rebuilds
    └── package-releases.sh         # Builds all 5 multi-platform release archives + SHA256SUMS.txt
```

---

## Love Steer? Help It Grow!

If Steer made your jaw drop, saved your wrists, or helped you win a race using your headphones:
* **Drop a ⭐ Star** at the top-right of this repository so more Mac, accessibility, and hardware hackers discover it!
* **Explore [CONTRIBUTING.md](CONTRIBUTING.md)** to turn one of our **215+ Apple Ecosystem Blueprints** into a live mode or add a new Bluetooth controller driver.

Released under the **MIT License** — see [LICENSE](LICENSE).
