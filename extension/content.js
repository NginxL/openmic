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

  // Resolves true as soon as cond() holds, checked on every page change. False after capMs.
  function until(cond, capMs) {
    return new Promise((resolve) => {
      const done = (ok) => { obs.disconnect(); clearTimeout(timer); resolve(ok); };
      const obs = new MutationObserver(() => { if (cond()) done(true); });
      const timer = setTimeout(() => done(false), capMs);
      obs.observe(document.body, { subtree: true, childList: true, attributes: true, characterData: true });
      if (cond()) done(true);
    });
  }

  // Resolves once the composer text has not changed for ms, or after capMs at most.
  function quiet(ms, capMs) {
    return new Promise((resolve) => {
      const target = composer() || document.body;
      let timer = setTimeout(finish, ms);
      const cap = setTimeout(finish, capMs);
      const obs = new MutationObserver(() => { clearTimeout(timer); timer = setTimeout(finish, ms); });
      function finish() { obs.disconnect(); clearTimeout(timer); clearTimeout(cap); resolve(); }
      obs.observe(target, { subtree: true, childList: true, characterData: true });
    });
  }

  async function start() {
    if (isRecording()) return { state: 'recording' };
    const btn = find(SEL.startLabel);
    if (!btn) return { error: 'Mic button not found', labels: labels() };
    before = text();
    // No jitter and no setTimeout polling here: Chrome throttles timers in the hidden tab
    // to about 1 s, which delayed the pill. A MutationObserver fires at once.
    btn.click();
    if (await until(isRecording, 3000)) return { state: 'recording' };
    return { error: 'Recording did not start. Check the mic permission for chatgpt.com', labels: labels() };
  }

  async function stop(discard) {
    const btn = find(SEL.stopLabel);
    if (!btn) return { error: 'Stop button not found', labels: labels() };
    await jitter();
    btn.click();
    // Follow ChatGPT's own state instead of guessing: it is done when its mic button is back.
    // No time limit for slow servers, only a 5-minute safety cap.
    if (!(await until(() => text() !== before || (!isRecording() && find(SEL.startLabel)), 300e3))) {
      return { error: 'ChatGPT did not finish transcribing' };
    }
    // Mic back with no text means nothing was said: ChatGPT resets at once, so only allow 300 ms
    // in case the text lands in the same instant. Otherwise let the text settle, 1 s at most.
    if (text() === before) await until(() => text() !== before, 300);
    else await quiet(300, 1000);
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
