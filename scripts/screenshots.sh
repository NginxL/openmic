#!/usr/bin/env bash
# Regenerates docs/screenshots with sample data. Your real history is backed up and restored.
set -euo pipefail
cd "$(dirname "$0")/.."
H="$HOME/Library/Application Support/openmic/history.json"
BACKUP=$(mktemp)
pkill -x OpenMic || true
sleep 0.5
mkdir -p "$(dirname "$H")"
[[ -f "$H" ]] && cp "$H" "$BACKUP"
# Preferences too, so the Settings shot shows defaults and your choices come back after.
PREFS=$(mktemp).plist
defaults export local.openmic "$PREFS" 2>/dev/null || true
restore() {
  if [[ -s "$BACKUP" ]]; then cp "$BACKUP" "$H"; else rm -f "$H"; fi; chmod 600 "$H" 2>/dev/null || true; rm -f "$BACKUP"
  if [[ -s "$PREFS" ]]; then defaults import local.openmic "$PREFS"; fi; rm -f "$PREFS"
}
trap restore EXIT
python3 scripts/sample-history.py "$H"
for k in appearance hotkey sounds showPill showStartingPill notchIsland pillWithIsland islandOnExternal pillPosition autoPaste restoreClipboard maxMinutes escDuringTranscribing enterStops zoom; do
  defaults delete local.openmic "$k" 2>/dev/null || true
done
OPENMIC_SNAPSHOTS="$PWD/docs/screenshots" "$HOME/Applications/OpenMic.app/Contents/MacOS/OpenMic" 2>/dev/null | grep wrote
