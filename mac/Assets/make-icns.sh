#!/usr/bin/env bash
# Builds Assets/AppIcon.icns from make-icon.swift.
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
swift make-icon.swift "$tmp/icon.png"
set_dir="$tmp/AppIcon.iconset"; mkdir "$set_dir"
for s in 16 32 128 256 512; do
  sips -z $s $s "$tmp/icon.png" --out "$set_dir/icon_${s}x${s}.png" >/dev/null
  d=$((s*2)); sips -z $d $d "$tmp/icon.png" --out "$set_dir/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$set_dir" -o AppIcon.icns
cp "$tmp/icon.png" icon-1024.png
echo "wrote Assets/AppIcon.icns"
