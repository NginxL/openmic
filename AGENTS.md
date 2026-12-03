# AGENTS.md

Guide for coding agents. Humans start with README.md.

## What this is
Free push-to-talk dictation for macOS. A Swift menu bar app owns the hotkey, the status pill, pasting and history. A Chrome extension drives ChatGPT's dictation button in a pinned tab and returns the transcript. They talk over a WebSocket on 127.0.0.1:47321.

## Map
- `extension/selectors.js`: every ChatGPT DOM selector. A ChatGPT UI change almost always needs a fix here alone.
- `extension/content.js`: clicks start, stop and cancel, reads the transcript from the composer.
- `extension/background.js`: WebSocket client, tab handling, rate limits.
- `mac/Sources/OpenMic/Controller.swift`: state machine (idle, starting, recording, transcribing). Start here for behavior changes.
- `Bridge.swift`: WebSocket server. Pins the first extension origin. `Hotkey.swift`: key monitor. `Paster.swift`: clipboard and Cmd+V.
- `Overlay.swift`: floating pill. `Views.swift`: panel and History. `Settings.swift`: preferences, `Key` and `Prefs`.
- `Onboarding.swift`: first-run setup window with live checks, and the copy of the bundled extension in `~/Library/Application Support/openmic/Chrome Extension`.
- `Store.swift`: history JSON and stats. `Snapshots.swift`: README screenshot mode.

## Protocol
App to extension: `{cmd: start|stop|cancel, sid}`. Extension to app: `{event: opening|recording|transcribing|done|cancelled|error, sid, text?, message?}`, plus `hello`, `hotkey` and `ping` without sid. The app drops events whose sid does not match the current session.

## Commands
- `mac/build.sh`: build, sign with "OpenMic Local", install to `~/Applications/OpenMic.app`. Run `mac/make-cert.sh` once per machine first.
- `scripts/make-dmg.sh`: build `dist/OpenMic-<version>.dmg` with the drag-to-Applications window. Finder asks once for Automation access.
- `scripts/get.sh`: the curl one-line installer users run. It reads the newest release's DMG.
- `scripts/screenshots.sh`: regenerate `docs/screenshots` with sample data.
- Check JS with `node --check extension/*.js`. Run unit tests with `(cd mac && swift test)`. They cover the Dictionary rules in `Replacements.swift` only, so also verify with one real dictation.

## Gotchas
- After an extension change, the owner must click reload in `chrome://extensions` and reload the ChatGPT tab. Say so.
- Keep exactly one app copy at `~/Applications`. `build.sh` deletes `mac/build/OpenMic.app` for that reason. Two copies fight over the port.
- Signing with an ad-hoc signature resets macOS permissions. Always use `build.sh`.
- The owner's real history is in `~/Library/Application Support/openmic/history.json`. Never read it into commits or screenshots.
- `SEL.never` must keep voice mode and send from matching.
- Public repo: no personal data, keys or local paths in commits.

## Releases
1. In a PR, bump the version in `mac/build.sh` and `extension/manifest.json`, and move CHANGELOG "Unreleased" to `## [X.Y.Z] - date`.
2. After the owner merges it: `git checkout main && git pull`, then `scripts/release.sh X.Y.Z`. It checks the versions, builds the DMG and the extension zip, tags and creates a pre-release with both. `scripts/get.sh` and the website read the newest release's DMG.
