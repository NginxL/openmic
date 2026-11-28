#!/usr/bin/env bash
# Build Dictate.app into mac/build/.
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release
APP=build/Dictate.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/Dictate "$APP/Contents/MacOS/Dictate"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Dictate</string>
  <key>CFBundleIdentifier</key><string>local.chatgpt-dictate</string>
  <key>CFBundleExecutable</key><string>Dictate</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.2.0</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
echo "built $APP"
