// Runs in the ChatGPT tab. Clicks the dictation buttons and reads the transcript.
if (!window.__dictateV2) {
  window.__dictateV2 = true;

  const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
  // Random human-like delay before each click.
  const jitter = () => sleep(120 + Math.random() * 280);
  const buttons = () => [...document.querySelectorAll('button')];
  const labels = () => buttons().map((b) => b.getAttribute('aria-label')).filter(Boolean);
  const find = (re) => buttons().find((b) => {
    const l = b.getAttribute('aria-label') || '';
    return re.test(l) && !SEL.never.test(l) && !b.disabled;
  });
  const composer = () => document.querySelector(SEL.composer);
  const text = () => (composer()?.innerText || '').trim();
  const isRecording = () => !!find(SEL.stopLabel);

  let before = '';
  let startedAt = 0;

  async function start() {
    if (isRecording()) return { state: 'recording' };
    const btn = find(SEL.startLabel);
    if (!btn) return { error: 'Mic button not found', labels: labels() };
    before = text();
    await jitter();
    btn.click();
    startedAt = Date.now();
    for (let i = 0; i < 20; i++) {
      await sleep(150);
      if (isRecording()) return { state: 'recording' };
    }
    return { error: 'Recording did not start. Check the mic permission for chatgpt.com', labels: labels() };
  }

  async function stop(discard) {
    const btn = find(SEL.stopLabel);
    if (!btn) return { error: 'Stop button not found', labels: labels() };
    await jitter();
    btn.click();
    // Wait up to 45 s for the transcript to land and stop changing. If nothing was said, ChatGPT
    // leaves the composer empty: give up after a quiet period that grows with the recording length.
    const spoken = (Date.now() - startedAt) / 1000;
    const quietMs = Math.min(45, 6 + spoken * 0.15) * 1000;
    const clicked = Date.now();
    let last = '', stable = 0;
    for (let i = 0; i < 180; i++) {
      await sleep(250);
      const t = text();
      if (t && t !== before && t === last) { if (++stable >= 3) break; } else stable = 0;
      last = t;
      if (t === before && !isRecording() && Date.now() - clicked > quietMs) break;
    }
    const full = text();
    const transcript = full.startsWith(before) ? full.slice(before.length).trim() : full;
    clearComposer();
    if (discard) return { state: 'cancelled' };
    if (!transcript) return { error: 'No speech detected' };
    return { state: 'done', transcript };
  }

  // Esc: throw the recording away and return at once.
  async function cancel() {
    const form = composer()?.closest('form');
    const x = form && [...form.querySelectorAll('button')]
      .find((b) => SEL.cancelLabel.test(b.getAttribute('aria-label') || ''));
    if (x) { x.click(); return { state: 'cancelled' }; }
    const btn = find(SEL.stopLabel);
    if (btn) { btn.click(); clearWhenTranscriptLands(); }
    return { state: 'cancelled' };
  }

  // Fallback when there is no discard button: let ChatGPT finish, then wipe the text.
  async function clearWhenTranscriptLands() {
    for (let i = 0; i < 180; i++) {
      await sleep(250);
      const t = text();
      if (t && t !== before) { await sleep(800); clearComposer(); return; }
    }
  }

  function clearComposer() {
    const c = composer();
    if (!c) return;
    c.focus();
    document.execCommand('selectAll');
    document.execCommand('delete');
  }

  chrome.runtime.onMessage.addListener((msg, _s, reply) => {
    if (msg.type !== 'dictate') return;
    const run = {
      status: async () => ({ recording: isRecording() }),
      health: async () => ({
        loggedIn: !buttons().some((b) => SEL.loginText.test(b.innerText.trim())),
        mic: !!find(SEL.startLabel) || isRecording(),
        recording: isRecording(),
      }),
      start,
      stop: () => stop(false),
      cancel,
    }[msg.action];
    if (!run) return;
    run().then(reply);
    return true;
  });
}
