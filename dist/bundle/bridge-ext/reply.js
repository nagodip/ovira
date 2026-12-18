// reply.js v3 - live jawab + final jawab; sirf tab jab bridge ne message bheja ho
(() => {
if (window.__bridgeReply3) return; window.__bridgeReply3 = true;
const log = (...a) => console.log("[AI Bridge reply]", ...a);
const rb = document.createElement("div");
rb.style.cssText = "position:fixed;top:30px;right:6px;z-index:2147483647;font:11px sans-serif;padding:3px 7px;border-radius:6px;color:#fff;background:#2a2;pointer-events:none";
rb.textContent = "Reply: ready";
document.documentElement.appendChild(rb);
const setRb = (t, c) => { rb.textContent = "Reply: " + t; rb.style.background = c; };

const SELS = ['[data-message-author-role="assistant"]', '[data-testid="assistant-message"]',
              ".font-claude-response", ".font-claude-message", '[class*="font-claude"]'];
const ACTION = /^(retry|regenerate|good response|bad response|read aloud|give (positive|negative) feedback)/i;
const vis = el => { const r = el.getBoundingClientRect(); return r.width > 0 && r.height > 0; };
const FENCE = String.fromCharCode(96).repeat(3);
const KNOWN = /^(powershell|ps1|pwsh|cmd|bat|batch|bash|sh|shell|python|py|javascript|js|json|html|css|xml|yaml|yml|sql|java|c|cpp|csharp|text|plaintext)$/;
function langOf(pre) {
  for (const h of [pre.querySelector("code"), pre]) {
    if (!h) continue;
    const m = String(h.className || "").match(/language-([\w+#-]+)/);
    if (m) return m[1].toLowerCase();
    const d = h.getAttribute && h.getAttribute("data-language");
    if (d) return d.toLowerCase();
  }
  let n = pre.parentElement;
  for (let i = 0; i < 3 && n; i++, n = n.parentElement) {
    for (const e of n.querySelectorAll("div,span,p")) {
      if (e.children.length || pre.contains(e)) continue;
      const t = (e.textContent || "").trim().toLowerCase();
      if (KNOWN.test(t)) return t;
    }
  }
  return "";
}
function withFences(el) {
  try {
    const orig = el.querySelectorAll("pre");
    const c = el.cloneNode(true);
    c.querySelectorAll("pre").forEach((p, i) => {
      const codeEl = (orig[i] || p).querySelector("code");
      const code = ((codeEl || orig[i] || p).innerText || "").replace(/\s+$/, "");
      const lang = langOf(orig[i] || p) || (/BRIDGE-TASK/.test(code) ? "powershell" : "");
      const d = document.createElement("div");
      d.style.whiteSpace = "pre-wrap";
      d.textContent = "\n" + FENCE + lang + "\n" + code + "\n" + FENCE + "\n";
      p.replaceWith(d);
    });
    c.style.cssText = "position:fixed;left:-99999px;top:0;width:800px";
    document.body.appendChild(c);
    const t = c.innerText; c.remove();
    return t.replace(/[\uE000-\uF8FF]/g, "").trim();
  } catch (e) { return (el.innerText || "").trim(); }
}
function bySelector() {
  for (const sel of SELS) {
    const all = [...document.querySelectorAll(sel)].filter(e => (e.innerText || "").trim());
    const top = all.filter(e => !all.some(o => o !== e && o.contains(e)));
    if (top.length) return { el: top[top.length - 1], how: sel };
  }
  return null;
}
function byToolbar() {
  const btns = [...document.querySelectorAll("button[aria-label]")]
    .filter(b => ACTION.test(b.getAttribute("aria-label") || "") && vis(b));
  if (!btns.length) return null;
  const b = btns[btns.length - 1];
  let n = b.parentElement;
  for (let i = 0; i < 10 && n && n !== document.body; i++, n = n.parentElement)
    if ((n.innerText || "").trim()) return { el: n, how: "toolbar" };
  return null;
}
function find() {
  const f = bySelector() || byToolbar();
  if (f) f.text = (f.el.innerText || "").trim();
  return f;
}
window.__bridgeFind = find;   // content.js send se pehle purana jawab yaad rakhta hai
const streaming = () => !!document.querySelector('button[aria-label*="Stop" i], button[data-testid="stop-button"]');
const post = (type, text) => chrome.runtime.sendMessage({ type, text });

let lastText = "", changedAt = 0, liveAt = 0, liveSent = "";
function tick() {
  const want = window.__bridgeWant;
  if (!want) return;                                  // bridge ne kuch nahi bheja
  const f = find();
  if (!f || f.text === want.old) return;              // naya jawab abhi shuru nahi hua
  const now = Date.now();
  if (f.text !== lastText) { lastText = f.text; changedAt = now; }
  if (streaming() || now - changedAt < 800) {         // abhi likh raha hai: live bhejo
    if (f.text !== liveSent && now - liveAt >= 400) {
      liveSent = f.text; liveAt = now; setRb("live", "#c80");
      post("live", f.text).catch(() => {});
    }
    return;
  }
  window.__bridgeWant = null; lastText = ""; liveSent = "";
  const full = withFences(f.el);
  log("reply finished, sending", full.length, "chars via", f.how);
  post("reply", full)
    .then(r => setRb(r && r.ok ? "sent" : "send FAIL", r && r.ok ? "#27a" : "#c33"))
    .catch(() => setRb("send error", "#c33"));
}
setInterval(tick, 300);
log("loaded v3");
})();