#!/usr/bin/env bash
# Build OpenMic.app into mac/build/.
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release
APP=build/OpenMic.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp .build/release/OpenMic "$APP/Contents/MacOS/OpenMic"
# The app installs the extension from here on first run.
cp -R ../extension "$APP/Contents/Resources/extension"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>OpenMic</string>
  <key>CFBundleIdentifier</key><string>local.openmic</string>
  <key>CFBundleExecutable</key><string>OpenMic</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.8.0</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>NSAppleEventsUsageDescription</key><string>OpenMic opens Chrome's extensions page during setup.</string>
  <key>NSMicrophoneUsageDescription</key><string>OpenMic reads your mic level to draw the live waveform. Audio is not stored.</string>
</dict></plist>
PLIST
# Stable identity keeps Accessibility and mic permissions across rebuilds. Run make-cert.sh once.
ID=$(security find-identity -p codesigning | awk '/"OpenMic Local"|"Dictate Local"/ {print $2; exit}')
codesign --force --sign "${ID:--}" "$APP"
[[ -z "$ID" ]] && echo "warning: ad-hoc signed, run make-cert.sh so permissions survive rebuilds"

# Packaging stops here and keeps the app in mac/build/ (see scripts/make-dmg.sh).
if [[ "${OPENMIC_PACKAGE:-}" == 1 ]]; then echo "built $PWD/$APP"; exit 0; fi

# Install to a fixed path so macOS keeps one permission entry.
DEST="$HOME/Applications/OpenMic.app"
mkdir -p "$HOME/Applications"
pkill -x OpenMic || true
pkill -x Dictate || true
sleep 0.5
rm -rf "$DEST"
# Remove the pre-rename app so two copies never fight over the port.
rm -rf "$HOME/Applications/Dictate.app"
cp -R "$APP" "$DEST"
# Only one copy on disk, so Spotlight and Finder never launch a second instance.
rm -rf "$APP"
echo "installed $DEST"
