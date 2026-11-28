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

async function copy(text) {
  if (!(await chrome.offscreen.hasDocument())) {
    await chrome.offscreen.createDocument({ url: 'offscreen.html', reasons: ['CLIPBOARD'], justification: 'Copy transcript' });
  }
  await chrome.runtime.sendMessage({ type: 'copy', text });
}

function notify(title, message) {
  chrome.notifications.create({ type: 'basic', iconUrl: 'icon.png', title, message: message.slice(0, 200) });
}

chrome.commands.onCommand.addListener(async (cmd) => {
  if (cmd !== 'toggle-dictation') return;
  try {
    const tab = await getTab();
    const res = await chrome.tabs.sendMessage(tab.id, { type: 'toggle' });
    if (res?.error) {
      console.warn(res);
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
});
