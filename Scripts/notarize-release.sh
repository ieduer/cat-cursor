#!/bin/zsh
# Build in a fresh directory, sign with a locally authorized Developer ID,
# notarize and staple, then verify a fresh extracted archive.
# No certificate, app password or API key is passed on the command line or saved in git.
set -euo pipefail
ROOT="${0:A:h:h}"
cd "$ROOT"
fail() { echo "NOT RELEASED: $*" >&2; exit 2; }
[[ $# -eq 1 ]] || fail "Usage: CATCURSOR_DEVELOPER_ID_SHA1=<certificate fingerprint> CATCURSOR_NOTARY_PROFILE=<existing Keychain profile> Scripts/notarize-release.sh NEW_DIRECTORY"
OUT="${1:A}"
[[ ! -e "$OUT" ]] || fail "Output directory must not exist"
ID="${CATCURSOR_DEVELOPER_ID_SHA1:-}"
PROFILE="${CATCURSOR_NOTARY_PROFILE:-}"
[[ -n "$ID" && -n "$PROFILE" ]] || fail "An existing Developer ID Application identity and notarytool Keychain profile are required."
[[ "$ID" =~ '^[[:xdigit:]]{40}$' ]] || fail "Set the exact 40-hex Developer ID Application certificate fingerprint, not a password."
security find-identity -v -p codesigning | grep -F "$ID" | grep -q 'Developer ID Application:' || fail "No matching valid Developer ID Application identity with private key."
xcrun --find notarytool >/dev/null; xcrun --find stapler >/dev/null
# Verify the named Keychain profile is actually authorized before the build.
xcrun notarytool history --keychain-profile "$PROFILE" --output-format json >/dev/null || fail "Notarytool profile could not be authenticated."
mkdir -m700 "$OUT"
"$ROOT/build.sh" --package "$OUT/build"
APP="$OUT/build/Cat Cursor.app"
BIN="$APP/Contents/MacOS/CatCursor"
lipo "$BIN" -verify_arch arm64
lipo "$BIN" -verify_arch x86_64
# This app has a single executable. If nested executable code is added later,
# sign the nested code explicitly, deepest-first, instead of using --deep to sign.
[[ "$(find "$APP/Contents" -type f -perm -111 -print | wc -l | tr -d ' ')" == 1 ]] || fail "Nested executable detected; add an explicit signing plan."
codesign --force --sign "$ID" --options runtime --timestamp "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"
META="$(codesign -dvvv "$APP" 2>&1)"
[[ "$META" == *"Authority=Developer ID Application:"* && "$META" == *"(runtime)"* && "$META" == *"Timestamp="* ]] || fail "Expected Developer ID + runtime + secure timestamp."
# Isolate local logic checks without starting the user's cursor or editing user styles.
mkdir -m700 "$OUT/test-settings"
CATCURSOR_DIR="$OUT/test-settings" "$BIN" --logictest > "$OUT/logictest.txt"
ditto -c -k --keepParent "$APP" "$OUT/submission.zip"
xcrun notarytool submit "$OUT/submission.zip" --keychain-profile "$PROFILE" --wait --output-format json > "$OUT/notary-receipt.json" || fail "Apple submission failed; inspect receipt."
[[ "$(plutil -extract status raw -o - "$OUT/notary-receipt.json")" == Accepted ]] || fail "Apple did not Accept the submission. Retrieve the notary log using its submission ID."
xcrun stapler staple "$APP"
"$ROOT/Scripts/check-notarized-release.sh" "$APP"
# Make a new archive after stapling, not the un-stapled submission archive.
ditto -c -k --keepParent "$APP" "$OUT/Cat-Cursor-Mac-universal.zip"
mkdir "$OUT/readback"
ditto -x -k "$OUT/Cat-Cursor-Mac-universal.zip" "$OUT/readback"
"$ROOT/Scripts/check-notarized-release.sh" "$OUT/readback/Cat Cursor.app"
cmp "$BIN" "$OUT/readback/Cat Cursor.app/Contents/MacOS/CatCursor"
(cd "$OUT" && shasum -a 256 Cat-Cursor-Mac-universal.zip > SHA256SUMS.txt && shasum -a 256 -c SHA256SUMS.txt)
echo "Verified notarized release candidate: $OUT/Cat-Cursor-Mac-universal.zip"
echo "Before publication: launch the quarantined download on an independent supported Mac and confirm input, UI, startup, quit and native pointer recovery."
