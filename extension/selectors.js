// All ChatGPT DOM knowledge lives here. Fix this file when ChatGPT changes its UI.
// Voice mode (live conversation) is a different button and must never match.
var SEL = {
  composer: '#prompt-textarea, div.ProseMirror[contenteditable="true"]',
  startLabel: /dictat|voice input|microphone/i,
  stopLabel: /(stop|submit|done|finish|end).*(dictat|record)|^stop$|^done$|^submit$/i,
  never: /voice mode|send|cancel|close/i,
  // The X that discards a recording. Searched only inside the composer form.
  cancelLabel: /cancel|discard/i,
  // Text on the button ChatGPT shows only to logged-out visitors.
  loginText: /^log in$/i,
};
