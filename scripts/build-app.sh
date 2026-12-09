#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

CONFIG="${1:-release}"
if [[ "$CONFIG" == "release" ]]; then
    swift build -c release
    BIN_PATH="$(swift build -c release --show-bin-path)/Steer"
else
    swift build
    BIN_PATH="$(swift build --show-bin-path)/Steer"
fi

APP_DIR="$ROOT_DIR/build/Steer.app"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/Steer"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_DIR/Contents/Info.plist"
if [[ -f "$ROOT_DIR/Resources/AppIcon.icns" ]]; then
    cp "$ROOT_DIR/Resources/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"
fi
chmod +x "$APP_DIR/Contents/MacOS/Steer"

# Install directly into /Applications/Steer.app (single copy, no duplicate bundle!)
INSTALL_DIR="/Applications/Steer.app"
rm -rf "$INSTALL_DIR"
mv "$APP_DIR" "$INSTALL_DIR"

# Sign with VALID & TRUSTED persistent identity using Apple's native designated requirement!
CERT_HASH="$(security find-identity -v -p codesigning 2>/dev/null | awk '/Steer Local Dev/{print $2; exit}')"
if [[ -n "$CERT_HASH" ]]; then
    codesign --force --deep --sign "$CERT_HASH" "$INSTALL_DIR"
    echo "Signed with VALID persistent identity Steer Local Dev ($CERT_HASH): $INSTALL_DIR"
else
    codesign --force --deep --sign - --identifier "com.chucklee.steer" "$INSTALL_DIR"
    echo "Signed ad-hoc (fallback — run scripts/trust-cert-once.sh for permanent trust): $INSTALL_DIR"
fi
