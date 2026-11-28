# Contributing

Thanks for helping. This is a small project, so the process is light.

## Bugs
Open an issue with the bug template. Include your macOS version, your Chrome version, and the warning line from the extension's service worker console. That line lists ChatGPT's button labels, which is usually enough to fix a broken selector.

## ChatGPT UI changes
Most breakages come from ChatGPT renaming its buttons. The fix almost always belongs in [`extension/selectors.js`](extension/selectors.js) alone. Keep `never` strict, so voice mode and send are never clicked.

## Pull requests
1. Fork the repo and create a branch from `main`.
2. Keep each pull request to one change.
3. Run `mac/build.sh` and test one full dictation: start, stop, paste, and its History entry.
4. Describe what you changed and how you tested it.

## Style
- Swift: SwiftUI views, AppKit where SwiftUI falls short, no third-party dependencies.
- JavaScript: plain ES2022, no build step, no dependencies.
- Comments say why, not what.

## Code of conduct
Be respectful. Harassment is not tolerated.
