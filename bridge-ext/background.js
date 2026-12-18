// background.js v3 - sirf yahi file local server se baat karti hai
const BASE = "http://127.0.0.1:8765";
const TOKEN = "step1-token";
chrome.runtime.onMessage.addListener((msg, _s, send) => {
  if (msg.type === "next") {
    fetch(BASE + "/next", { headers: { "X-Bridge-Token": TOKEN } })
      .then(r => r.json())
      .then(d => send({ ok: true, data: d }))
      .catch(() => send({ ok: false }));
    return true;
  }
  if (msg.type === "reply" || msg.type === "live") {
    fetch(BASE + "/" + msg.type, {
      method: "POST",
      headers: { "X-Bridge-Token": TOKEN, "Content-Type": "application/json" },
      body: JSON.stringify({ text: msg.text })
    })
      .then(r => send({ ok: r.ok }))
      .catch(() => send({ ok: false }));
    return true;
  }
});