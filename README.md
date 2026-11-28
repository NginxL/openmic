# chatgpt-dictate

Free push-to-talk dictation on Mac. A menu bar app owns the hotkey, a Chrome extension drives ChatGPT's voice input in a pinned background tab, and the transcript is pasted where you were typing. Every transcript is saved to a history with stats.

## Parts
- `extension/`: Chrome extension. Clicks ChatGPT's dictation buttons and reads the transcript. `selectors.js` holds all ChatGPT UI knowledge.
- `mac/`: Swift menu bar app. Hotkey, paste, history, stats. Talks to the extension over a WebSocket on `127.0.0.1:47321` that only accepts `chrome-extension://` origins.

## Setup
On any Mac with Xcode Command Line Tools:

```
git clone <this repo> && cd chatgpt-dictate && ./install.sh
```

The script creates a local signing identity, builds the app into `~/Applications/Dictate.app`, launches it and prints the Chrome steps:
1. In `chrome://extensions`, turn on Developer mode, click "Load unpacked" and pick `extension/`.
2. Open `https://chatgpt.com`, log in, pin the tab, click the mic once and choose "Always allow".
3. Grant Accessibility when macOS asks.

After a code change, run `mac/build.sh` and click the reload icon on the extension card.

## Use
- Tap the dictation key (Right Option by default, change it in Settings) to start, tap again to stop.
- Hold it to talk, release to stop.
- Esc cancels at once: nothing is pasted and the recording is discarded.
- Right Option with another key (typing a special character) cancels.
- The Chrome shortcut (Cmd+Shift+1) still works and routes through the app when it runs. Without the app, it copies the transcript to the clipboard.

## Block prevention
- One pinned tab, reused. It is never reloaded and Memory Saver cannot unload it.
- Random 120 to 400 ms delay before each click.
- At least 3 s between dictations and at most 60 per hour (`LIMITS` in `extension/background.js`).
- One request at a time. Recordings stop after 4 minutes.

## Settings
Appearance, launch at login, dictation key (Right Option, Right Command, Fn), auto-stop length, sounds, floating pill, paste or copy only, restore clipboard, history retention (forever, 1, 7, 30, 90 days) and clear history.

## Data
History: `~/Library/Application Support/chatgpt-dictate/history.json`.

## When it breaks
ChatGPT UI changes break `extension/selectors.js`. Errors show in the menu bar panel. The extension's service worker console lists every button label on the page.
