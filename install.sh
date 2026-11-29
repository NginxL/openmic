#!/usr/bin/env bash
# One-shot setup on a new Mac: signing identity, build, install, launch.
set -euo pipefail
cd "$(dirname "$0")"
xcode-select -p >/dev/null 2>&1 || { echo "Install Xcode Command Line Tools first: xcode-select --install"; exit 1; }
mac/make-cert.sh
mac/Assets/make-icns.sh >/dev/null
mac/build.sh
open "$HOME/Applications/OpenMic.app"
cat <<MSG

OpenMic is installed and running. Finish in Chrome:
  1. chrome://extensions → Developer mode on → Load unpacked → $(pwd)/extension
  2. Open chatgpt.com, log in, pin the tab, click the mic once → Always allow.
  3. Grant Accessibility when macOS asks (or click Grant in the OpenMic panel).
MSG
