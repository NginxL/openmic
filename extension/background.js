const URL_MATCH = 'https://chatgpt.com/*';

async function getTab() {
  const [tab] = await chrome.tabs.query({ url: URL_MATCH, pinned: true });
  if (tab) return tab;
  const [any] = await chrome.tabs.query({ url: URL_MATCH });
  if (any) return any;
  const created = await chrome.tabs.create({ url: 'https://chatgpt.com/', pinned: true, active: false });
  await new Promise((resolve) => {
    const l = (id, info) => { if (id === created.id && info.status === 'complete') { chrome.tabs.onUpdated.removeListener(l); resolve(); } };
    chrome.tabs.onUpdated.addListener(l);
  });
  await new Promise((r) => setTimeout(r, 1500)); // let the composer render
  return created;
}

async function send(tabId) {
  try {
    return await chrome.tabs.sendMessage(tabId, { type: 'toggle' });
  } catch {
    console.log('[dictate] injecting content script');
    await chrome.scripting.executeScript({ target: { tabId }, files: ['selectors.js', 'content.js'] });
    return chrome.tabs.sendMessage(tabId, { type: 'toggle' });
  }
}

async function copy(text) {
  if (!(await chrome.offscreen.hasDocument())) {
    await chrome.offscreen.createDocument({ url: 'offscreen.html', reasons: ['CLIPBOARD'], justification: 'Copy transcript' });
  }
  await chrome.runtime.sendMessage({ type: 'copy', text });
}

function notify(title, message) {
  chrome.notifications.create({ type: 'basic', iconUrl: 'icon.png', title, message: message.slice(0, 200) });
}

console.log('[dictate] service worker started');
chrome.commands.getAll().then((c) => console.log('[dictate] commands', c));

chrome.commands.onCommand.addListener((cmd) => {
  console.log('[dictate] command', cmd);
  if (cmd === 'toggle-dictation') toggle();
});
chrome.action.onClicked.addListener(() => { console.log('[dictate] icon click'); toggle(); });

async function toggle() {
  try {
    const tab = await getTab();
    const res = await send(tab.id);
    console.log('[dictate] result', res);
    if (res?.error) {
      console.warn(res.error, JSON.stringify(res.labels));
      notify('Dictation error', `${res.error}. Labels: ${(res.labels || []).join(', ')}`);
    } else if (res.state === 'recording') {
      chrome.action?.setBadgeText({ text: 'REC' });
      notify('Recording', 'Press the hotkey again to stop.');
    } else {
      chrome.action?.setBadgeText({ text: '' });
      await copy(res.transcript);
      notify('Copied', res.transcript);
    }
  } catch (e) {
    console.error(e);
    notify('Dictation error', String(e.message || e));
  }
}
