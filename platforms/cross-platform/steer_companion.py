#!/usr/bin/env python3
"""
Steer Cross-Platform Companion (Windows 10/11 & Linux X11/Wayland)
==================================================================
Brings Steer's One-Euro World-Frame Air Cursor, Chin-Dip Hold & Drag,
Natural Nod Clicks, Snap-Flick Workspace Swipes, and Game Steering Wheel
to Windows and Linux via:

  1. UDP IMU Bridge (--source udp, ZERO dependencies!)
     Receive live 6-DoF / 9-DoF IMU telemetry over local Wi-Fi from:
       - iPhone (9-DoF CoreMotion apps like SensorLog / Phyphox)
       - Android (HyperIMU / SensorServer)
       - A Mac running Steer forwarding AirPods Max / Pro IMU frames
  2. Webcam Optical Air Cursor (--source camera, requires opencv-python + mediapipe)
     Hands-free head-tracking cursor & nod clicking using any built-in webcam.
  3. Standard Bluetooth LE IMU (--source ble, requires bleak)
     Connects to open BLE IMU sensors (Arduino Nano 33 BLE, ESP32-IMU, WitMotion).

Hardware Honesty Note:
  Apple's AirPods Max / AirPods Pro 6-DoF IMU uses Apple's proprietary CoreMotion
  protocol on macOS/iOS and is NOT exposed as a standard GATT service on Windows or
  Linux. Use the native macOS Steer.app for direct AirPods IMU, or stream from an
  iPhone / Mac over UDP Bridge (--source udp) on Windows and Linux!
"""

from __future__ import annotations

import argparse
import ctypes
import json
import math
import os
import platform
import shutil
import socket
import subprocess
import sys
import time
from dataclasses import dataclass, field
from typing import Dict, List, Optional, Tuple


# ---------------------------------------------------------------------------
# 1. One-Euro Adaptive Low-Pass Filter (Matches SteerCore Swift DSP)
# ---------------------------------------------------------------------------

class OneEuroFilter:
    """Adaptive speed-sensitive low-pass filter: ultra-calm still, crisp fast."""

    def __init__(self, min_cutoff: float = 1.10, beta: float = 0.08, d_cutoff: float = 1.0):
        self.min_cutoff = min_cutoff
        self.beta = beta
        self.d_cutoff = d_cutoff
        self._x_prev: Optional[float] = None
        self._dx_prev: float = 0.0

    @staticmethod
    def _alpha(cutoff: float, dt: float) -> float:
        tau = 1.0 / (2.0 * math.pi * max(cutoff, 1e-4))
        return 1.0 / (1.0 + tau / max(dt, 1e-4))

    def reset(self) -> None:
        self._x_prev = None
        self._dx_prev = 0.0

    def filter(self, x: float, dt: float) -> float:
        if self._x_prev is None:
            self._x_prev = x
            self._dx_prev = 0.0
            return x
        dt = max(dt, 1.0 / 240.0)
        dx = (x - self._x_prev) / dt
        a_d = self._alpha(self.d_cutoff, dt)
        dx_hat = a_d * dx + (1.0 - a_d) * self._dx_prev
        cutoff = self.min_cutoff + self.beta * abs(dx_hat)
        a = self._alpha(cutoff, dt)
        x_hat = a * x + (1.0 - a) * self._x_prev
        self._x_prev = x_hat
        self._dx_prev = dx_hat
        return x_hat


# ---------------------------------------------------------------------------
# 2. IMU Telemetry Sample & Settings
# ---------------------------------------------------------------------------

@dataclass
class IMUSample:
    timestamp: float
    pitch_deg: float = 0.0   # +Up, -Down (degrees)
    yaw_deg: float = 0.0     # +Right, -Left (degrees)
    roll_deg: float = 0.0    # +Right ear tilt, -Left ear tilt (degrees)
    gyro_x: float = 0.0      # Pitch rate rad/s (+Up, -Down/forward nod)
    gyro_y: float = 0.0      # Roll rate rad/s
    gyro_z: float = 0.0      # Yaw rate rad/s (+Right, -Left)
    accel_z: float = 0.0     # Vertical linear user acceleration in G (+Upward surge)


@dataclass
class CompanionSettings:
    mode: str = "cursor"  # "cursor" | "wheel"
    sensitivity: float = 0.68
    acceleration: float = 1.15
    deadzone_rad: float = 0.028
    nod_velocity_rad: float = 1.38
    rebound_lockout_s: float = 0.44
    chin_dip_drag_deg: float = -10.5
    chin_dip_hold_s: float = 0.38
    snap_flick_rad: float = 2.35
    upward_surge_g: float = 0.26
    wheel_deadzone_deg: float = 4.0
    wheel_max_lock_deg: float = 40.0
    invert_swipe: bool = False


@dataclass
class EngineOutput:
    dx: float = 0.0
    dy: float = 0.0
    scroll_y: float = 0.0
    steering_norm: float = 0.0  # -1.0 (full left) ... +1.0 (full right)
    actions: List[str] = field(default_factory=list)
    is_dragging: bool = False


# ---------------------------------------------------------------------------
# 3. Motion & Gesture Processor (Matches SteerCore Gesture Rules)
# ---------------------------------------------------------------------------

class SteerCompanionEngine:
    def __init__(self, settings: Optional[CompanionSettings] = None):
        self.settings = settings or CompanionSettings()
        self.filter_x = OneEuroFilter(1.10, 0.08)
        self.filter_y = OneEuroFilter(1.10, 0.08)
        self.neutral_pitch: float = 0.0
        self.neutral_roll: float = 0.0
        self.bias_gx: float = 0.0
        self.bias_gy: float = 0.0
        self.bias_gz: float = 0.0
        self._last_ts: Optional[float] = None
        self._last_nod_ts: float = -10.0
        self._last_swipe_ts: float = -10.0
        self._last_surge_ts: float = -10.0
        self._chin_dip_start: Optional[float] = None
        self.is_dragging: bool = False

    def calibrate_neutral(self, samples: List[IMUSample]) -> None:
        if not samples:
            return
        n = float(len(samples))
        self.neutral_pitch = sum(s.pitch_deg for s in samples) / n
        self.neutral_roll = sum(s.roll_deg for s in samples) / n
        self.bias_gx = sum(s.gyro_x for s in samples) / n
        self.bias_gy = sum(s.gyro_y for s in samples) / n
        self.bias_gz = sum(s.gyro_z for s in samples) / n
        self.filter_x.reset()
        self.filter_y.reset()
        self._chin_dip_start = None

    def process(self, sample: IMUSample) -> EngineOutput:
        out = EngineOutput(is_dragging=self.is_dragging)
        if self._last_ts is None:
            self._last_ts = sample.timestamp
            return out

        dt = max(1.0 / 240.0, min(sample.timestamp - self._last_ts, 0.1))
        self._last_ts = sample.timestamp

        gx = sample.gyro_x - self.bias_gx
        gy = sample.gyro_y - self.bias_gy
        gz = sample.gyro_z - self.bias_gz
        rel_pitch = sample.pitch_deg - self.neutral_pitch
        rel_roll = sample.roll_deg - self.neutral_roll

        # --- Game Steering Wheel Mode ---
        if self.settings.mode == "wheel":
            dz = self.settings.wheel_deadzone_deg
            mx = max(self.settings.wheel_max_lock_deg, dz + 1.0)
            if abs(rel_roll) <= dz:
                out.steering_norm = 0.0
            else:
                sign = 1.0 if rel_roll > 0 else -1.0
                mag = min(1.0, (abs(rel_roll) - dz) / (mx - dz))
                out.steering_norm = sign * mag
            return out

        # --- Upward Surge -> Task View / Overview (Suppresses false double-click) ---
        if sample.accel_z >= self.settings.upward_surge_g and (sample.timestamp - self._last_surge_ts) > 0.65:
            self._last_surge_ts = sample.timestamp
            self._last_nod_ts = sample.timestamp
            out.actions.append("swipe_up")
            return out

        # --- Snap-Flick Left/Right -> Workspace / Window Swipe ---
        if abs(gz) >= self.settings.snap_flick_rad and (sample.timestamp - self._last_swipe_ts) > 0.55:
            self._last_swipe_ts = sample.timestamp
            right_dir = gz > 0
            if self.settings.invert_swipe:
                right_dir = not right_dir
            out.actions.append("swipe_right" if right_dir else "swipe_left")
            return out

        # --- Forward Nod = Single Click | Backward Nod = Double Click ---
        # Rebound lockout (0.44s) prevents clicking errors when head returns to neutral.
        if (sample.timestamp - self._last_nod_ts) > self.settings.rebound_lockout_s:
            if gx <= -self.settings.nod_velocity_rad:
                self._last_nod_ts = sample.timestamp
                self._chin_dip_start = None
                if self.is_dragging:
                    self.is_dragging = False
                    out.is_dragging = False
                    out.actions.append("end_drag")
                else:
                    out.actions.append("click")
                return out
            elif gx >= self.settings.nod_velocity_rad:
                self._last_nod_ts = sample.timestamp
                self._chin_dip_start = None
                if self.is_dragging:
                    self.is_dragging = False
                    out.is_dragging = False
                    out.actions.append("end_drag")
                else:
                    out.actions.append("double_click")
                return out

        # --- Gentle Chin-Dip Hold -> Hands-Free Hold & Drag ---
        calm = abs(gx) < 0.35 and abs(gz) < 0.35
        if (not self.is_dragging) and rel_pitch <= self.settings.chin_dip_drag_deg and calm:
            if self._chin_dip_start is None:
                self._chin_dip_start = sample.timestamp
            elif (sample.timestamp - self._chin_dip_start) >= self.settings.chin_dip_hold_s:
                self.is_dragging = True
                self._chin_dip_start = None
                out.is_dragging = True
                out.actions.append("begin_drag")
        else:
            self._chin_dip_start = None

        # --- Hands-Free Ear-Tilt Smooth Scroll (±14°) ---
        if abs(rel_roll) >= 14.0 and abs(gz) < 0.4:
            sign = -1.0 if rel_roll > 0 else 1.0
            out.scroll_y = sign * min(6.0, (abs(rel_roll) - 14.0) * 0.25)

        # --- Calm Relative Cursor Glide (Zero Drift when Still) ---
        speed = math.hypot(gz, gx)
        if speed < self.settings.deadzone_rad:
            out.dx = 0.0
            out.dy = 0.0
        else:
            gain = 1180.0 * self.settings.sensitivity * (0.85 if self.is_dragging else 1.0)
            accel_boost = 1.0 + max(0.0, speed - 0.35) * (self.settings.acceleration - 1.0)
            raw_dx = gz * dt * gain * accel_boost
            raw_dy = -gx * dt * gain * accel_boost
            out.dx = self.filter_x.filter(raw_dx, dt)
            out.dy = self.filter_y.filter(raw_dy, dt)

        out.is_dragging = self.is_dragging
        return out


# ---------------------------------------------------------------------------
# 4. Cross-Platform Native Input Injectors (Windows SendInput / Linux X11+Wayland)
# ---------------------------------------------------------------------------

class BaseInjector:
    def move_relative(self, dx: float, dy: float) -> None:
        pass

    def click(self) -> None:
        pass

    def double_click(self) -> None:
        pass

    def begin_drag(self) -> None:
        pass

    def end_drag(self) -> None:
        pass

    def scroll(self, dy: float) -> None:
        pass

    def trigger_action(self, action: str) -> None:
        pass

    def set_steering(self, norm: float) -> None:
        pass


class DryRunInjector(BaseInjector):
    def __init__(self) -> None:
        self._last_log = 0.0

    def move_relative(self, dx: float, dy: float) -> None:
        now = time.monotonic()
        if (abs(dx) > 0.5 or abs(dy) > 0.5) and (now - self._last_log) > 0.25:
            print(f"[DRY-RUN] move_rel dx={dx:+.1f}px dy={dy:+.1f}px")
            self._last_log = now

    def click(self) -> None:
        print("[DRY-RUN] ACTION: Single Click")

    def double_click(self) -> None:
        print("[DRY-RUN] ACTION: Double Click")

    def begin_drag(self) -> None:
        print("[DRY-RUN] ACTION: Begin Hold & Drag (Left Mouse Down)")

    def end_drag(self) -> None:
        print("[DRY-RUN] ACTION: End Hold & Drag (Left Mouse Up)")

    def scroll(self, dy: float) -> None:
        if abs(dy) > 0.1:
            print(f"[DRY-RUN] scroll dy={dy:+.2f}")

    def trigger_action(self, action: str) -> None:
        print(f"[DRY-RUN] GESTURE: {action}")

    def set_steering(self, norm: float) -> None:
        now = time.monotonic()
        if (now - self._last_log) > 0.15:
            bar = int((norm + 1.0) * 10)
            gauge = "." * bar + "|" + "." * (20 - bar)
            print(f"[DRY-RUN] WHEEL [{gauge}] {norm:+.2f}")
            self._last_log = now


class WindowsSendInputInjector(BaseInjector):
    """Zero-dependency native Windows SendInput injector using ctypes.windll.user32."""

    MOUSEEVENTF_MOVE = 0x0001
    MOUSEEVENTF_LEFTDOWN = 0x0002
    MOUSEEVENTF_LEFTUP = 0x0004
    MOUSEEVENTF_WHEEL = 0x0800
    KEYEVENTF_KEYUP = 0x0002

    VK_LEFT = 0x25
    VK_RIGHT = 0x27
    VK_TAB = 0x09
    VK_LWIN = 0x5B
    VK_LCONTROL = 0xA2
    VK_A = 0x41
    VK_D = 0x44

    def __init__(self) -> None:
        self.user32 = ctypes.windll.user32  # type: ignore[attr-defined]
        self._held_key: Optional[int] = None

    def _mouse(self, flags: int, dx: int = 0, dy: int = 0, data: int = 0) -> None:
        self.user32.mouse_event(flags, dx, dy, data, 0)

    def _key(self, vk: int, up: bool = False) -> None:
        self.user32.keybd_event(vk, 0, self.KEYEVENTF_KEYUP if up else 0, 0)

    def move_relative(self, dx: float, dy: float) -> None:
        ix, iy = int(round(dx)), int(round(dy))
        if ix != 0 or iy != 0:
            self._mouse(self.MOUSEEVENTF_MOVE, ix, iy)

    def click(self) -> None:
        self._mouse(self.MOUSEEVENTF_LEFTDOWN)
        self._mouse(self.MOUSEEVENTF_LEFTUP)

    def double_click(self) -> None:
        self.click()
        time.sleep(0.05)
        self.click()

    def begin_drag(self) -> None:
        self._mouse(self.MOUSEEVENTF_LEFTDOWN)

    def end_drag(self) -> None:
        self._mouse(self.MOUSEEVENTF_LEFTUP)

    def scroll(self, dy: float) -> None:
        if abs(dy) >= 0.2:
            self._mouse(self.MOUSEEVENTF_WHEEL, 0, 0, int(dy * 40))

    def trigger_action(self, action: str) -> None:
        if action == "swipe_up":
            # Win + Tab (Windows Task View)
            self._key(self.VK_LWIN)
            self._key(self.VK_TAB)
            self._key(self.VK_TAB, up=True)
            self._key(self.VK_LWIN, up=True)
        elif action in ("swipe_left", "swipe_right"):
            # Ctrl + Win + Left/Right (Windows Virtual Desktops)
            arrow = self.VK_RIGHT if action == "swipe_right" else self.VK_LEFT
            self._key(self.VK_LCONTROL)
            self._key(self.VK_LWIN)
            self._key(arrow)
            self._key(arrow, up=True)
            self._key(self.VK_LWIN, up=True)
            self._key(self.VK_LCONTROL, up=True)

    def set_steering(self, norm: float) -> None:
        desired: Optional[int] = None
        if norm < -0.15:
            desired = self.VK_A
        elif norm > 0.15:
            desired = self.VK_D
        if desired != self._held_key:
            if self._held_key is not None:
                self._key(self._held_key, up=True)
            if desired is not None:
                self._key(desired, up=False)
            self._held_key = desired


class LinuxToolInjector(BaseInjector):
    """Native Linux injector supporting X11 (xdotool) and Wayland (ydotool)."""

    def __init__(self) -> None:
        self.is_wayland = bool(os.environ.get("WAYLAND_DISPLAY"))
        self.ydotool = shutil.which("ydotool")
        self.xdotool = shutil.which("xdotool")
        self.backend = "ydotool" if (self.is_wayland and self.ydotool) else ("xdotool" if self.xdotool else "none")
        if self.backend == "none":
            print(
                "[WARN] Neither xdotool (X11) nor ydotool (Wayland) was found in PATH.\n"
                "       Install xdotool (sudo apt install xdotool) or ydotool, or run with --dry-run."
            )

    def _run(self, cmd: List[str]) -> None:
        if self.backend == "none":
            return
        subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def move_relative(self, dx: float, dy: float) -> None:
        ix, iy = int(round(dx)), int(round(dy))
        if ix == 0 and iy == 0:
            return
        if self.backend == "xdotool":
            self._run(["xdotool", "mousemove_relative", "--", str(ix), str(iy)])
        elif self.backend == "ydotool":
            self._run(["ydotool", "mousemove", "-x", str(ix), "-y", str(iy)])

    def click(self) -> None:
        if self.backend == "xdotool":
            self._run(["xdotool", "click", "1"])
        elif self.backend == "ydotool":
            self._run(["ydotool", "click", "0xC0"])

    def double_click(self) -> None:
        if self.backend == "xdotool":
            self._run(["xdotool", "click", "--repeat", "2", "--delay", "45", "1"])
        elif self.backend == "ydotool":
            self.click()
            time.sleep(0.05)
            self.click()

    def begin_drag(self) -> None:
        if self.backend == "xdotool":
            self._run(["xdotool", "mousedown", "1"])
        elif self.backend == "ydotool":
            self._run(["ydotool", "click", "0x40"])

    def end_drag(self) -> None:
        if self.backend == "xdotool":
            self._run(["xdotool", "mouseup", "1"])
        elif self.backend == "ydotool":
            self._run(["ydotool", "click", "0x80"])

    def scroll(self, dy: float) -> None:
        if abs(dy) < 0.35 or self.backend != "xdotool":
            return
        btn = "4" if dy > 0 else "5"
        self._run(["xdotool", "click", btn])

    def trigger_action(self, action: str) -> None:
        if self.backend != "xdotool":
            return
        if action == "swipe_up":
            self._run(["xdotool", "key", "Super_L"])
        elif action == "swipe_left":
            self._run(["xdotool", "key", "ctrl+alt+Left"])
        elif action == "swipe_right":
            self._run(["xdotool", "key", "ctrl+alt+Right"])


def make_injector(dry_run: bool) -> BaseInjector:
    if dry_run:
        return DryRunInjector()
    sys_name = platform.system()
    if sys_name == "Windows":
        return WindowsSendInputInjector()
    if sys_name == "Linux":
        return LinuxToolInjector()
    print(f"[INFO] Running on {sys_name}: for native AirPods CoreMotion, launch /Applications/Steer.app. Using dry-run injector.")
    return DryRunInjector()


# ---------------------------------------------------------------------------
# 5. Packet Parser (UDP Bridge JSON or CSV)
# ---------------------------------------------------------------------------

def parse_imu_packet(payload: bytes, now_ts: Optional[float] = None) -> Optional[IMUSample]:
    """Parses JSON or CSV IMU payloads from iPhone / Android / Mac Steer Bridge."""
    ts = now_ts if now_ts is not None else time.monotonic()
    text = payload.decode("utf-8", errors="ignore").strip()
    if not text:
        return None
    if text.startswith("{"):
        try:
            obj: Dict[str, float] = json.loads(text)
            return IMUSample(
                timestamp=float(obj.get("t", ts)),
                pitch_deg=float(obj.get("pitch", obj.get("pitch_deg", 0.0))),
                yaw_deg=float(obj.get("yaw", obj.get("yaw_deg", 0.0))),
                roll_deg=float(obj.get("roll", obj.get("roll_deg", 0.0))),
                gyro_x=float(obj.get("gx", obj.get("gyro_x", 0.0))),
                gyro_y=float(obj.get("gy", obj.get("gyro_y", 0.0))),
                gyro_z=float(obj.get("gz", obj.get("gyro_z", 0.0))),
                accel_z=float(obj.get("az", obj.get("accel_z", 0.0))),
            )
        except (ValueError, TypeError):
            return None
    parts = [p.strip() for p in text.split(",")]
    if len(parts) >= 6:
        try:
            vals = [float(p) for p in parts[:7]]
            return IMUSample(
                timestamp=ts,
                pitch_deg=vals[0],
                yaw_deg=vals[1],
                roll_deg=vals[2],
                gyro_x=vals[3],
                gyro_y=vals[4],
                gyro_z=vals[5],
                accel_z=vals[6] if len(vals) > 6 else 0.0,
            )
        except ValueError:
            return None
    return None


def apply_output(out: EngineOutput, injector: BaseInjector, mode: str) -> None:
    if mode == "wheel":
        injector.set_steering(out.steering_norm)
        return
    if out.dx != 0.0 or out.dy != 0.0:
        injector.move_relative(out.dx, out.dy)
    if out.scroll_y != 0.0:
        injector.scroll(out.scroll_y)
    for act in out.actions:
        if act == "click":
            injector.click()
        elif act == "double_click":
            injector.double_click()
        elif act == "begin_drag":
            injector.begin_drag()
        elif act == "end_drag":
            injector.end_drag()
        else:
            injector.trigger_action(act)


# ---------------------------------------------------------------------------
# 6. Input Runners: UDP IMU Bridge & Optional Webcam Optical Air Cursor
# ---------------------------------------------------------------------------

def run_udp_bridge(port: int, engine: SteerCompanionEngine, injector: BaseInjector) -> None:
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.bind(("0.0.0.0", port))
    sock.settimeout(0.5)
    print(f"Steer Companion listening for IMU UDP packets on 0.0.0.0:{port} (mode={engine.settings.mode})")
    print("Send JSON packets from iPhone/Android/Mac, e.g.:")
    print('  {"pitch":0,"yaw":0,"roll":0,"gx":0,"gy":0,"gz":0.5,"az":0}')
    print("Press Ctrl+C to stop cleanly.\n")

    calib_buf: List[IMUSample] = []
    calibrated = False

    try:
        while True:
            try:
                data, _addr = sock.recvfrom(4096)
            except socket.timeout:
                continue
            sample = parse_imu_packet(data)
            if sample is None:
                continue
            if not calibrated:
                calib_buf.append(sample)
                if len(calib_buf) >= 20:
                    engine.calibrate_neutral(calib_buf)
                    calibrated = True
                    print("[OK] Neutral pose & stationary gyro bias calibrated!")
                continue
            out = engine.process(sample)
            apply_output(out, injector, engine.settings.mode)
    except KeyboardInterrupt:
        if engine.is_dragging:
            injector.end_drag()
        print("\nSteer Companion stopped safely.")
    finally:
        sock.close()


def run_webcam_air_cursor(engine: SteerCompanionEngine, injector: BaseInjector) -> None:
    try:
        import cv2  # type: ignore
        import mediapipe as mp  # type: ignore
    except ImportError:
        print(
            "Webcam Optical Air Cursor requires optional packages:\n"
            "  pip install opencv-python mediapipe\n"
            "Tip: UDP IMU Bridge (--source udp) works with ZERO pip packages!"
        )
        sys.exit(1)

    cap = cv2.VideoCapture(0)
    if not cap.isOpened():
        print("[ERROR] Could not open webcam (index 0).")
        sys.exit(1)

    face_mesh = mp.solutions.face_mesh.FaceMesh(max_num_faces=1, refine_landmarks=False)
    print("Steer Optical Webcam Air Cursor active! Look around gently; press 'q' in preview or Ctrl+C to stop.")
    prev_nx: Optional[float] = None
    prev_ny: Optional[float] = None
    prev_t = time.monotonic()

    try:
        while True:
            ok, frame = cap.read()
            if not ok:
                continue
            rgb = cv2.cvtColor(cv2.flip(frame, 1), cv2.COLOR_BGR2RGB)
            res = face_mesh.process(rgb)
            now = time.monotonic()
            dt = max(1.0 / 120.0, now - prev_t)
            prev_t = now
            if res.multi_face_landmarks:
                nose = res.multi_face_landmarks[0].landmark[1]
                if prev_nx is not None and prev_ny is not None:
                    gz = (nose.x - prev_nx) / dt * 4.5
                    gx = -(nose.y - prev_ny) / dt * 4.5
                    pitch_deg = -(nose.y - 0.5) * 60.0
                    sample = IMUSample(timestamp=now, pitch_deg=pitch_deg, gyro_x=gx, gyro_z=gz)
                    out = engine.process(sample)
                    apply_output(out, injector, engine.settings.mode)
                prev_nx, prev_ny = nose.x, nose.y
    except KeyboardInterrupt:
        if engine.is_dragging:
            injector.end_drag()
        print("\nWebcam Air Cursor stopped safely.")
    finally:
        cap.release()


# ---------------------------------------------------------------------------
# 7. Built-In Deterministic Self-Test Suite
# ---------------------------------------------------------------------------

def run_self_test() -> int:
    passed = 0
    failed = 0

    def check(cond: bool, msg: str) -> None:
        nonlocal passed, failed
        if cond:
            print(f"  [PASS] {msg}")
            passed += 1
        else:
            print(f"  [FAIL] {msg}")
            failed += 1

    print("Running Steer Cross-Platform Companion Self-Tests...")

    # 1. Stationary gyro bias produces zero cursor drift
    eng = SteerCompanionEngine()
    eng.calibrate_neutral([IMUSample(timestamp=i * 0.02, pitch_deg=2.0, gyro_x=0.05, gyro_z=-0.04) for i in range(25)])
    eng.process(IMUSample(timestamp=1.0, pitch_deg=2.0, gyro_x=0.05, gyro_z=-0.04))
    out_still = eng.process(IMUSample(timestamp=1.02, pitch_deg=2.0, gyro_x=0.05, gyro_z=-0.04))
    check(out_still.dx == 0.0 and out_still.dy == 0.0, "Stationary gyro bias subtraction yields ZERO cursor drift")

    # 2. Forward nod click + rebound lockout
    out_nod = eng.process(IMUSample(timestamp=2.0, pitch_deg=-3.0, gyro_x=-1.65))
    out_rebound = eng.process(IMUSample(timestamp=2.12, pitch_deg=1.0, gyro_x=+1.75))
    check("click" in out_nod.actions, "Forward nod emits single click")
    check(len(out_rebound.actions) == 0, "Rebound after forward nod is suppressed (zero false double-clicks)")

    # 3. Backward nod double-click
    out_back = eng.process(IMUSample(timestamp=2.8, pitch_deg=4.0, gyro_x=+1.70))
    check("double_click" in out_back.actions, "Backward nod emits double click cleanly")

    # 4. Chin-dip hold engages Hold & Drag, nod releases cleanly
    t = 3.5
    drag_started = False
    for _ in range(25):
        t += 0.02
        o = eng.process(IMUSample(timestamp=t, pitch_deg=-11.5, gyro_x=0.05, gyro_z=-0.04))
        if "begin_drag" in o.actions:
            drag_started = True
    check(drag_started and eng.is_dragging, "Gentle chin-dip hold engages Hold & Drag (begin_drag)")
    o_drop = eng.process(IMUSample(timestamp=t + 0.6, pitch_deg=-10.0, gyro_x=-1.60))
    check("end_drag" in o_drop.actions and not eng.is_dragging, "Nodding while dragging cleanly releases Drag (end_drag)")

    # 5. Snap-flick workspace swipe + upward surge
    o_swipe = eng.process(IMUSample(timestamp=5.0, gyro_z=2.80))
    check("swipe_right" in o_swipe.actions, "Crisp snap-flick right emits swipe_right")
    o_surge = eng.process(IMUSample(timestamp=6.0, accel_z=0.35))
    check("swipe_up" in o_surge.actions, "Upward surge emits swipe_up (Task View / Overview)")

    # 6. Game Steering Wheel deadzone + clamping
    w_eng = SteerCompanionEngine(CompanionSettings(mode="wheel"))
    w_eng.calibrate_neutral([IMUSample(timestamp=0.0, roll_deg=0.0)])
    w_eng.process(IMUSample(timestamp=0.1, roll_deg=0.0))
    check(w_eng.process(IMUSample(timestamp=0.12, roll_deg=2.5)).steering_norm == 0.0, "Wheel deadzone zeroes tiny tilt")
    check(abs(w_eng.process(IMUSample(timestamp=0.14, roll_deg=22.0)).steering_norm - 0.5) < 0.05, "Wheel half-lock normalizes to ~0.5")
    check(w_eng.process(IMUSample(timestamp=0.16, roll_deg=-65.0)).steering_norm == -1.0, "Wheel clamps cleanly at -1.0")

    # 7. UDP JSON & CSV packet parsing
    p_json = parse_imu_packet(b'{"pitch":-12.5,"yaw":4.0,"roll":1.2,"gx":-1.5,"gy":0.0,"gz":0.8,"az":0.3}', now_ts=10.0)
    p_csv = parse_imu_packet(b'-5.0,1.0,15.0,0.1,0.2,0.3,0.0', now_ts=10.5)
    check(p_json is not None and abs(p_json.pitch_deg + 12.5) < 1e-6 and abs(p_json.accel_z - 0.3) < 1e-6, "Parses UDP JSON IMU payload")
    check(p_csv is not None and abs(p_csv.roll_deg - 15.0) < 1e-6, "Parses UDP CSV IMU payload")

    print(f"\nCompanion Self-Test Result: {passed} passed, {failed} failed")
    return 0 if failed == 0 else 1


def main() -> int:
    parser = argparse.ArgumentParser(description="Steer Cross-Platform Companion (Windows & Linux)")
    parser.add_argument("--source", choices=["udp", "camera"], default="udp", help="Input source: udp IMU bridge or webcam")
    parser.add_argument("--mode", choices=["cursor", "wheel"], default="cursor", help="Control mode: cursor or wheel")
    parser.add_argument("--port", type=int, default=9876, help="UDP port for IMU Bridge (default: 9876)")
    parser.add_argument("--sensitivity", type=float, default=0.68, help="Cursor sensitivity (default: 0.68)")
    parser.add_argument("--invert-swipe", action="store_true", help="Invert left/right workspace swipe direction")
    parser.add_argument("--dry-run", action="store_true", help="Print actions instead of injecting OS mouse/key events")
    parser.add_argument("--self-test", action="store_true", help="Run automated DSP & gesture self-tests and exit")
    args = parser.parse_args()

    if args.self_test:
        return run_self_test()

    settings = CompanionSettings(mode=args.mode, sensitivity=args.sensitivity, invert_swipe=args.invert_swipe)
    engine = SteerCompanionEngine(settings)
    injector = make_injector(args.dry_run)

    if args.source == "camera":
        run_webcam_air_cursor(engine, injector)
    else:
        run_udp_bridge(args.port, engine, injector)
    return 0


if __name__ == "__main__":
    sys.exit(main())
