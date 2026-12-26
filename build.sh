#!/bin/zsh
# --local DIR builds for this Mac in a fresh directory, without zipping or installing.
set -euo pipefail
cd "$(dirname "$0")"
mode="${1:-install}"
case "$mode" in
  --local) [[ $# == 2 ]] || { echo "Usage: ./build.sh --local NEW_DIRECTORY" >&2; exit 2; }
           out="$2"; mkdir -- "$out" ;;
  install|--no-install) out=build; rm -rf build ;;
  *) echo "Usage: ./build.sh [--no-install | --local NEW_DIRECTORY]" >&2; exit 2 ;;
esac
APP="$out/Cat Cursor.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$out/Cat.iconset"
if [[ "$mode" == --local ]]; then
  swiftc -O -wmo -target "$(uname -m)-apple-macos14.0" -o "$APP/Contents/MacOS/CatCursor" Sources/*.swift
else
  # Distribution builds support both Apple Silicon and Intel.
  pids=()
  for arch in arm64 x86_64; do
    swiftc -O -wmo -target $arch-apple-macos14.0 -o build/CatCursor-$arch Sources/*.swift & pids+=($!)
  done
  for p in $pids; do wait $p; done
  lipo -create build/CatCursor-arm64 build/CatCursor-x86_64 -output "$APP/Contents/MacOS/CatCursor"
fi

pids=()
for s in 16 32 128 256 512; do
  "$APP/Contents/MacOS/CatCursor" --icon $s "$out/Cat.iconset/icon_${s}x${s}.png" & pids+=($!)
  "$APP/Contents/MacOS/CatCursor" --icon $((s*2)) "$out/Cat.iconset/icon_${s}x${s}@2x.png" & pids+=($!)
done
for p in $pids; do wait $p; done
iconutil -c icns -o "$APP/Contents/Resources/Cat.icns" "$out/Cat.iconset"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Cat Cursor</string>
    <key>CFBundleDisplayName</key><string>Cat Cursor</string>
    <key>CFBundleIdentifier</key><string>local.catcursor</string>
    <key>CFBundleExecutable</key><string>CatCursor</string>
    <key>CFBundleIconFile</key><string>Cat</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.4.7</string>
    <key>CFBundleVersion</key><string>16</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
cp -R Sounds "$APP/Contents/Resources/"
mkdir "$APP/Contents/Resources/Beasts"
cp Beasts/*-icon.webp Beasts/*-skin.webp Beasts/*.mesh "$APP/Contents/Resources/Beasts/"
codesign --force --deep --sign - -r='designated => identifier "local.catcursor"' "$APP"
codesign --verify --deep --strict "$APP"
[[ "$mode" == --local ]] && { echo "Built: $APP"; exit 0; }
ditto -c -k --keepParent "$APP" build/Cat-Cursor.zip
[[ "$mode" == "--no-install" ]] && { echo "Built: build/Cat-Cursor.zip"; exit 0; }
mkdir -p ~/Applications
if [[ -e ~/Applications/"Cat Cursor.app" || -L ~/Applications/"Cat Cursor.app" ]]; then
  echo "Quit Cat Cursor and move the existing app aside before installing the new build." >&2
  exit 1
fi
cp -R "$APP" ~/Applications/
echo "Installed: ~/Applications/Cat Cursor.app"
