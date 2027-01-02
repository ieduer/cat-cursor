#!/bin/zsh
# Fail-closed distribution gate. Does not alter the security policy or the file.
set -euo pipefail
[[ $# -eq 1 && -d "$1" ]] || { echo "Usage: check-notarized-release.sh APP_BUNDLE" >&2; exit 2; }
APP="${1:A}"
BIN="$APP/Contents/MacOS/CatCursor"
[[ -f "$BIN" ]] || { echo "Missing executable" >&2; exit 2; }
[[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Contents/Info.plist")" == local.catcursor ]] || { echo "Unexpected bundle identifier" >&2; exit 2; }
lipo "$BIN" -verify_arch arm64
lipo "$BIN" -verify_arch x86_64
codesign --verify --deep --strict --verbose=2 "$APP"
META="$(codesign -dvvv "$APP" 2>&1)"
[[ "$META" == *"Authority=Developer ID Application:"* && "$META" == *"(runtime)"* && "$META" == *"Timestamp="* && "$META" != *"Signature=adhoc"* ]] || {
    echo "FAIL: missing Developer ID Application, Hardened Runtime or secure timestamp. Not a public distribution build." >&2; exit 3
}
xcrun stapler validate "$APP"
spctl --assess --type execute --verbose=4 "$APP"
# The macOS 14+ distribution check catches further local policy problems when available.
if command -v syspolicy_check >/dev/null 2>&1; then
    syspolicy_check distribution "$APP"
fi
echo "PASS: universal Developer ID + hardened runtime + stapled notarization + local Gatekeeper assessment."
