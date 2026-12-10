@echo off
title Steer Cross-Platform Companion (Windows)
echo ============================================================
echo   STEER COMPANION FOR WINDOWS (x64 / ARM64)
echo   Air Cursor, Hold ^& Drag, Racing Wheel ^& UDP IMU Bridge
echo ============================================================
echo.
where python >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Python 3.9+ was not found in PATH.
    echo Download Python from https://www.python.org/downloads/windows/
    pause
    exit /b 1
)
echo Select mode:
echo   1) Air Cursor via UDP IMU Bridge (iPhone / Android / Mac AirPods Bridge, port 9876)
echo   2) Game Racing Steering Wheel via UDP IMU Bridge (port 9876)
echo   3) Optical Webcam Air Cursor (requires opencv-python + mediapipe)
echo   4) Run Automated DSP ^& Gesture Self-Test
echo.
set /p choice=Enter 1-4 [default 1]: 
if "%choice%"=="2" (
    python "%~dp0steer_companion.py" --source udp --mode wheel --port 9876
) else if "%choice%"=="3" (
    python "%~dp0steer_companion.py" --source camera --mode cursor
) else if "%choice%"=="4" (
    python "%~dp0steer_companion.py" --self-test
) else (
    python "%~dp0steer_companion.py" --source udp --mode cursor --port 9876
)
pause
