<p align="center">
  <img src="Resources/AppIconSource.png" width="160" alt="Steer Logo" />
</p>

<h1 align="center">Steer</h1>
<p align="center">
  <strong>Turn your AirPods Max into a 6-DoF steering wheel, completely hands-free macOS cursor, drag controller, and camera-powered AirType studio.</strong>
</p>
<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-000000?style=for-the-badge&logo=apple&logoColor=white" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Swift-6%20Native-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift 6 Native" />
  <img src="https://img.shields.io/badge/Xcode-Not%20Required-2EA043?style=for-the-badge" alt="No Xcode Required" />
  <img src="https://img.shields.io/badge/Self--Tests-35%2F35%20Passing-0A84FF?style=for-the-badge" alt="35/35 Tests Passing" />
  <img src="https://img.shields.io/badge/License-MIT-8B5CF6?style=for-the-badge" alt="MIT License" />
</p>
<p align="center">
  <em>No special dongles. No third-party dependencies. 100% local native Swift, Metal &amp; Vision on macOS.</em>
</p>

---

## Wait… You're Driving Your Mac With Your *Headphones*?!

Yes. Right now, sitting inside your **AirPods Max** is a high-rate **6-DoF IMU** (3-axis gyroscope + 3-axis accelerometer) that Apple only ever lets you use for Spatial Audio.

**Steer** breaks that sensor out of jail using Apple's native `CMHeadphoneMotionManager` and turns the Apple gear already on your desk (**AirPods Max**, **AirPods Pro**, and **Magic Mouse**) into a ridiculously smooth, sci-fi, **100% hands-free macOS control suite**—tucked right into your **top macOS Menu Bar**.

* **Glance gently** to glide a silky, calm cursor right alongside your mouse & trackpad (zero fighting, zero mode switching).
* **Nod forward** to click. **Nod backward** to double-click. **Dip & hold your chin for 0.38s** to grab a window, file, or slider and **drag it smoothly across your screen** without touching a single key.
* **Snap-flick left or right** to fly between macOS Spaces/windows. **Surge upward** for Mission Control.
* **Grab your AirPods Max with both hands like a racing wheel** and click into a game — Steer **auto-switches into Game Wheel mode** for full 100% Left/Right steering.
* **Hit `⌥T` for AirType**: your Mac camera + Apple Vision Neural Engine tracks both hands in mid-air over a sleek floating bottom-of-screen keyboard with **iPhone-style Bayesian key snapping & word prediction**—so your head steers while your hands type in thin air.

---

## The 60-Second Hands-Free Challenge (Try These 4 Demos First!)

Once Steer is running in your Menu Bar, take your hands completely off your desk and try these four missions:

### Mission 1: The "No-Hands" Window Drag
1. Put on your **AirPods Max**, look comfortably at the center of your screen, and press **`⌥Z`** once (now take your hands off the desk!).
2. Gently turn your head to float the cursor onto any window title bar.
3. **Dip your chin slightly and hold still for 0.38 seconds** → Steer locks **Hold & Drag** (`.leftMouseDragged`) with extra-steady `0.85×` precision!
4. Glide your head anywhere across the screen to carry the window smoothly—then give a tiny **nod** (or 1× Digital Crown click) to drop it cleanly into place.

### Mission 2: The Sofa-to-Workspace Flyer
1. Rest your cursor in the **top or bottom 7% of the screen** (or tilt your head gently **±14° toward either ear**) to butter-smooth scroll a webpage or code file.
2. Give a crisp **forward nod** to click a link, or a **backward nod** to double-click a word.
3. Do a quick **snap-flick left or right** to swipe to your next desktop Space, or a quick **upward head surge** to pop open Mission Control!

### Mission 3: The AirPods Max Racing Wheel
1. Click into your favorite browser or desktop racing game (or press **`⌥G`**).
2. Take your AirPods Max off your head and hold the earcups like a miniature Formula 1 steering wheel (turn **Automatic Head Detection OFF** in Bluetooth Settings so macOS keeps streaming!).
3. Turn left and right for smooth **100% analog/PWM/key steering**—zero steering wheel hardware required!

### Mission 4: The Sci-Fi AirType + 3D X-Ray Flex
1. Press **`⌥T`** to summon the translucent **AirType** keyboard at the bottom of your screen—hold your hands comfortably in front of your Mac's camera and pinch/tap in mid-air while watching likely next letters glow cyan like magnetic iOS keys.
2. Click the Menu Bar icon → **Open Steer Studio**, switch the live 60 FPS **3D AirPods Max** from **`Outside`** → **`X-Ray`** → **`Internals`** to explode the earcups open, watch the translucent **3D Demo Head** mirror your every tilt, and tap any of the **9 internal components** to check live sensor status!

---

## What's Inside Steer

### 1. 100% Hands-Free Headphone Controls (Zero Keyboard Required)

| Action | Hands-Free Headphone Gesture | AirPods Max Digital Crown / Hotkey Backup |
| :--- | :--- | :--- |
| **Calm Cursor Glide** | Gentle, natural head glance (World-Frame One-Euro filter, drift-free) | Coexists natively with Mouse & Trackpad |
| **Single Click** | Crisp **Forward Nod** (`0.44s` rebound lockout prevents errors) | **1× Digital Crown press** |
| **Double Click** | Crisp **Backward Nod** | **2× Digital Crown press** |
| **Hold & Drag** | Gentle **Chin-Dip Hold (`0.38s`)** → smooth `.leftMouseDragged`! Nod to drop | **`⌥D`** toggles drag, **1× Crown** drops cleanly |
| **Smooth Scroll** | Rest cursor in **top/bottom 7% screen edge**, OR gentle **±14° side ear-tilt** | **3× Digital Crown press** toggles Head Scroll |
| **Swipe Up** | Quick **upward head surge** (`+Z` vertical acceleration → Mission Control) | — |
| **Swipe Windows / Spaces** | Sudden **crisp Left/Right snap-flick** (customizable direction!) | — |
| **Racing Wheel (Game Mode)** | Hold AirPods Max like a wheel (or head turn) for full 100% Left/Right steer | Auto-switches when clicking into your game (`⌥G`) |

### 2. Interactive 3D AirPods Max Hardware Inspector + 3D Demo Head
Open **Steer Studio** to explore a live 60 FPS **SceneKit 3D AirPods Max** with a stylized translucent **3D Demo Head** that mirrors your real-time movement:
* Switch between **`Outside`**, **`X-Ray`** (frosted glass shells), and **`Internals`** (animated exploded teardown!).
* Click any of the **9 modeled hardware parts** (🧭 6-DoF IMU, 🧠 Apple H1 Chip, 📡 Bluetooth Antenna, 👁️ Optical Head Sensor, 🧲 Smart Case Magnet Sensor, 🔊 40mm Dynamic Driver, 🔋 Dual-Cell Battery, 🎛️ Digital Crown, 🎙️ Beamforming Mics) to inspect live hardware health.

### 3. Camera-Powered AirType (`⌥T`)
* Runs **100% locally** on your Mac camera via Apple's `VNDetectHumanHandPoseRequest` (zero cloud upload, zero latency).
* Floats as a compact, non-activating glass keyboard at the bottom of your screen—**never steals focus** from Safari, Messages, Notes, Slack, or VS Code.
* **Apple iPhone-style Bayesian Key Magnet**: powered by macOS's built-in `NSSpellChecker`, likely next letters glow cyan and gently snap boundary taps to the intended letter (e.g., landing between `E` and `R` after typing `"th"` snaps cleanly to `E` for `"the"`!).

### 4. Bonus Multi-Device Utilities (165-Utility Catalog Built-In!)
* **AirPods Max (55 utilities)**: Seamless Head Cursor, Racing Wheel (Game Mode), Precision Scroll Wheel, Giant Volume & Media Dial, Presentation Slide Clicker, Space Switcher, Canvas Zoom Loupe, Posture Coach, and more.
* **AirPods Pro (55 utilities)**: Hands-Free Head Cursor, Nod/Shake Confirm (`Return`/`Esc`), Reader Auto-Scroller, Single-Bud Air-Wand Pointer, Ear-Tilt Tab Switcher.
* **Magic Mouse USB-C / 2 (55 utilities)**: Real hardware honesty—Magic Mouse has **no IMU**, so Steer dynamically loads `MultitouchSupport.framework` to read raw capacitive finger touches off the glass top even while held in mid-air (**Mid-Air Thumb Trackpad**, **Couch Media Remote**, **Fidget Scrub Deck**, **3-Finger Macro Pad**, and **Hybrid Air Mouse**!).

---

## Under the Hood: 5 Fun Engineering Tricks Inside Steer

1. **Gravity-Aligned World-Frame Quaternions (Works Even in a 90°-Rotated Rubber Case!)**
   Raw headphone Euler angles swap and tangle whenever you tilt your head or lay the headphones flat in a rubber protective case. Steer computes `q_cur * q_neutral⁻¹`, projects angular velocity `q.act(ω - gyroBias)` into a gravity-aligned World Screen Frame, and even offers a **2-Step Guided Tilt-Up Case Calibration** so turning right ALWAYS moves strictly right—even inside a swiveled case.
2. **One-Euro Adaptive Filter + Stationary Gyro-Bias Subtraction**
   During calibration, Steer measures your IMU's exact DC gyro offset so the cursor stays dead still when you stop moving, while a **One-Euro filter** keeps tiny aiming movements razor-steady yet snaps smoothly on brisk turns.
3. **The `-96 dBFS` Inaudible Dither Keep-Alive Trick**
   macOS `CMHeadphoneMotionManager` quietly suspends IMU streaming when `coreaudiod` sees pure digital silence (`0.0`). Steer routes output to your AirPods and feeds an inaudible `-96 dBFS` (`±0.000015`) dither signal via `AVAudioEngine`—keeping the Bluetooth IMU awake and enabling `MPRemoteCommandCenter` Digital Crown gestures without making a sound.
4. **Zero-Suppression Native Mouse & Trackpad Coexistence**
   Steer configures its `CGEventSource` with `localEventsSuppressionInterval = 0.0` and filters macOS WindowServer event echoes within `45ms / 4.5px`, letting your physical mouse, trackpad, and head cursor glide together seamlessly with zero teleporting or tug-of-war.
5. **Bayesian iOS-Style Key Magnet for Mid-Air Typing**
   AirType multiplies 2D Gaussian fingertip-to-key proximity by `NSSpellChecker` prefix/completion probabilities so imprecise mid-air taps magnetically gravitate toward the letter your word actually wants next.

---

## Real Hardware Capabilities & Honest Limits

We tested everything on real Apple Silicon macOS hardware—no gimmicks or fake promises:

| Device | Real macOS Sensors | Honest Hardware Limits |
| :--- | :--- | :--- |
| **AirPods Max** | 6-DoF IMU (`CMHeadphoneMotionManager`), Digital Crown media events (`MPRemoteCommandCenter`), Bluetooth RSSI | • **No magnetometer & no radar/face scanner** (horizontal yaw can slowly drift; Steer uses World-Frame relative deltas + gyro-bias subtraction to eliminate cursor drift).<br>• **Smart Case magnets** force firmware sleep (must be out of magnetic cases; plain unpowered rubber cases work with Guided Case Calibration).<br>• **Noise Control button** is firmware-locked by Apple and cannot be intercepted by macOS apps.<br>• **Bluetooth / IMU links** are wireless and depend on active AirPods audio routing—Steer keeps them as reliable as macOS permits, and if headphones ever disconnect, your mouse & trackpad continue working seamlessly. |
| **AirPods Pro** | 6-DoF IMU (`CMHeadphoneMotionManager`) + `sensorLocation` (left/right bud) | Same macOS CoreMotion audio-route dependency as AirPods Max. |
| **Magic Mouse** | Optical desk laser + full raw capacitive multi-touch glass (`MultitouchSupport.framework`) | **No IMU/gyroscope inside**—cannot sense 3D mid-air motion alone. Steer solves mid-air use via **thumb-on-glass tracking** or **Hybrid AirPods + Magic Mouse** mode. |

---

## Detailed Build, Install & Setup Procedure (No Xcode Needed!)

Requires **macOS 14+** (Apple Silicon recommended) and **Xcode Command Line Tools** (`xcode-select --install`).

### Step 1: Clone, Verify All 35 Tests & Build
```bash
git clone https://github.com/Swight5/Steer.git
cd Steer
swift run SteerSelfTest          # Runs all 35 engine, calibration, drag, swipe & AirType tests
./scripts/build-app.sh release   # Compiles, signs, and installs /Applications/Steer.app
```

### Step 2: Launch via LaunchServices & Approve Permissions (Once!)
```bash
open /Applications/Steer.app
```
> **Important:** Always launch via `open /Applications/Steer.app` (or Spotlight / Applications folder) rather than running the inner Unix binary directly, so macOS TCC recognizes the signed app bundle identity.

1. Grant **Accessibility** (`System Settings → Privacy & Security → Accessibility → Steer`) so Steer can glide your cursor, drag, click, and scroll.
2. Grant **Motion & Fitness** when prompted so Steer can stream your AirPods 6-DoF IMU.
3. *(Optional)* Grant **Camera** when you press **`⌥T`** to launch **AirType**.

### Step 3: Lock Permanent Accessibility Across Future Rebuilds (Recommended for Hackers!)
Tired of macOS revoking Accessibility every time you tweak Swift code and recompile?
1. Open **Keychain Access** → *Certificate Assistant* → *Create a Certificate…* → Name it **`Steer Local Dev`**, Type: **Code Signing**.
2. Run our one-time trust helper:
   ```bash
   ./scripts/trust-cert-once.sh
   ./scripts/build-app.sh release
   ```
3. Approve `/Applications/Steer.app` in **Accessibility** one final time. From now on, `build-app.sh` automatically signs with your trusted persistent identity—so macOS remembers Accessibility permanently across every future rebuild!

### Step 4: AirPods Max Off-Head & Calibration Setup
1. Open **System Settings → Bluetooth → AirPods Max (ⓘ)** and toggle **Automatic Head Detection → OFF** (essential if you want to hold the headphones in your hands as a wheel or use them off-head).
2. Sit upright facing your Mac and press **`⌥Z`** (or click **Calibrate** in the top macOS Menu Bar).
3. *(Using an unpowered rubber case with rotated earcups?)* Click **Guided Case Calibration** in **Steer Studio** → stay level (Step 1) → tilt slightly UP (Step 2) → axes auto-lock!

---

## Global Hotkeys (Work From Anywhere on macOS)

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
Sources/
├── SteerCore/
│   ├── Models.swift                  # Devices, 19 modes, settings, actions & 165-utility models
│   ├── MotionProcessor.swift         # World-Frame quaternion math, One-Euro filter, nod/drag/surge/snap classifiers
│   ├── HeadphoneMotionSource.swift   # CMHeadphoneMotionManager 6-DoF IMU pipeline
│   ├── AirPodsAudioKeepAlive.swift   # CoreAudio auto-router, -96 dBFS dither keep-alive & Digital Crown hook
│   ├── MagicMouseTouchSource.swift   # Dynamic MultitouchSupport.framework raw finger contact reader
│   ├── AirTypeCameraEngine.swift     # AVFoundation + Vision two-hand fingertip & pinch/tap detector
│   ├── AirTypePredictor.swift        # Apple NSSpellChecker + Bayesian iPhone-style magnetic key predictor
│   ├── InputInjector.swift           # Zero-suppression CGEvent cursor, drag, scroll, keyboard & Unicode typing
│   ├── GameFocusMonitor.swift        # NSWorkspace auto game-mode switcher & Carbon global hotkeys
│   ├── BluetoothScanner.swift        # IOBluetooth paired/connected device monitor & reconnect helper
│   └── SteerController.swift         # Central @MainActor coordinator & live diagnostics
├── SteerApp/
│   ├── SteerApp.swift                # MenuBarExtra + Steer Studio Window entry point
│   ├── AirPodsMax3DView.swift        # 60 FPS SceneKit 3D AirPods Max + 3D Demo Head + 9-part hardware inspector
│   ├── AirTypeOverlayWindow.swift    # Non-activating floating bottom-of-screen predictive AirType keyboard
│   ├── StudioContentView.swift       # Control Deck, Hardware Probe, 165-Utility Explorer & Tuning
│   ├── MenuBarPopoverView.swift      # Always-accessible top macOS Menu Bar switcher
│   └── VisualizersView.swift         # Live Steering Wheel gauge & Magic Mouse capacitive touch visualizer
└── SteerSelfTest/
    └── main.swift                    # 35 deterministic unit tests for DSP, calibration, drag, swipes & AirType
```

---

## Contributing & License

Ideas, new Bluetooth controller drivers (BLE IMUs, Joy-Cons, smartwatches, rings), new AirType layouts, and PRs bringing more favorites from the **165-Utility Catalog** to life are warmly welcome!

If Steer made you smile (or actually beat a lap time using your headphones), drop a ⭐ on the repo!

Released under the **MIT License** — see [LICENSE](LICENSE).
