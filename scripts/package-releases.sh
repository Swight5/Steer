#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:-v1.0.0}"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist/$VERSION"

cd "$ROOT_DIR"
rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR"

echo "=== 1/5 Building macOS Apple Silicon (arm64) release binary ==="
swift build -c release --arch arm64 --product Steer
ARM_RAW="$(swift build -c release --arch arm64 --show-bin-path)/Steer"
ARM_BIN="$DIST_DIR/Steer-arm64-bin"
cp "$ARM_RAW" "$ARM_BIN"
lipo -info "$ARM_BIN"

echo "=== 2/5 Building macOS Intel (x86_64) release binary ==="
swift build -c release --arch x86_64 --product Steer
X86_RAW="$(swift build -c release --arch x86_64 --show-bin-path)/Steer"
X86_BIN="$DIST_DIR/Steer-x86_64-bin"
cp "$X86_RAW" "$X86_BIN"
lipo -info "$X86_BIN"

package_mac_app() {
  local LABEL="$1"
  local BIN_SRC="$2"
  local STAGE="$DIST_DIR/stage-$LABEL"
  local APP_DIR="$STAGE/Steer.app"
  local ZIP_OUT="$DIST_DIR/Steer-${VERSION}-${LABEL}.zip"

  rm -rf "$STAGE"
  mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
  cp "$BIN_SRC" "$APP_DIR/Contents/MacOS/Steer"
  cp "$ROOT_DIR/Resources/Info.plist" "$APP_DIR/Contents/Info.plist"
  cp "$ROOT_DIR/Resources/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"
  chmod +x "$APP_DIR/Contents/MacOS/Steer"

  # Ad-hoc sign public release bundles so any Mac can run after Gatekeeper approval
  codesign --force --deep --sign - --identifier "com.chucklee.steer" "$APP_DIR"

  cp "$ROOT_DIR/README.md" "$STAGE/README.md"
  cp "$ROOT_DIR/LICENSE" "$STAGE/LICENSE"
  cp "$ROOT_DIR/docs/CROSS_PLATFORM_GUIDE.md" "$STAGE/INSTALL-GUIDE.md"

  (cd "$STAGE" && ditto -c -k --sequesterRsrc --keepParent "Steer.app" "$ZIP_OUT")
  rm -rf "$STAGE"
  echo "Packaged: $ZIP_OUT"
}

echo "=== 3/5 Packaging Apple Silicon, Intel & Universal macOS Releases ==="
package_mac_app "macOS-AppleSilicon-arm64" "$ARM_BIN"
package_mac_app "macOS-Intel-x86_64" "$X86_BIN"

UNI_BIN="$DIST_DIR/Steer-universal-bin"
lipo -create "$ARM_BIN" "$X86_BIN" -output "$UNI_BIN"
lipo -info "$UNI_BIN"
package_mac_app "macOS-Universal" "$UNI_BIN"
rm -f "$ARM_BIN" "$X86_BIN" "$UNI_BIN"

echo "=== 4/5 Packaging Windows & Linux Companion Releases ==="
WIN_STAGE="$DIST_DIR/steer-windows-companion"
mkdir -p "$WIN_STAGE"
cp "$ROOT_DIR/platforms/cross-platform/steer_companion.py" "$WIN_STAGE/"
cp "$ROOT_DIR/platforms/cross-platform/Launch-Steer-Windows.bat" "$WIN_STAGE/"
cp "$ROOT_DIR/platforms/cross-platform/requirements-optional.txt" "$WIN_STAGE/"
cp "$ROOT_DIR/docs/CROSS_PLATFORM_GUIDE.md" "$WIN_STAGE/WINDOWS-GUIDE.md"
cp "$ROOT_DIR/docs/GESTURE_GUIDE.md" "$WIN_STAGE/GESTURE-GUIDE.md"
cp "$ROOT_DIR/docs/HARDWARE_GUIDE.md" "$WIN_STAGE/HARDWARE-GUIDE.md"
cp "$ROOT_DIR/LICENSE" "$WIN_STAGE/"
(cd "$DIST_DIR" && zip -qr "Steer-${VERSION}-Windows-Companion.zip" "steer-windows-companion")
rm -rf "$WIN_STAGE"

LIN_STAGE="$DIST_DIR/steer-linux-companion"
mkdir -p "$LIN_STAGE"
cp "$ROOT_DIR/platforms/cross-platform/steer_companion.py" "$LIN_STAGE/"
cp "$ROOT_DIR/platforms/cross-platform/steer-linux.sh" "$LIN_STAGE/"
cp "$ROOT_DIR/platforms/cross-platform/steer.desktop" "$LIN_STAGE/"
cp "$ROOT_DIR/platforms/cross-platform/requirements-optional.txt" "$LIN_STAGE/"
cp "$ROOT_DIR/docs/CROSS_PLATFORM_GUIDE.md" "$LIN_STAGE/LINUX-GUIDE.md"
cp "$ROOT_DIR/docs/GESTURE_GUIDE.md" "$LIN_STAGE/GESTURE-GUIDE.md"
cp "$ROOT_DIR/docs/HARDWARE_GUIDE.md" "$LIN_STAGE/HARDWARE-GUIDE.md"
cp "$ROOT_DIR/LICENSE" "$LIN_STAGE/"
chmod +x "$LIN_STAGE/steer_companion.py" "$LIN_STAGE/steer-linux.sh"
(cd "$DIST_DIR" && tar -czf "Steer-${VERSION}-Linux-Companion.tar.gz" "steer-linux-companion")
rm -rf "$LIN_STAGE"

echo "=== 5/5 Generating SHA256SUMS.txt ==="
(cd "$DIST_DIR" && shasum -a 256 Steer-${VERSION}-* > SHA256SUMS.txt)
ls -lh "$DIST_DIR"
cat "$DIST_DIR/SHA256SUMS.txt"
