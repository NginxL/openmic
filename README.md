# chatgpt-dictate

Free push-to-talk dictation on Mac. A menu bar app owns the hotkey, a Chrome extension drives ChatGPT's voice input in a pinned background tab, and the transcript is pasted where you were typing. Every transcript is saved to a history with stats.

## Parts
- `extension/`: Chrome extension. Clicks ChatGPT's dictation buttons and reads the transcript. `selectors.js` holds all ChatGPT UI knowledge.
- `mac/`: Swift menu bar app. Hotkey, paste, history, stats. Talks to the extension over a WebSocket on `127.0.0.1:47321` that only accepts `chrome-extension://` origins.

## Setup
1. Build the app: `mac/build.sh`, then open `mac/build/Dictate.app`.
2. Grant Accessibility access when asked (System Settings, Privacy & Security, Accessibility). The app needs it for the hotkey and for pasting.
3. In `chrome://extensions`, turn on Developer mode, click "Load unpacked" and pick `extension/`. After a code change, click the reload icon on its card.
4. Open `https://chatgpt.com`, log in, pin the tab, click the mic once and choose "Always allow".
5. The menu bar icon changes from `mic.slash` to `mic` once the extension connects.

Rebuilding changes the app's ad-hoc signature, so macOS may drop the Accessibility permission. Remove Dictate from the Accessibility list and add it again.

## Use
- Tap Right Option to start, tap again to stop.
- Hold Right Option to talk, release to stop.
- Esc cancels a recording.
- Right Option with another key (typing a special character) cancels.
- The Chrome shortcut (Cmd+Shift+1) still works and routes through the app when it runs. Without the app, it copies the transcript to the clipboard.

## Block prevention
- One pinned tab, reused. It is never reloaded and Memory Saver cannot unload it.
- Random 120 to 400 ms delay before each click.
- At least 3 s between dictations and at most 60 per hour (`LIMITS` in `extension/background.js`).
- One request at a time. Recordings stop after 4 minutes.

## Data
History: `~/Library/Application Support/chatgpt-dictate/history.json`.

## When it breaks
ChatGPT UI changes break `extension/selectors.js`. Errors show in the menu bar panel. The extension's service worker console lists every button label on the page.
