#!/usr/bin/env bash
# Regenerates docs/screenshots with sample data. Your real history is backed up and restored.
set -euo pipefail
cd "$(dirname "$0")/.."
H="$HOME/Library/Application Support/chatgpt-dictate/history.json"
BACKUP=$(mktemp)
pkill -x Dictate || true
sleep 0.5
mkdir -p "$(dirname "$H")"
[[ -f "$H" ]] && cp "$H" "$BACKUP"
restore() { if [[ -s "$BACKUP" ]]; then cp "$BACKUP" "$H"; else rm -f "$H"; fi; chmod 600 "$H" 2>/dev/null || true; rm -f "$BACKUP"; }
trap restore EXIT
python3 scripts/sample-history.py "$H"
DICTATE_SNAPSHOTS="$PWD/docs/screenshots" "$HOME/Applications/Dictate.app/Contents/MacOS/Dictate" 2>/dev/null | grep wrote
