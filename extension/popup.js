// Popup: shows the health check and a record button. Clicking the icon no longer starts recording.
const $ = (id) => document.getElementById(id);
const ask = (type) => chrome.runtime.sendMessage({ type });

function row(ok, text) {
  const li = document.createElement('li');
  li.className = ok ? 'ok' : 'bad';
  li.innerHTML = '<span class="dot"></span>';
  li.append(text);
  return li;
}

async function refresh() {
  const h = await ask('popup-status');
  const rows = [
    row(h.app, h.app ? 'Mac app connected' : 'Mac app offline. Copy-only mode'),
    row(h.tab, h.tab ? 'ChatGPT tab open' : 'No ChatGPT tab yet. It opens on first use'),
  ];
  if (h.tab) {
    rows.push(row(h.ready, h.ready ? 'Tab loaded' : 'Tab asleep or loading'));
    if (h.ready) {
      rows.push(row(h.loggedIn, h.loggedIn ? 'Logged in to ChatGPT' : 'Logged out of ChatGPT'));
      rows.push(row(h.mic, h.mic ? 'Dictation button found' : 'Dictation button not found'));
    }
  }
  $('rows').replaceChildren(...rows);

  const fix = !h.tab ? null : !h.ready || !h.mic ? ['Reload ChatGPT tab', 'popup-reload'] : !h.loggedIn ? ['Show ChatGPT tab', 'popup-show'] : null;
  $('fix').hidden = !fix;
  if (fix) { $('fix').textContent = fix[0]; $('fix').onclick = async () => { await ask(fix[1]); setTimeout(refresh, 4000); }; }

  const broken = h.tab && (!h.ready || !h.loggedIn || !h.mic);
  $('record').disabled = broken;
  $('record').textContent = h.recording ? 'Stop dictation' : 'Start dictation';
  $('note').textContent = h.app ? 'Tip: tap Right Option on your Mac to dictate.' : 'The transcript is copied to your clipboard.';
}

$('record').onclick = async () => {
  $('record').disabled = true;
  await ask('popup-toggle');
  window.close();
};

refresh();
