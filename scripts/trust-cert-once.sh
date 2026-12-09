#!/usr/bin/env bash
set -euo pipefail

TMP_CERT="$(mktemp /tmp/steer_local_dev.XXXXXX.pem)"
trap 'rm -f "$TMP_CERT"' EXIT

echo "1/3 Exporting Steer Local Dev certificate from login keychain..."
security find-certificate -c "Steer Local Dev" -p "$HOME/Library/Keychains/login.keychain-db" > "$TMP_CERT"

echo "2/3 Marking Steer Local Dev as Trusted for Code Signing (approve Touch ID / password prompt)..."
security add-trusted-cert -r trustRoot -p codeSign -k "$HOME/Library/Keychains/login.keychain-db" "$TMP_CERT"

echo "3/3 Verifying valid trusted signing identity..."
security find-identity -v -p codesigning

echo ""
echo "Done! Now clear any old ad-hoc entry once and re-add /Applications/Steer.app in Accessibility:"
echo "  tccutil reset Accessibility com.chucklee.steer"
echo "After that single approval, Accessibility will stay permanently granted across future rebuilds."
