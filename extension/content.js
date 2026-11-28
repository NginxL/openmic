if (!window.__dictateLoaded) {
window.__dictateLoaded = true;
const buttons = () => [...document.querySelectorAll('button')];
const byLabel = (re) => buttons().find((b) => { const l = b.getAttribute('aria-label') || ''; return re.test(l) && !SEL.never.test(l); });
const composer = () => document.querySelector(SEL.composer);
const text = () => (composer()?.innerText || '').trim();
const labels = () => buttons().map((b) => b.getAttribute('aria-label')).filter(Boolean);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

let recording = false;
let before = '';

async function start() {
  const btn = byLabel(SEL.startLabel);
  if (!btn) return { error: 'Mic button not found', labels: labels() };
  before = text();
  btn.click();
  recording = true;
  return { state: 'recording' };
}

async function stop() {
  const btn = byLabel(SEL.stopLabel);
  if (!btn) return { error: 'Stop button not found', labels: labels() };
  btn.click();
  recording = false;
  // Wait for the transcript to land in the composer and settle.
  let last = '', stable = 0;
  for (let i = 0; i < 120; i++) {
    await sleep(250);
    const t = text();
    if (t && t !== before && t === last) { if (++stable >= 3) break; } else stable = 0;
    last = t;
  }
  const full = text();
  const transcript = full.startsWith(before) ? full.slice(before.length).trim() : full;
  if (!transcript) return { error: 'No transcript appeared' };
  clearComposer();
  return { state: 'done', transcript };
}

function clearComposer() {
  const c = composer();
  if (!c) return;
  c.focus();
  document.execCommand('selectAll');
  document.execCommand('delete');
}

chrome.runtime.onMessage.addListener((msg, _s, reply) => {
  if (msg.type !== 'toggle') return;
  (recording ? stop() : start()).then(reply);
  return true;
});
}
