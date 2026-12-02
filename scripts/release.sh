#!/usr/bin/env bash
# Publish a GitHub release with the DMG and the extension zip.
# Usage: scripts/release.sh 0.7.0
# Run on an up-to-date main after the version bump PR is merged. It checks that
# mac/build.sh, extension/manifest.json and CHANGELOG.md all name the version.
# It runs locally, not in CI, so the app is signed with the stable "OpenMic Local"
# identity and macOS keeps users' permissions across updates.
set -euo pipefail
cd "$(dirname "$0")/.."
V="${1:?usage: release.sh <version>, for example 0.7.0}"
TAG="v$V"

die() { echo "error: $1" >&2; exit 1; }
[[ "$(git branch --show-current)" == main ]] || die "switch to main first"
git fetch -q origin
[[ -z "$(git status --porcelain)" ]] || die "working tree has changes"
[[ "$(git rev-parse HEAD)" == "$(git rev-parse origin/main)" ]] || die "main is not in sync with origin/main"
git rev-parse -q --verify "refs/tags/$TAG" >/dev/null && die "tag $TAG already exists"
grep -q "CFBundleShortVersionString</key><string>$V<" mac/build.sh || die "mac/build.sh does not say $V"
grep -q "\"version\": \"$V\"" extension/manifest.json || die "extension/manifest.json does not say $V"
grep -q "^## \[$V\]" CHANGELOG.md || die "CHANGELOG.md has no [$V] section"

scripts/make-dmg.sh
DMG="dist/OpenMic-$V.dmg"
EXT="dist/openmic-extension-$V.zip"
rm -f "$EXT"
(cd extension && zip -qr "../$EXT" . -x '.*')

# Release notes are the CHANGELOG section for this version.
NOTES=$(mktemp)
awk -v v="$V" '$0 ~ "^## \\[" v "\\]" {on=1; next} /^## \[/ {on=0} on' CHANGELOG.md > "$NOTES"
cat >> "$NOTES" <<MD

### Install
Download **OpenMic-$V.dmg**, drag OpenMic into Applications, then unlock it (required, OpenMic is not notarized):
\`\`\`
xattr -dr com.apple.quarantine /Applications/OpenMic.app
\`\`\`
Or install with one line, no unlock needed:
\`\`\`
curl -fsSL https://raw.githubusercontent.com/oddvectors/openmic/main/scripts/get.sh | sh
\`\`\`
The app includes the Chrome extension, and its setup window walks you through the rest. The extension zip is only for loading it by hand.
MD

git tag -a "$TAG" -m "OpenMic $V"
git push -q origin "$TAG"
gh release create "$TAG" "$DMG" "$EXT" --prerelease --title "OpenMic $V" --notes-file "$NOTES"
rm -f "$NOTES"
