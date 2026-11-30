// Fetches definitions for the content script (avoids page CSP issues) and caches them.
const cache = new Map();

chrome.runtime.onMessage.addListener((msg, _sender, sendResponse) => {
  if (msg?.type !== "define") return;
  const word = msg.word.toLowerCase();
  if (cache.has(word)) {
    sendResponse(cache.get(word));
    return;
  }
  fetch(`https://api.dictionaryapi.dev/api/v2/entries/en/${encodeURIComponent(word)}`)
    .then(async (r) => {
      if (r.status === 404) return { ok: true, entries: [] };
      if (!r.ok) throw new Error(`HTTP ${r.status}`);
      return { ok: true, entries: await r.json() };
    })
    .then((result) => {
      cache.set(word, result);
      sendResponse(result);
    })
    .catch((e) => sendResponse({ ok: false, error: String(e) }));
  return true; // keep the channel open for the async response
});

// Clicking the toolbar icon turns WordLens on/off.
chrome.action.onClicked.addListener(async () => {
  const { enabled = true } = await chrome.storage.local.get("enabled");
  await chrome.storage.local.set({ enabled: !enabled });
  chrome.action.setBadgeText({ text: enabled ? "off" : "" });
});
