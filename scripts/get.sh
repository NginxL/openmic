#!/bin/sh
# One-line install of the latest OpenMic release:
#   curl -fsSL https://raw.githubusercontent.com/oddvectors/openmic/main/scripts/get.sh | sh
# Downloads the DMG, copies OpenMic.app into /Applications and opens it.
# Files fetched with curl carry no quarantine flag, so macOS does not block the first launch.
set -eu

REPO="oddvectors/openmic"
DEST="/Applications/OpenMic.app"
# Keep a source build's location, so two copies never fight over the port.
[ -d "$HOME/Applications/OpenMic.app" ] && DEST="$HOME/Applications/OpenMic.app"

say() { printf '\033[1;35m==>\033[0m %s\n' "$1"; }
die() { printf 'error: %s\n' "$1" >&2; exit 1; }

[ "$(uname -s)" = Darwin ] || die "OpenMic runs on macOS only."
[ "$(uname -m)" = arm64 ] || die "OpenMic builds are for Apple Silicon Macs. Build from source on Intel: https://github.com/$REPO"
major=$(sw_vers -productVersion | cut -d. -f1)
[ "$major" -ge 14 ] || die "OpenMic needs macOS 14 or later."

say "Finding the latest release"
url=$(curl -fsSL "https://api.github.com/repos/$REPO/releases?per_page=1" \
  | grep -o '"browser_download_url": *"[^"]*\.dmg"' | head -1 | sed 's/.*"\(http[^"]*\)"/\1/')
[ -n "$url" ] || die "No DMG found in the latest release."

tmp=$(mktemp -d)
mnt="$tmp/mnt"
cleanup() { hdiutil detach -quiet "$mnt" 2>/dev/null || true; rm -rf "$tmp"; }
trap cleanup EXIT

say "Downloading $(basename "$url")"
curl -fL --progress-bar -o "$tmp/OpenMic.dmg" "$url"

mkdir -p "$mnt"
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$mnt" "$tmp/OpenMic.dmg"

say "Installing to $DEST"
pkill -x OpenMic 2>/dev/null && sleep 1 || true
rm -rf "$DEST"
cp -R "$mnt/OpenMic.app" "$DEST"

say "Opening OpenMic. The setup window walks you through the rest."
open "$DEST"
