# chatgpt-dictate

Free push-to-talk dictation on Mac. A global hotkey drives ChatGPT's voice input in a pinned background Chrome tab and copies the transcript to the clipboard.

## Setup
1. Open `chrome://extensions`, turn on Developer mode, click "Load unpacked", and pick the `extension/` folder.
2. Open `chrome://extensions/shortcuts`. Find "Start or stop dictation", keep or change the key (default Cmd+Shift+1), and set the scope to **Global**.
3. Open `https://chatgpt.com`, log in, pin the tab, click the mic once and choose "Always allow" for the microphone.

## Use
1. Press the hotkey in any app. A "Recording" notification appears.
2. Speak, then press the hotkey again.
3. When the "Copied" notification appears, press Cmd+V.

## When it breaks
ChatGPT UI changes break `extension/selectors.js`. The error notification lists the button labels on the page; update the regex to match.

## Debug
Service worker logs: `chrome://extensions`, then "service worker" on this extension. Page logs: DevTools console on the ChatGPT tab.
