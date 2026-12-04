# Changelog

All notable changes are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added
- Optional "Remove filler words" setting, off by default, removes whole-word "um", "uh", "erm" and "uhm" before a transcript is pasted and saved.

## [0.8.0] - 2026-12-02

### Added
- Zoom for the main window: ⌘= and ⌘− step from 80% to 150% in 10% steps, ⌘0 returns to 100%. A toast shows the level with a Reset button. The level is remembered. Also in the View menu.
- Undo after deleting a transcript. A toast offers Undo, or ⌘Z, for 6 seconds.
- Setting "Enter stops and pastes", off by default. While recording, Return stops and pastes, and the app you type in does not receive it. Shift+Return and other modified Returns pass through.
- A Clear menu above the history list deletes the last 24 hours, the last 7 days or all history, after one confirmation with the count.

### Changed
- Settings open inside the main window instead of a separate window. The sidebar has a Settings row at the bottom. ⌘, and the gear buttons open it.
- Settings have 5 pages instead of 4 tabs. General holds the dictation key, Enter and Esc, auto-stop, pasting, sounds, appearance and launch at login. Pill and notch, Dictionary and History follow. About shows the version, connection status, the trusted extension and Restore defaults. Clear all history moved to the Clear menu.
- Settings switches use the brand gradient.
- README demo GIF, rendered by `scripts/screenshots.sh` from the app's own views.
- README screenshots regenerated with richer sample data. `scripts/screenshots.sh` now also backs up and restores your preferences, and renders Settings with defaults.
- Pill position and "Starting mic" options show only when the pill is on.

### Fixed
- Show more appears only when the 5-line preview hides text. Wide windows no longer show it on short transcripts.

## [0.7.0] - 2026-11-30

### Added
- Setup window on first launch. Four steps turn green on their own: Accessibility, the Chrome extension, ChatGPT and a first dictation. Reopen it from the menu bar panel while the extension is offline.
- The app ships the Chrome extension and copies it to `~/Library/Application Support/openmic/Chrome Extension`, so there is one download.
- DMG release with a drag-to-Applications window that explains the first-launch block. Build it with `scripts/make-dmg.sh`.
- One-line installer: `curl -fsSL https://raw.githubusercontent.com/oddvectors/openmic/main/scripts/get.sh | sh`.

## [0.6.0] - 2026-11-30

### Changed
- The recording pill appears faster. The extension now detects that recording started with a page observer instead of timers, which Chrome slows to about 1 s in the background ChatGPT tab. The random delay before the start click is gone.
- The pill no longer shows "Building connection…". By default it appears only once recording starts. "Opening ChatGPT…" still shows when the tab must be opened.

- The pill is larger, with a rounded font and a material background. Recording no longer shows a glow.
- Opening OpenMic from the Dock, Finder or Spotlight opens the History window. A launch at login stays in the menu bar.

### Added
- Setting "Show \"Starting mic\" before recording", off by default.
- Notch island (experimental, off by default): recording status around the MacBook notch, with a timer, live waveform and red glow. On hover it shows Stop and Discard, or when idle the last 3 transcripts (click pastes, Shift-click copies), History and Start. Optional on external displays, and optionally with the pill too.
- Setting "Pill position": bottom center, bottom left, bottom right or top center.
- Short hints under the less obvious settings.
- "Restore defaults" for the General settings.

## [0.5.0] - 2026-11-29

### Changed
- Renamed from chatgpt-dictate to OpenMic. The repo moved to `oddvectors/openmic`; old GitHub URLs redirect.
- The app is now `~/Applications/OpenMic.app` with bundle ID `local.openmic`. `build.sh` removes the old `Dictate.app`.
- On first launch, OpenMic moves settings from `local.chatgpt-dictate` and history from `Application Support/chatgpt-dictate` to `Application Support/openmic`.
- New signing identity name "OpenMic Local". An existing "Dictate Local" identity still works.

### Added
- A social preview image and a pull request template. README screenshots show the OpenMic name.

### Upgrading
- Grant Accessibility again to OpenMic.app, and remove the old Dictate entry from the list.
- Reload the extension in `chrome://extensions`. If you cloned into a new folder, load it unpacked again from the new path.

## [0.4.0] - 2026-11-29

### Changed
- The History window is now the Dictate dashboard: larger stat tiles, this week's chart, top apps, and transcripts as cards with bigger text. Rows show labeled Paste, Copy and Delete buttons on hover, and Show more expands at once. The window opens at 1000 pt in a compact layout. From 1280 pt wide, a Mail-style sidebar lists every app as a filter beside one column of transcripts. App chips filter transcripts by app. A sun and moon button switches between light and dark.
- "Restore clipboard after pasting" is on by default for new installs.

### Added
- Extension popup with the health check and a Start dictation button. Clicking the toolbar icon no longer starts recording at once.
- Settings button in the History window toolbar.
- Health check: the panel warns when the ChatGPT tab is missing, asleep, logged out or has no dictation button, with a fix button. Reload the extension and the ChatGPT tab after updating.
- History rows have a Paste button that pastes the transcript into the last app you used.
- Shift + dictation key, or the new panel button, pastes the last transcript again into the last app you used.
- Dictionary tab in Settings: one list of "When I say" and "Type" pairs that fixes words and expands shortcuts such as "my email".
- Unit tests (`swift test` in `mac/`).
- README screenshots, generated from real views by a snapshot mode and `scripts/screenshots.sh`.

### Fixed
- Stopping without speaking no longer leaves the app stuck on Transcribing. The extension follows ChatGPT's own state: it finishes when ChatGPT's mic button returns, and reports "No speech detected" if no text came. Slow transcriptions are never cut short; a 5-minute cap is the only limit. The panel button cancels while transcribing.
- The health check runs only during a dictation and for 1 minute after, instead of every 4 seconds all day.
- A recording lost track of, for example after a password prompt, is found within seconds. The app takes it over so the next key press stops and pastes it. If ChatGPT stops on its own, the app shows an error instead of waiting.
- A missed key release no longer cancels the next recording.
- Settings window cut off the Output section.

## [0.3.1] - 2026-11-29

### Security
- Bridge binds to 127.0.0.1 instead of all interfaces.
- Bridge pins the first extension origin and rejects other extensions. Reset it in Settings › About.
- History file is written with owner-only permissions.

### Fixed
- Removed a duplicate switch case in the status pill.

### Changed
- Extension uses the app icon.

## [0.3.0] - 2026-11-29
First public pre-release.

### Added
- Menu bar app with one-key dictation: tap to toggle, hold to talk, Esc to cancel.
- Chrome extension that drives ChatGPT voice input in a pinned background tab.
- Local WebSocket bridge that accepts only extension origins.
- Auto-paste into the app that was in front, with optional clipboard restore.
- Floating status pill with a live mic waveform.
- History window with search, day groups, copy, delete and stats.
- Settings: appearance, launch at login, hotkey, auto-stop, sounds, pill, paste mode, retention, clear history.
- Rate limits: click jitter, minimum gap, hourly cap, single tab.
- `install.sh` for one-command setup with a stable local signing identity.

[0.7.0]: https://github.com/oddvectors/openmic/releases/tag/v0.7.0
[0.6.0]: https://github.com/oddvectors/openmic/releases/tag/v0.6.0
[0.5.0]: https://github.com/oddvectors/openmic/releases/tag/v0.5.0
[0.4.0]: https://github.com/oddvectors/openmic/releases/tag/v0.4.0
[0.3.1]: https://github.com/oddvectors/openmic/releases/tag/v0.3.1
[0.3.0]: https://github.com/oddvectors/openmic/releases/tag/v0.3.0
