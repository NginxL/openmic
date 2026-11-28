// All ChatGPT DOM knowledge lives here. Fix this file when ChatGPT changes its UI.
const SEL = {
  composer: '#prompt-textarea, div.ProseMirror[contenteditable="true"]',
  startLabel: /^start dictation$/i,
  // Square button that ends recording and transcribes. Must never match "Send".
  stopLabel: /(stop|submit|done|finish).*(dictation|recording)|^stop$|^done$/i,
};
