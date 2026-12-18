// background.js - only this file talks to localhost (page CSP cannot block it)
const BASE = "http://127.0.0.1:8765";
const TOKEN = "step1-token";
chrome.runtime.onMessage.addListener((msg, _sender, send) => {
  if (msg.type === "next") {
    fetch(BASE + "/next", { headers: { "X-Bridge-Token": TOKEN } })
      .then(r => r.json())
      .then(d => send({ ok: true, data: d }))
      .catch(() => send({ ok: false }));
    return true; // keep channel open for async reply
  }
});
