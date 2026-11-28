// Bridges the Mac app (WebSocket on localhost) and the ChatGPT tab.
const WS_URL = 'ws://127.0.0.1:47321';
const CHATGPT = 'https://chatgpt.com/*';
// Block prevention: human pace only.
const LIMITS = { minGapMs: 3000, maxPerHour: 60 };

let ws = null;
let busy = false;

// ---------- Mac app connection ----------
function connect() {
  if (ws && ws.readyState <= 1) return;
  try { ws = new WebSocket(WS_URL); } catch { return; }
  ws.onopen = () => { console.log('[dictate] app connected'); send({ event: 'hello' }); };
  ws.onmessage = (e) => { try { onAppMessage(JSON.parse(e.data)); } catch (err) { console.error(err); } };
  ws.onclose = () => { ws = null; setTimeout(connect, 3000); };
  ws.onerror = () => {};
}
const appConnected = () => ws?.readyState === 1;
function send(obj) { if (appConnected()) ws.send(JSON.stringify(obj)); }

connect();
// Traffic every 20 s keeps the service worker alive while connected.
setInterval(() => send({ event: 'ping' }), 20000);
chrome.alarms.create('keepalive', { periodInMinutes: 0.5 });
chrome.alarms.onAlarm.addListener(connect);
chrome.runtime.onStartup.addListener(connect);

// sid ties every event to the session that asked for it, so the app can ignore stale results.
async function onAppMessage(m) {
  if (!m.cmd) return;
  if (m.cmd === 'health') return send({ event: 'health', ...(await health()) });
  if (m.cmd === 'reloadTab') return reloadTab();
  if (m.cmd === 'showTab') return showTab();
  const sid = m.sid;
  if (m.cmd === 'stop') send({ event: 'transcribing', sid });
  const res = await run(m.cmd, sid);
  report(res, sid);
}

function report(res, sid) {
  if (res?.error) {
    console.warn('[dictate]', res.error, JSON.stringify(res.labels || []));
    send({ event: 'error', message: res.error, sid });
  } else if (res.state === 'recording') send({ event: 'recording', sid });
  else if (res.state === 'cancelled') send({ event: 'cancelled', sid });
  else if (res.state === 'done') send({ event: 'done', text: res.transcript, sid });
}

// ---------- ChatGPT tab ----------
async function rateCheck() {
  const now = Date.now();
  const { starts = [] } = await chrome.storage.local.get('starts');
  const recent = starts.filter((t) => now - t < 3600e3);
  if (recent.length && now - recent[recent.length - 1] < LIMITS.minGapMs) return 'Too fast. Wait a few seconds';
  if (recent.length >= LIMITS.maxPerHour) return `Hourly limit of ${LIMITS.maxPerHour} reached`;
  recent.push(now);
  await chrome.storage.local.set({ starts: recent });
  return null;
}

async function getTab(sid) {
  const [pinned] = await chrome.tabs.query({ url: CHATGPT, pinned: true });
  const [any] = pinned ? [pinned] : await chrome.tabs.query({ url: CHATGPT });
  let tab = any;
  if (!tab) {
    send({ event: 'opening', sid });
    tab = await chrome.tabs.create({ url: 'https://chatgpt.com/', pinned: true, active: false });
    await new Promise((resolve) => {
      const l = (id, info) => { if (id === tab.id && info.status === 'complete') { chrome.tabs.onUpdated.removeListener(l); resolve(); } };
      chrome.tabs.onUpdated.addListener(l);
    });
    await new Promise((r) => setTimeout(r, 2000));
  }
  // Memory Saver must not unload the tab.
  if (tab.autoDiscardable) await chrome.tabs.update(tab.id, { autoDiscardable: false });
  return tab;
}

async function dispatch(tabId, action) {
  const msg = { type: 'dictate', action };
  try {
    return await chrome.tabs.sendMessage(tabId, msg);
  } catch {
    await chrome.scripting.executeScript({ target: { tabId }, files: ['selectors.js', 'content.js'] });
    return chrome.tabs.sendMessage(tabId, msg);
  }
}

async function run(action, sid) {
  if (action === 'start') {
    if (busy) return { error: 'Busy' };
    busy = true;
  }
  try {
    if (action === 'start') {
      const why = await rateCheck();
      if (why) return { error: why };
    }
    const tab = await getTab(sid);
    const res = await dispatch(tab.id, action);
    return res || { error: 'No reply from ChatGPT tab' };
  } catch (e) {
    return { error: String(e.message || e) };
  } finally {
    if (action === 'start') busy = false;
  }
}

// ---------- Health check ----------
// Read-only: never opens a tab, clicks, or counts toward the rate limit.
async function findTab() {
  const [pinned] = await chrome.tabs.query({ url: CHATGPT, pinned: true });
  return pinned || (await chrome.tabs.query({ url: CHATGPT }))[0];
}

async function health() {
  const tab = await findTab();
  if (!tab) return { tab: false };
  if (tab.discarded || tab.status !== 'complete') return { tab: true, ready: false };
  try {
    const res = await dispatch(tab.id, 'health');
    return { tab: true, ready: true, loggedIn: !!res?.loggedIn, mic: !!res?.mic, recording: !!res?.recording };
  } catch {
    return { tab: true, ready: false };
  }
}

async function reloadTab() {
  const tab = await findTab();
  if (tab) await chrome.tabs.reload(tab.id);
  else await getTab();
  setTimeout(async () => send({ event: 'health', ...(await health()) }), 4000);
}

async function showTab() {
  const tab = await findTab();
  if (!tab) return reloadTab();
  await chrome.tabs.update(tab.id, { active: true });
  await chrome.windows.update(tab.windowId, { focused: true });
}

// ---------- Chrome hotkey and icon (work without the Mac app) ----------
async function standaloneToggle() {
  if (appConnected()) return send({ event: 'hotkey' }); // let the app run the full flow
  const tab = await getTab();
  const { recording } = (await dispatch(tab.id, 'status')) || {};
  const res = await run(recording ? 'stop' : 'start');
  if (res?.error) return notify('Dictation error', res.error);
  if (res.state === 'recording') { chrome.action.setBadgeText({ text: 'REC' }); return; }
  chrome.action.setBadgeText({ text: '' });
  await copy(res.transcript);
  notify('Copied', res.transcript);
}

chrome.commands.onCommand.addListener((cmd) => { if (cmd === 'toggle-dictation') standaloneToggle(); });
// The toolbar icon opens popup.html, which asks for status and starts dictation through these messages.
chrome.runtime.onMessage.addListener((msg, _sender, reply) => {
  const handlers = {
    'popup-status': async () => ({ app: appConnected(), ...(await health()) }),
    'popup-toggle': async () => { standaloneToggle(); return {}; },
    'popup-reload': async () => { await reloadTab(); return {}; },
    'popup-show': async () => { await showTab(); return {}; },
  };
  const run = handlers[msg?.type];
  if (!run) return;
  run().then(reply);
  return true;
});

async function copy(text) {
  if (!(await chrome.offscreen.hasDocument())) {
    await chrome.offscreen.createDocument({ url: 'offscreen.html', reasons: ['CLIPBOARD'], justification: 'Copy transcript' });
  }
  await chrome.runtime.sendMessage({ type: 'copy', text });
}

function notify(title, message) {
  chrome.notifications.create({ type: 'basic', iconUrl: 'icon-128.png', title, message: String(message).slice(0, 200) });
}
