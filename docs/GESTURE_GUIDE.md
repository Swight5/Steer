# Steer Complete Gesture & Ergonomics Guide

> **Design Philosophy:** You should *never* have to strain your neck or contort your head into weird angles. Steer is tuned for **small, calm, natural movements** with strong anti-error lockouts so you can browse, drag windows, scroll, and race completely hands-free.

---

## 1. Before You Start: The 3-Second Neutral Calibration (`⌥Z`)

1. Sit comfortably upright facing the center of your Mac screen.
2. Put on your **AirPods Max / Pro / 3 / 4** (or hold AirPods Max upright in both hands like a steering wheel).
3. Press **`⌥Z`** (or click **Calibrate Neutral** in the top macOS Menu Bar).
4. Hold still for **~0.4 seconds** while Steer records:
   - Your gravity-aligned **World Screen Frame** (`q_neutral`)
   - Your headphone IMU's exact **stationary gyroscope DC bias** (eliminates cursor drift!)

```text
          [ Sit Upright Facing Monitor ]
                        │
                   Press ⌥Z
                        │
        ┌───────────────┴───────────────┐
        ▼                               ▼
  Locks World-Frame              Measures & Subtracts
  Screen Up / Right              Stationary Gyro Bias
  (No tilted axes!)              (0.0 px idle drift!)
```

> **Using an Unpowered Rubber Case (90° Swiveled Earcups)?**
> Click **Guided Case Calibration** in **Steer Studio**:
> - **Step 1:** Hold headphones level in your preferred grip → click Capture.
> - **Step 2:** Tilt the headphones gently **UPWARD** toward the ceiling → axes auto-lock so turning right ALWAYS moves strictly right!

---

## 2. Complete Hands-Free Desktop Gesture Reference

Every gesture below works **100% hands-free** in default **Seamless Multi-Input Mode**—and coexists smoothly with your physical Mouse and Trackpad (zero mode switching!).

| Action | Physical Motion | How Steer Detects It Safely | Backup Control |
| :--- | :--- | :--- | :--- |
| **Calm Cursor Glide** | Gentle, small head glance left/right/up/down | World-Frame relative deltas + **One-Euro adaptive filter** (calm when aiming, brisk on wider turns). A comfortable `10°` glance travels cleanly across the screen without overshooting. | Mouse & Trackpad work natively anytime |
| **Single Click** | Crisp **Forward Nod** (quick dip down & natural return) | Triggers at `-1.38 rad/s` pitch velocity with a **`0.44s` rebound lockout** so lifting your head back up NEVER misfires a second click. | **1× Digital Crown** press |
| **Double Click** | Crisp **Backward Nod** (quick chin lift up) | Triggers at `+1.38 rad/s` pitch velocity when not preceded by a forward nod or upward surge. | **2× Digital Crown** press |
| **Hold & Drag** | Gentle **Chin-Dip Hold** (tilt chin down `~10.5°` and stay calm for `0.38s`) | Locks `.leftMouseDragged` and automatically drops cursor sensitivity to **`0.85×` ultra-steady precision** while dragging windows, files, text, or sliders! | **`⌥D`** toggles drag lock |
| **Drop / End Drag** | Any small **Nod** while dragging | Automatically emits `.leftMouseUp` (`.endDrag`) instead of firing a stray click. | **1× Digital Crown** or **`⌥D`** |
| **Smooth Scroll** | **Option A:** Rest cursor inside the **top or bottom 7% edge** of your display.<br>**Option B:** Gentle **±14° side ear-tilt** toward either shoulder. | Zero-hand continuous inertial scrolling for long webpages, PDFs, Slack, or code files. | **3× Digital Crown** toggles Head Scroll |
| **Swipe Up (Mission Control)** | Quick **upward head surge** (brief vertical lift of head/torso) | Detects `+0.26 G` vertical world-Z linear acceleration and **suppresses false backward-nod double-clicks** automatically! | — |
| **Swipe Windows / Spaces** | Sudden **crisp Left or Right snap-flick** | Requires BOTH high angular speed (`≥ 2.35 rad/s`) AND crisp angular acceleration (`≥ 11 rad/s²`) so normal smooth panning NEVER triggers accidental swipes! Direction is customizable in **Tuning**. | — |

---

## 3. Visual Gesture Cheat Sheet

### Click vs. Double-Click vs. Hold & Drag
```text
  SINGLE CLICK                 DOUBLE CLICK                 HOLD & DRAG
  (Forward Nod)               (Backward Nod)            (Gentle Chin-Dip Hold)

     (•_•)                       (•_•)                         (•_•)
       │  crisp dip                ▲  crisp lift                 │  gentle dip (~10.5°)
       ▼  (-1.38 rad/s)            │  (+1.38 rad/s)              ▼  stay calm 0.38s
     (._.)                       (°_°)                         (._.) ──► [DRAG LOCKED!]
       │  return ignored           │  return ignored               │     glide smoothly
       ▼  (0.44s lockout)          ▼  (0.44s lockout)              ▼     small nod = DROP!
```

### Window Swipes vs. Upward Surge vs. Ear-Tilt Scroll
```text
   SWIPE SPACES / WINDOWS        MISSION CONTROL             SMOOTH SCROLL
   (Crisp Snap-Flick)           (Upward Head Surge)         (±14° Ear Tilt)

   ◄── SNAP   (•_•)   SNAP ──►        ▲  +0.26 G              (•_•) tilted
     Left Space   Right Space         │  quick lift             ╲   to ear
                                    (•_•)                        ╲  scrolls smoothly
```

---

## 4. Game Steering Wheel Mode (`⌥G` or Auto-Switch)

1. Click into any browser or desktop racing game (or press **`⌥G`** anytime).
2. Steer detects game focus via `NSWorkspace` and automatically shifts to **Racing Wheel Mode**.
3. Hold your **AirPods Max** with both hands like a miniature steering wheel (remember to turn **Automatic Head Detection → OFF** in Bluetooth Settings so macOS keeps streaming off-head!).
4. Choose your game's preferred output style in **Steer Studio → Tuning**:
   - **Threshold Keys (`A`/`D` or `←`/`→`)**: Ideal for arcade & browser racers.
   - **PWM Analog-Style Key Tap**: Smoothly pulses keys proportional to wheel angle for finer cornering!
   - **Mouse-X Steering**: For sim games that accept horizontal mouse steering.

```text
         Full Left (-1.0)         Deadzone (0.0)         Full Right (+1.0)
               ╲                     │                     ╱
            [ -40° ] ──────────── [ ±4° ] ──────────── [ +40° ]
```

---

## 5. Camera-Powered AirType (`⌥T`) Gesture Guide

Type completely in mid-air while your head continues gliding the cursor!

1. Press **`⌥T`** to summon the compact floating glass keyboard at the bottom of your screen (**non-activating** — it never steals focus from Notes, Safari, Slack, Messages, or VS Code!).
2. Rest your elbows comfortably on your desk or armrests with both hands visible to your Mac camera (~35–55 cm away).
3. **Aim:** Move your **left & right index fingertips** over the floating keys — two glowing dots mirror your exact fingertips in real time.
4. **Type:** Make a light **thumb-to-index pinch** (or brisk downward air-tap) to press the key under your fingertip.
5. **Magnetic iOS-Style Prediction:** Powered by Apple's built-in `NSSpellChecker`, the most likely next letters **glow cyan** and gently snap boundary taps toward the intended letter—plus a **3-word suggestion bar** lets you tap once to finish whole words!

---

## 6. Global Safety & Utility Hotkeys

| Hotkey | What It Does | When to Use It |
| :---: | :--- | :--- |
| **`⌥Space`** | **Instant Emergency Pause / Resume** | Immediately freezes all Steer cursor/drag/key output (and releases any held drag/keys safely). |
| **`⌥Z`** | **Calibrate Upright Neutral** | Anytime you shift chairs, slouch, or put headphones back on. |
| **`⌥D`** | **Toggle Hold & Drag** | Quick keyboard alternative to the chin-dip drag lock. |
| **`⌥T`** | **Toggle AirType Overlay** | Show or hide the floating camera predictive keyboard. |
| **`⌥G`** | **Toggle Racing Wheel Mode** | Jump straight into steering-wheel control for games. |
| **`⌥M`** | **Cycle Quick Modes** | Rotate rapidly through your favorite Steer modes. |

---

## 7. Ergonomics & Comfort Tips (Avoid Neck Fatigue!)

* **Tiny movements beat big turns:** Keep **Calm Sensitivity** (`0.68×` default) so a subtle `10°` glance crosses the display comfortably without straining your neck.
* **Use Seamless Coexistence:** You don't have to be a purist—glide across an ultrawide display with your head, fine-tune a 1-pixel Photoshop edge with your mouse, and sit back to scroll with your ears!
* **Take 20-20-20 breaks:** Try Steer's **Posture Coach** mode when doing long coding sessions.
* **Tuning sliders live in Steer Studio → Tuning:** Adjust cursor speed, nod threshold, chin-dip hold duration (`0.20s–0.80s`), and custom swipe direction (Normal vs. Inverted) anytime!
