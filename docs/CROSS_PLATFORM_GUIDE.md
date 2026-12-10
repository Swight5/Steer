# Cross-Platform Download & Setup Guide (macOS, Windows & Linux)

Steer is **macOS-first** (native Swift 6, CoreMotion, Metal/SceneKit, Vision, CoreAudio, MultitouchSupport) and includes a **Cross-Platform Companion** for **Windows 10/11** and **Linux (X11 & Wayland)** so users on every OS can enjoy hands-free Air Cursor, Hold & Drag, and Steering Wheel control!

---

## 1. Which Release Should I Download?

Download from the **[GitHub Releases page](https://github.com/Swight5/Steer/releases)**:

| Platform & CPU | Release Archive | Architecture | What's Included |
| :--- | :--- | :---: | :--- |
| **macOS Apple Silicon (M1 / M2 / M3 / M4+)** *(Recommended)* | `Steer-v1.0.0-macOS-AppleSilicon-arm64.zip` | `arm64` | Full native `Steer.app` (AirPods 6-DoF IMU, 3D Inspector, Magic Mouse glass, Camera AirType, Racing Wheel) |
| **macOS Intel** | `Steer-v1.0.0-macOS-Intel-x86_64.zip` | `x86_64` | Full native `Steer.app` compiled specifically for Intel Macs |
| **macOS Universal (Any Mac)** | `Steer-v1.0.0-macOS-Universal.zip` | `arm64 + x86_64` | Single fat binary `Steer.app` that runs natively on both Apple Silicon and Intel Macs |
| **Windows 10 / 11 (x64 & ARM64)** | `Steer-v1.0.0-Windows-Companion.zip` | `x64 / ARM64` | `steer_companion.py`, `Launch-Steer-Windows.bat`, native zero-dep `SendInput` driver, UDP IMU Bridge, Webcam Air Cursor & Racing Wheel |
| **Linux (Ubuntu, Fedora, Arch, SteamOS — X11 & Wayland)** | `Steer-v1.0.0-Linux-Companion.tar.gz` | `x86_64 / arm64` | `steer_companion.py`, `steer-linux.sh`, `steer.desktop`, X11 (`xdotool`) & Wayland (`ydotool`) injectors, UDP IMU Bridge & Racing Wheel |

---

## 2. macOS Installation (Apple Silicon & Intel)

### Step 1: Unzip & Move to `/Applications`
1. Download the macOS zip matching your Mac (or `Steer-v1.0.0-macOS-Universal.zip`).
2. Unzip and drag **`Steer.app`** into your **`/Applications`** folder.

### Step 2: Bypass Gatekeeper (Open-Source Unsigned App)
Because Steer is free open-source software without a \$99/yr Apple Developer notarization ticket, macOS shows an *"unidentified developer"* prompt on first launch. To approve it safely:
* **Option A (GUI):** Right-click `/Applications/Steer.app` → **Open** → click **Open** (or go to **System Settings → Privacy & Security → Open Anyway**).
* **Option B (Terminal):**
  ```bash
  xattr -dr com.apple.quarantine /Applications/Steer.app
  open /Applications/Steer.app
  ```

### Step 3: Approve Permissions Once
1. **Accessibility:** **System Settings → Privacy & Security → Accessibility → toggle Steer ON** (allows smooth cursor glide, drag, clicks, scroll, and game steering).
2. **Motion & Fitness:** Click **Allow** on the prompt so Steer can read your AirPods 6-DoF IMU.
3. **Camera *(Optional)*:** Click **Allow** when you press **`⌥T`** to launch **AirType**.
4. **Off-Head AirPods Max Tip:** Turn **OFF** *Automatic Head Detection* in **System Settings → Bluetooth → AirPods Max (ⓘ)** if you want to hold the headphones like a wheel.

> **Developers Rebuilding From Source:** Create a local self-signed Code Signing certificate named `Steer Local Dev` in Keychain Access and run `./scripts/trust-cert-once.sh` once. macOS will remember your Accessibility approval permanently across every future rebuild!

---

## 3. Windows 10 / 11 Installation & Usage

### Why Steer Companion Instead of Direct AirPods IMU?
Apple locks AirPods Max / Pro CoreMotion behind macOS/iOS frameworks, so Windows Bluetooth stacks cannot read AirPods IMU directly. **Steer Companion for Windows** solves this cleanly using:
- **Zero-dependency native Windows `SendInput`** (smooth cursor glide, clicks, Hold & Drag, scroll, `Win+Tab` Task View, `Ctrl+Win+Arrows` Virtual Desktops, and `A`/`D` Racing Wheel!).
- **UDP IMU Bridge (`--source udp`)** — stream 100 Hz 9-DoF IMU from an **iPhone** (SensorLog / Phyphox), **Android** (HyperIMU / SensorServer), or a **Mac forwarding AirPods Max** over your local Wi-Fi!
- **Optical Webcam Air Cursor (`--source camera`)** — hands-free head tracking using any Windows laptop webcam (just run `pip install -r requirements-optional.txt`).

### Quick Start on Windows
1. Ensure **Python 3.9+** is installed ([python.org/downloads/windows](https://www.python.org/downloads/windows/) — check *"Add Python to PATH"*).
2. Unzip `Steer-v1.0.0-Windows-Companion.zip`.
3. Double-click **`Launch-Steer-Windows.bat`** (or run from PowerShell):
   ```powershell
   # Verify everything works first (13/13 tests):
   python steer_companion.py --self-test

   # Start Air Cursor UDP IMU Bridge on port 9876:
   python steer_companion.py --source udp --mode cursor --port 9876

   # Or start Game Racing Wheel mode:
   python steer_companion.py --source udp --mode wheel --port 9876

   # Or Optical Webcam Air Cursor (after: pip install opencv-python mediapipe):
   python steer_companion.py --source camera --mode cursor
   ```
4. If Windows Defender Firewall asks to allow local network UDP on port `9876`, click **Allow on Private Networks** so your iPhone/Android/Mac can stream packets.

---

## 4. Linux Installation & Usage (X11 & Wayland)

### Quick Start on Linux (`x86_64` & `arm64`, including Raspberry Pi & Steam Deck!)
1. Extract the release tarball:
   ```bash
   tar -xzf Steer-v1.0.0-Linux-Companion.tar.gz
   cd steer-linux-companion
   ```
2. Install your display server's tiny input backend:
   - **X11 (Ubuntu, Mint, Pop!_OS, Xorg):**
     ```bash
     sudo apt install xdotool   # or: sudo pacman -S xdotool / sudo dnf install xdotool
     ```
   - **Wayland (Fedora, Arch, GNOME/KDE Wayland):**
     ```bash
     sudo apt install ydotool   # ensure ydotoold service is running + user in 'input' group
     ```
3. Run the built-in self-test & launch:
   ```bash
   ./steer-linux.sh --self-test
   ./steer-linux.sh --source udp --mode cursor --port 9876
   ```

---

## 5. UDP IMU Bridge JSON Protocol (Stream From Any Device!)

Any phone, microcontroller (ESP32 / Arduino), or Mac can drive **Steer Companion** on Windows or Linux by sending tiny UTF-8 JSON (or CSV) UDP datagrams to `<PC-IP>:9876` at 30–100 Hz:

```json
{
  "pitch": -4.2,
  "yaw": 12.8,
  "roll": 1.5,
  "gx": -0.12,
  "gy": 0.01,
  "gz": 0.45,
  "az": 0.02
}
```
* `pitch`, `yaw`, `roll`: orientation in **degrees**
* `gx`, `gy`, `gz`: angular velocity in **rad/s** (`gx < -1.38` = Forward Nod Click, `gx > +1.38` = Backward Nod Double-Click, `|gz| > 2.35` = Snap-Flick Workspace Swipe)
* `az`: vertical linear user acceleration in **G** (`az >= 0.26` = Upward Surge → Task View / Overview)

Steer Companion automatically calibrates your neutral pose and stationary gyro bias on the first 20 packets!
