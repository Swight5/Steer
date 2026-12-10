# Steer Hardware & Limitations Guide

> **Engineering Promise:** Steer never fakes sensor data or promises impossible hardware features. Every capability below is grounded in real macOS CoreMotion, CoreAudio, IOBluetooth, Vision, and Multitouch hardware testing.

---

## 1. Master Hardware Sensor Matrix

| Device | Real Accessible Sensors | Connection / API | Primary Platform | Works Today in Steer? | Honest Hardware Limits |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **AirPods Max** (Lightning & USB-C) | 6-DoF IMU (3-axis Gyro + 3-axis Accel), Digital Crown media events, Bluetooth RSSI | `CMHeadphoneMotionManager`, `MPRemoteCommandCenter`, `IOBluetooth` | **macOS** (Apple Silicon & Intel) | **Native Flagship** | • **No magnetometer** (yaw drifts slowly → Steer eliminates cursor drift via relative deltas + gyro-bias subtraction).<br>• **No radar / face-shape scanner** (cannot 3D-scan your face).<br>• **Smart Case magnets** trigger firmware sleep.<br>• **Noise Control button** is firmware-locked by Apple.<br>• **macOS CoreMotion** requires active AirPods audio route. |
| **AirPods Pro** (1st & 2nd Gen) | 6-DoF IMU + `sensorLocation` (Left/Right bud) + Bluetooth RSSI | `CMHeadphoneMotionManager` | **macOS** | **Native Flagship** | Same CoreMotion audio-route dependency as AirPods Max; stem squeezes map to media commands, not raw custom buttons. |
| **AirPods 3 & AirPods 4 (ANC)** | 6-DoF IMU (Spatial Audio hardware) | `CMHeadphoneMotionManager` | **macOS** | **Native Flagship** | Open-ear fit shifts slightly faster during vigorous gestures; keep **Calm Sensitivity** enabled. |
| **Beats Studio Pro / Beats Fit Pro / Powerbeats Pro 2** | Apple/Beats 6-DoF Spatial Audio IMU | `CMHeadphoneMotionManager` | **macOS** | **Native Supported** | Same macOS CoreMotion pipeline as AirPods; non-Spatial Beats models lack IMU hardware. |
| **Magic Mouse (2 & USB-C)** | Optical desk laser + raw multi-touch capacitive glass (X/Y/size/angle/finger IDs) | Private `MultitouchSupport.framework` (`dlopen`) + `IOBluetooth` | **macOS** | **Native Supported** | **Zero IMU/gyroscope inside!** Cannot sense 3D mid-air tilt by itself. Steer solves mid-air use via **Mid-Air Thumb Trackpad** and **Hybrid Air Mouse** (AirPods aim + Magic Mouse click/drag/scroll). |
| **Magic Trackpad (2 & USB-C)** | Full 10-finger capacitive glass + Force Touch pressure | `MultitouchSupport.framework` + native HID | **macOS** | **Coexists + Catalog** | No IMU; pairs seamlessly alongside AirPods head cursor with zero input fighting. |
| **Mac FaceTime / Continuity Camera** | 30–60 FPS RGB video → Apple Neural Engine Vision Hand Pose & Face Landmarks | `AVFoundation` + `Vision` (`VNDetectHumanHandPoseRequest`) | **macOS** (+ OpenCV/MediaPipe on Win/Linux) | **Native AirType (`⌥T`)** | Sensitive to extreme backlighting; works best with normal room lighting and hands 30–60 cm from lens. |
| **iPhone (all modern models)** | **9-DoF IMU** (Gyro + Accel + **Magnetometer** at up to 100 Hz!), LiDAR (Pro), Continuity Camera | Local Wi-Fi UDP Bridge (`--source udp`), Continuity Camera | **macOS / Windows / Linux** | **Companion UDP Bridge** | Requires running an IMU sender app (e.g., SensorLog / Phyphox) or Continuity Camera; adds ~2–5 ms local Wi-Fi latency. |
| **iPad & Apple Pencil** | 9-DoF IMU, Sidecar / Universal Control, Pencil tilt/azimuth/squeeze | Continuity / Sidecar / Local Wi-Fi UDP | **macOS** (+ UDP Bridge) | **Ecosystem Blueprints** | Apple Pencil data stays scoped to iPad/Sidecar apps unless bridged over local network. |
| **Apple Watch (Series 6+ / Ultra)** | 6-DoF wrist IMU, Digital Crown, Double-Tap (S9/S10/Ultra 2) | watchOS Companion / Continuity | **macOS** (via Companion) | **Ecosystem Blueprints** | macOS cannot pull raw Watch IMU directly over Bluetooth; requires a watchOS companion sender. |
| **Apple TV Siri Remote (2nd/3rd Gen)** | Standard Bluetooth HID D-pad, capacitive touch clickring, Media/Back buttons | Standard Bluetooth HID | **macOS / Windows / Linux** | **Bluetooth HID Ready** | 1st-gen black glass Siri Remote had a basic accelerometer; 2nd/3rd-gen aluminum remotes removed the IMU and use a crisp capacitive clickring. |
| **HomePod / HomePod mini** | AirPlay / CoreAudio destination + Siri Shortcuts + UWB Handoff | `CoreAudio` + Apple Shortcuts | **macOS** | **Route-Aware Guard** | Switching Mac audio output to HomePod pauses AirPods CoreMotion on macOS. Steer alerts you cleanly. |
| **AirTag** | U1 Ultra Wideband + BLE Find My beacon + tiny anti-stalking movement chime | Locked Find My firmware | — | **Not Possible (Honest Limit)** | **Cannot stream IMU, orientation, or cursor controls.** Apple locks AirTag strictly to Find My cryptography. |
| **Standard BLE IMU / Gamepads** (Arduino Nano 33 BLE, ESP32-IMU, DualSense, Joy-Con) | Open 6-DoF / 9-DoF IMU over GATT or HID | Bluetooth LE / USB / HID | **Windows / Linux / macOS** | **Cross-Platform Companion** | Great alternative on Windows/Linux where Apple's proprietary AirPods CoreMotion protocol is unavailable. |

---

## 2. Deep Dive: AirPods Max Hardware Anatomy & Reality Check

Open **Steer Studio → 3D AirPods Max** and switch to **`X-Ray`** or **`Internals`** to inspect all 9 modeled components live:

1. **🧭 6-DoF IMU (3-Axis Gyro + 3-Axis Accelerometer):** Streams at ~35–100 Hz via `CMHeadphoneMotionManager`. Gives crisp quaternion attitude, rotation rate (`rad/s`), gravity vector, and user linear acceleration (`G`).
2. **🧠 Apple H1 Chips (Dual Earcup Silicon):** Handle Bluetooth audio, ANC, optical sensor gating, and proprietary Apple Accessory Protocol (AAP).
3. **📡 Bluetooth 5.0 Antenna:** Standard wireless link. **Honesty note:** No software can guarantee a wireless Bluetooth connection will *never* drop (interference, distance, battery, or OS audio handoff can interrupt it). If AirPods ever disconnect, Steer ensures your physical mouse & trackpad continue working immediately without interruption.
4. **👁️ Optical On-Head Detection Sensors:** By default, taking AirPods Max off your head pauses audio and shuts down `CMHeadphoneMotionManager`!
   - **Required Fix for Off-Head / Steering Wheel Use:** Go to **System Settings → Bluetooth → AirPods Max (ⓘ) → Automatic Head Detection → OFF**.
5. **🧲 Smart Case Hall-Effect Magnet Sensor:** Placing AirPods Max into Apple's magnetic Smart Case puts the H1 chips into ultra-low-power sleep and cuts Bluetooth IMU streaming.
   - **Plain Unpowered Rubber / Silicone Cases:** Completely safe! If the case holds the earcups swiveled flat (90° rotated), run Steer's **2-Step Guided Case Calibration** so turning right still moves strictly right and tilting up still moves strictly up.
6. **🎛️ Digital Crown:** Physical rotary dial + click button. While Steer's `-96 dBFS` dither keep-alive runs, `MPRemoteCommandCenter` captures **1× press** (Click / Drop Drag), **2× press** (Double Click), and **3× press** (Toggle Scroll Mode).
7. **Noise Control Button (Firmware-Locked):** Apple processes ANC/Transparency toggles purely inside the H1 firmware and never sends a button event to macOS. No macOS app can hijack this button.
8. **🔊 40mm Dynamic Drivers & The `-96 dBFS` Keep-Alive Trick:** macOS `coreaudiod` suspends `CMHeadphoneMotionManager` when pure digital silence (`0.0`) is playing. Steer feeds an inaudible `-96 dBFS` (`±0.000015`) dither stream via `AVAudioEngine` while guarding the CoreAudio route so your IMU stays awake silently.
9. **🔋 Dual-Cell Battery & 🎙️ Beamforming Mics:** Monitored for connection stability; note that using hands-free IMU streaming continuously draws slightly more battery than idle standby.

---

## 3. Why Does AirPods Max Direct IMU Require macOS (and How Windows/Linux Users Still Win)?

Apple's AirPods Max / Pro / 3 / 4 expose head-tracking telemetry using **Apple's proprietary encrypted Bluetooth protocol**, decoded exclusively inside Apple's `CMHeadphoneMotionManager` framework on **macOS 14+**, **iOS**, and **iPadOS**.

* **On macOS (Apple Silicon & Intel):** Steer connects **natively** with zero extra hardware or bridges!
* **On Windows & Linux:** You have **three real, working paths** using **Steer Cross-Platform Companion**:
  1. **iPhone 9-DoF UDP Bridge (`--source udp`)** — Stream 100 Hz 9-DoF IMU (including magnetometer!) from your iPhone over local Wi-Fi straight to Windows or Linux.
  2. **Mac-to-PC AirPods Bridge (`--source udp`)** — Let a Mac decode AirPods Max CoreMotion and forward UDP frames to your Windows/Linux gaming rig.
  3. **Webcam Optical Air Cursor (`--source camera`) or Open BLE IMU** — Hands-free head tracking on any Windows/Linux laptop webcam with zero wearables required!

---

## 4. Troubleshooting Common Hardware Quirks

| Symptom | Root Cause | 5-Second Fix |
| :--- | :--- | :--- |
| **AirPods Max stop streaming when taken off head** | Automatic Head Detection is still ON in macOS Bluetooth settings | **System Settings → Bluetooth → AirPods Max (ⓘ) → Automatic Head Detection → OFF** |
| **IMU Hz reads `0 Hz` even though AirPods are connected** | macOS audio output switched to Mac Speakers or HomePod | Click **Connect AirPods Max** in Steer Menu Bar (re-routes CoreAudio + restarts `-96 dBFS` keep-alive) |
| **Cursor moves diagonally when inside a rubber case** | Earcups are swiveled 90° flat relative to normal wearing angle | Open **Steer Studio → Guided Case Calibration** (Step 1: stay level → Step 2: tilt gently UP) |
| **Cursor drifts slowly when sitting still** | Stationary gyroscope DC offset | Sit still for 0.5s and press **`⌥Z`** to capture exact gyro bias (reduces stationary drift to `0.0 px`) |
| **Accessibility resets after rebuilding from source** | Ad-hoc code signing changes binary hash on every build | Create local `Steer Local Dev` cert once and run `./scripts/trust-cert-once.sh` |
