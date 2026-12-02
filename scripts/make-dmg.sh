#!/usr/bin/env bash
# Build OpenMic.app and package it as dist/OpenMic-<version>.dmg with a drag-to-Applications window.
# Needs Google Chrome to render the background image.
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
VERSION=$(grep -o 'CFBundleShortVersionString</key><string>[^<]*' mac/build.sh | sed 's/.*<string>//')
NAME="OpenMic"
DIST="$ROOT/dist"
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT

OPENMIC_PACKAGE=1 mac/build.sh
mkdir -p "$DIST" "$STAGE/src/.background"
mv mac/build/OpenMic.app "$STAGE/src/"
ln -s /Applications "$STAGE/src/Applications"
cp scripts/dmg/unlock.txt "$STAGE/src/Unlock OpenMic.txt"

# Background at 1x and 2x, combined into one TIFF so it stays sharp on Retina screens.
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
for s in 1 2; do
  "$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=$s \
    --window-size=660,520 --screenshot="$STAGE/bg$s.png" "file://$ROOT/scripts/dmg/background.html" >/dev/null 2>&1
done
tiffutil -cathidpicheck "$STAGE/bg1.png" "$STAGE/bg2.png" -out "$STAGE/src/.background/bg.tiff" >/dev/null

# Finder addresses the disk by name, so an open copy of an older DMG would get the layout.
for v in "/Volumes/$NAME"*; do [[ -d "$v" ]] && hdiutil detach -quiet -force "$v"; done
RW="$STAGE/rw.dmg"
hdiutil create -quiet -srcfolder "$STAGE/src" -volname "$NAME" -fs HFS+ -format UDRW -size 60m "$RW"
DEV=$(hdiutil attach -readwrite -noverify -noautoopen "$RW" | awk '/Apple_HFS/ {print $1}')
VOL="/Volumes/$NAME"

# Window layout. Finder asks once for Automation permission the first time.
osascript <<OSA
tell application "Finder"
  tell disk "$NAME"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set bounds of container window to {200, 120, 860, 668}
    set o to the icon view options of container window
    set arrangement of o to not arranged
    set icon size of o to 96
    set text size of o to 13
    set background picture of o to file ".background:bg.tiff"
    set position of item "OpenMic.app" of container window to {165, 165}
    set position of item "Applications" of container window to {495, 165}
    set position of item "Unlock OpenMic.txt" of container window to {560, 392}
    -- Out of view for people whose Finder shows hidden files.
    try
      set position of item ".background" of container window to {900, 900}
    end try
    update without registering applications
    delay 1
    close
  end tell
end tell
OSA
rm -rf "$VOL/.fseventsd"
chmod -Rf go-w "$VOL" || true
sync
hdiutil detach -quiet "$DEV"

OUT="$DIST/$NAME-$VERSION.dmg"
rm -f "$OUT"
hdiutil convert -quiet "$RW" -format UDZO -imagekey zlib-level=9 -o "$OUT"
echo "$OUT"
