<p align="center">
  <img src="docs/icon.png" width="128" alt="OpenMic icon">
</p>

<h1 align="center">OpenMic</h1>

<p align="center">
  Free, open-source push-to-talk dictation for macOS that uses the voice input in your own ChatGPT account.<br>
  Works with a free ChatGPT account. A free alternative to Wispr Flow and Superwhisper.
</p>

<p align="center">
  <a href="https://github.com/oddvectors/openmic/releases/latest"><img alt="Download for macOS" src="https://img.shields.io/badge/Download_for_macOS-6a45ff?style=for-the-badge&logo=apple&logoColor=white"></a>
  &nbsp;
  <a href="https://oddvectors.github.io/openmic/"><img alt="Visit the website" src="https://img.shields.io/badge/Website-24292f?style=for-the-badge&logo=safari&logoColor=white"></a>
</p>

<p align="center">
  <a href="https://oddvectors.github.io/openmic/#install">Install guide</a> · <a href="https://oddvectors.github.io">More from OddVectors</a>
</p>

<p align="center">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-black">
  <img alt="Swift 5.10+" src="https://img.shields.io/badge/Swift-5.10%2B-orange">
  <img alt="Chrome MV3" src="https://img.shields.io/badge/Chrome-MV3-blue">
  <img alt="License MIT" src="https://img.shields.io/badge/license-MIT-green">
  <a href="https://github.com/oddvectors/openmic/releases"><img alt="Latest release" src="https://img.shields.io/github/v/release/oddvectors/openmic?include_prereleases&label=release&color=6a45ff"></a>
</p>

<p align="center">
  <img src="docs/screenshots/demo.gif" width="720" alt="Tap Right Option, speak, tap again, and the transcript is pasted into a new email">
</p>

---

Press one key in any app and speak. Press it again, and the transcript is typed where your cursor is. Transcription runs through the dictation button in ChatGPT's web app, in a pinned background tab of your own logged-in Chrome. No API key, no subscription and no audio stored by this app.

<p align="center">
  <img src="docs/screenshots/panel.png" width="340" alt="Menu bar panel">
  &nbsp;&nbsp;
  <img src="docs/screenshots/panel-recording.png" width="340" alt="Menu bar panel while recording">
</p>

> [!IMPORTANT]
> This is an unofficial personal project. It is not affiliated with or endorsed by OpenAI. It automates the ChatGPT web interface for one user at human pace, which may conflict with OpenAI's terms of use. Use it at your own risk.

## Quick start

1. Download the DMG from the [latest release](https://github.com/oddvectors/openmic/releases/latest) and drag OpenMic into Applications.
2. OpenMic is not notarized yet, so allow the first launch: `xattr -dr com.apple.quarantine /Applications/OpenMic.app`
3. Open OpenMic. The setup window installs the Chrome extension and connects your ChatGPT tab.
4. Tap Right Option, speak, and tap it again.

Full details, a one-line Terminal installer and build-from-source steps are in [Install](#install).

## How it compares

| | OpenMic | Wispr Flow | Superwhisper |
|---|---|---|---|
| Cost | Free | Paid subscription | Paid subscription |
| Open source | Yes, MIT | No | No |
| Transcription | ChatGPT, through your account | Cloud | Local models |
| Works offline | No | No | Yes |
| Needs Chrome | Yes | No | No |
| Notarized | Not yet | Yes | Yes |

OpenMic is the free option if you already use ChatGPT. The paid apps are more polished, and Superwhisper keeps audio on your Mac.

## Features

- **One key.** Tap Right Option to start and stop, or hold it to talk. Esc cancels. Right Command or Fn work too.
- **Pastes for you.** The transcript goes into the app you were using when you started.
- **Floating status pill.** A live mic waveform while recording, a wave while ChatGPT transcribes, then "Pasted".
- **History with stats.** Every transcript is saved locally with the app it went into. Stats cover words today, dictations, speaking pace, time saved compared with typing, a weekly chart and top apps. Deleting a transcript offers Undo, and Clear history removes the last 24 hours, the last 7 days or everything.
- **Health check.** The menu bar panel warns when the ChatGPT tab is missing, asleep or logged out, with a one-click fix.
- **Dictionary.** Fix words ChatGPT gets wrong, such as names and product terms, and add shortcuts: say "my email" and your address is typed.
- **Enter to finish.** Optional: while recording, Return stops and pastes, and the app you type in does not receive it.
- **Zoom.** ⌘= and ⌘− scale the main window from 80% to 150%. ⌘0 resets.
- **Rate limits.** One tab, randomized click timing, at least 3 seconds between dictations and at most 60 per hour.

## Screenshots

**Floating status pill.** It appears at the bottom of the screen while you dictate.

| Starting mic | Listening | Transcribing | Pasted |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/pill-standby.png" height="64" alt="Standby pill"> | <img src="docs/screenshots/pill-listening.png" height="64" alt="Listening pill"> | <img src="docs/screenshots/pill-transcribing.png" height="64" alt="Transcribing pill"> | <img src="docs/screenshots/pill-pasted.png" height="64" alt="Pasted pill"> |

**Dashboard.** Stats, this week's chart, top apps and searchable history, with paste, copy or delete on hover.

<img src="docs/screenshots/history.png" width="760" alt="OpenMic dashboard">

**Wide window.** From 1280 pt wide, a sidebar filters transcripts by app.

<img src="docs/screenshots/history-wide.png" width="900" alt="OpenMic dashboard in a wide window">

**Settings.** Five pages in the main window. General holds the dictation key, Enter and Esc behavior, pasting and sounds.

<img src="docs/screenshots/settings-general.png" width="760" alt="Settings in the main window">

## How it works

```mermaid
sequenceDiagram
    participant You
    participant App as OpenMic.app (menu bar)
    participant Ext as Chrome extension
    participant Tab as ChatGPT tab (pinned)
    You->>App: Tap Right Option
    App->>Ext: start (WebSocket, 127.0.0.1:47321)
    Ext->>Tab: click "Start dictation"
    Tab-->>App: recording
    You->>App: Tap Right Option again
    App->>Ext: stop
    Ext->>Tab: click stop, wait for transcript
    Tab-->>Ext: text in composer
    Ext-->>App: transcript (composer cleared)
    App->>You: paste into the active app, save to history
```

The menu bar app owns the hotkey, the pill, pasting and history. The extension is the only part that knows ChatGPT's page. All selectors live in [`extension/selectors.js`](extension/selectors.js). The WebSocket binds to `127.0.0.1` only. The first extension that connects is pinned, and every other origin is rejected, including web pages and other extensions.

## Requirements

- macOS 14 Sonoma or later. Developed on Apple Silicon.
- Google Chrome, or another Chromium browser that supports Manifest V3 extensions.
- A ChatGPT account with voice dictation in the web app. Free accounts work.

## Install

**Download.** Get the DMG from the [website](https://oddvectors.github.io/openmic/) or the [latest release](https://github.com/oddvectors/openmic/releases/latest) and drag OpenMic into Applications. OpenMic is not notarized, so macOS blocks the first launch. Open System Settings › Privacy & Security and click Open Anyway, or run `xattr -dr com.apple.quarantine /Applications/OpenMic.app`. A setup window then walks you through the Chrome extension and ChatGPT.

<img src="docs/screenshots/onboarding.png" width="460" alt="Setup window with four steps">

**Terminal.** This installs the latest release without the first-launch block:

```sh
curl -fsSL https://raw.githubusercontent.com/oddvectors/openmic/main/scripts/get.sh | sh
```

**From source.** Needs the Xcode Command Line Tools: `xcode-select --install`.

```sh
git clone https://github.com/oddvectors/openmic.git
cd openmic
./install.sh
```

`install.sh` does the following:
1. Creates a self-signed code signing identity named "OpenMic Local" in your login keychain. With it, macOS keeps the app's permissions across rebuilds.
2. Builds the app and installs it to `~/Applications/OpenMic.app`.
3. Launches the app.

Then finish in Chrome:
1. Open `chrome://extensions`, turn on **Developer mode**, click **Load unpacked** and pick the `extension/` folder.
2. Open [chatgpt.com](https://chatgpt.com), log in, pin the tab, click the mic once and choose **Always allow**.
3. Grant **Accessibility** access when macOS asks. OpenMic needs it to read the hotkey and to paste.

The menu bar waveform loses its warning badge once the extension connects.

## Usage

| Action | Result |
|---|---|
| Tap the dictation key | Start recording. Tap again to stop and paste. |
| Hold the dictation key | Talk while holding. Release to stop and paste. |
| Esc while recording | Cancel. Nothing is pasted. |
| Shift + dictation key | Paste the last transcript again. |
| Dictation key with another key | Treated as typing, so the recording is cancelled. |
| Click the menu bar waveform | Status, stats, recent transcripts. |
| Return while recording | Stop and paste, when "Enter stops and pastes" is on. |
| Click the app icon | Open the dashboard. |
| ⌘, | Open Settings in the dashboard window. |
| ⌘= / ⌘− / ⌘0 | Zoom the dashboard in, out, or back to 100%. |

`⌘⇧1` in Chrome also toggles dictation. Without the app running, it copies the transcript to the clipboard. Clicking the extension's toolbar icon opens a popup with the health check and a Start dictation button.

## Settings

| Setting | Options | Default |
|---|---|---|
| Appearance | System, Light, Dark | System |
| Launch at login | On, Off | Off |
| Dictation key | Right Option, Right Command, Fn | Right Option |
| Stop automatically after | 1, 2, 4, 8 minutes | 4 minutes |
| Esc also cancels while transcribing | On, Off | Off |
| Enter stops and pastes | On, Off | Off |
| Play sounds | On, Off | On |
| Show floating pill | On, Off | On |
| Pill position | Bottom center, left or right, Top center | Bottom center |
| Show status in the notch (experimental) | On, Off | Off |
| Paste into the active app | On, Off (copy only) | On |
| Restore clipboard after pasting | On, Off | On |
| Keep transcripts | Forever, 1, 7, 30, 90 days | Forever |

Settings open inside the main window. Click Settings at the bottom of the sidebar or the gear in the toolbar, or press ⌘,. The Dictionary page is one list of "When I say" and "Type" pairs. Each phrase is replaced wherever it appears, matching whole words and ignoring case. Saying only the phrase types just the replacement.

## Privacy

- Audio goes to ChatGPT, exactly as when you click the mic yourself.
- OpenMic reads the mic level only to draw the waveform. It never records or stores audio.
- Transcripts are stored in `~/Library/Application Support/openmic/history.json` with owner-only permissions (600) and never leave your Mac. Dictionary rules are stored next to it in `dictionary.json`.
- No analytics and no network calls besides the local WebSocket.

## Troubleshooting

| Symptom | Fix |
|---|---|
| Menu bar waveform shows a warning badge | The extension is not connected. Reload it in `chrome://extensions` and make sure Chrome is running. After reinstalling the extension, its ID changes: click Reset next to Trusted extension in Settings › About. |
| Hotkey does nothing | Grant Accessibility in System Settings › Privacy & Security › Accessibility. If an old Dictate or OpenMic entry exists, remove it and add `~/Applications/OpenMic.app`. |
| "Mic button not found" | ChatGPT changed its page. The extension's service worker console lists every button label. Update [`extension/selectors.js`](extension/selectors.js). |
| Text is not pasted | Check Accessibility, and check that the cursor was in a text field when you started. The transcript is also on the clipboard and in History. |
| Fn opens the emoji picker | Set System Settings › Keyboard › "Press 🌐 key to" to "Do Nothing". |

## Project layout

```
AGENTS.md         guide for coding agents
extension/        Chrome extension (Manifest V3)
  selectors.js    every ChatGPT selector, edit this when the UI changes
  content.js      clicks dictation buttons, reads the transcript
  background.js   WebSocket client, tab management, rate limits
mac/              Swift menu bar app (SwiftUI + AppKit)
  Sources/OpenMic Controller, Bridge, Hotkey, Overlay, Store, Views, Settings
  build.sh        build, sign and install to ~/Applications
  make-cert.sh    one-time local signing identity
scripts/          sample data and README screenshot generator
docs/screenshots/ README images, generated by scripts/screenshots.sh
install.sh        first-time setup
```

## Development

```sh
mac/build.sh             # rebuild and reinstall the app
scripts/screenshots.sh   # regenerate docs/screenshots with sample data
(cd mac && swift test)   # run unit tests
```

`scripts/screenshots.sh` backs up your history, loads sample transcripts, runs the app in snapshot mode (`OPENMIC_SNAPSHOTS=<dir>`), and restores your history and preferences.

After editing the extension, click the reload icon on its card in `chrome://extensions` and reload the ChatGPT tab.

## Roadmap

- Notarized builds, so macOS does not block the first launch.
- Optional local Whisper engine as a fallback when ChatGPT is unavailable.
- Text cleanup pass for filler words.
- Keyboard shortcut recorder for any key.

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). Issues labeled [good first issue](https://github.com/oddvectors/openmic/labels/good%20first%20issue) are a good place to start.

## License

MIT. See [LICENSE](LICENSE).
