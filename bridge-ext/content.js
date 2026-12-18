// content.js v2 - SMART: finds the chat box and send button by itself
(() => {
if (window.__bridge2) return; window.__bridge2 = true;
const sleep = ms => new Promise(r => setTimeout(r, ms));
const log = (...a) => console.log("[AI Bridge v2]", ...a);

// ---- status badge (click it = test detection, nothing is sent) ----
const badge = document.createElement("div");
badge.style.cssText = "position:fixed;top:6px;right:6px;z-index:2147483647;font:11px sans-serif;padding:3px 7px;border-radius:6px;color:#fff;background:#888;cursor:pointer";
badge.textContent = "Bridge: ...";
document.documentElement.appendChild(badge);
const setBadge = (t, c) => { badge.textContent = "Bridge: " + t; badge.style.background = c; };

// ---- helpers ----
function vis(el, minW = 0, minH = 0) {
  const r = el.getBoundingClientRect(), s = getComputedStyle(el);
  return r.width >= minW && r.height >= minH && s.display !== "none" && s.visibility !== "hidden"
      && r.bottom > 0 && r.top < innerHeight && r.right > 0 && r.left < innerWidth;
}
function labelOf(el) {
  const ph = el.querySelector ? el.querySelector("[data-placeholder]") : null;
  return [el.getAttribute("aria-label"), el.getAttribute("placeholder"), el.getAttribute("data-placeholder"),
          ph && ph.getAttribute("data-placeholder"), el.getAttribute("data-testid"),
          el.getAttribute("title"), el.id].filter(Boolean).join(" ").toLowerCase();
}
function flash(el, color) {                 // coloured outline so YOU can see what was found
  if (!el) return;
  const old = el.style.outline;
  el.style.outline = "3px solid " + color;
  setTimeout(() => { el.style.outline = old; }, 1800);
}

// ---- SMART chat box finder: every visible editable thing gets a score ----
function inputScore(el) {
  const r = el.getBoundingClientRect(), lab = labelOf(el);
  let s = 0;
  if (/message|reply|ask|prompt|chat|write|type|talk/.test(lab)) s += 40;   // looks like a chat box
  if (el.matches("#prompt-textarea, .ProseMirror, [role='textbox']")) s += 30;
  if (el.isContentEditable || el.tagName === "TEXTAREA") s += 10;
  s += (r.top / innerHeight) * 30;                                          // chat box sits low on screen
  s += Math.min(r.width / innerWidth, 1) * 15;                              // and is wide
  if (el.closest("form")) s += 10;
  if (/search|find|filter/.test(lab) || el.type === "search" || el.type === "password") s -= 60;
  if (el.closest("header, nav")) s -= 40;
  return s;
}
function getInput() {
  const list = [...document.querySelectorAll(
    'textarea, input[type="text"], [role="textbox"], [contenteditable]:not([contenteditable="false"])')]
    .filter(el => vis(el, 80, 16))
    .map(el => ({ el, s: inputScore(el) }))
    .sort((a, b) => b.s - a.s);
  return list.length ? list[0].el : null;
}

// ---- SMART send button finder: buttons near the chat box, scored ----
function btnScore(b, input) {
  const t = (labelOf(b) + " " + (b.innerText || "")).toLowerCase();
  const r = b.getBoundingClientRect(), ir = input.getBoundingClientRect();
  let s = 0;
  if (/\b(send|submit|ask|reply)\b/.test(t)) s += 50;
  if (b.type === "submit") s += 30;
  if (b.querySelector("svg") && !(b.innerText || "").trim()) s += 10;
  if (r.left > ir.left + ir.width * 0.5) s += 15;                           // send is on the right side
  if (/attach|upload|file|plus|add|voice|mic|record|dictat|stop|model|tool|search|menu|more|think|research|copy|share|new chat|style/.test(t)) s -= 60;
  return s;
}
function getSendBtn(input) {
  let node = input;
  for (let i = 0; i < 7 && node.parentElement; i++) {                       // widen search step by step
    node = node.parentElement;
    const best = [...node.querySelectorAll('button, [role="button"]')]
      .filter(b => vis(b, 8, 8) && !b.disabled && b.getAttribute("aria-disabled") !== "true")
      .map(b => ({ b, s: btnScore(b, input) }))
      .filter(x => x.s >= 30)
      .sort((a, b) => b.s - a.s);
    if (best.length) return best[0].b;
  }
  return null;
}

// click badge = show what was found (nothing is typed or sent)
badge.onclick = () => {
  const el = getInput();
  if (!el) { setBadge("box nahi mila", "#c33"); log("test: chat box NOT found"); return; }
  flash(el, "lime");
  log("test: chat box found:", el.tagName, labelOf(el));
};

async function typeAndSend(text) {
  const el = getInput();
  if (!el) { log("FAIL: chat box nahi mila"); setBadge("box nahi mila", "#c33"); return false; }
  flash(el, "lime");
  el.focus();
  if (el.tagName === "TEXTAREA" || el.tagName === "INPUT") {                // plain box
    const proto = el.tagName === "TEXTAREA" ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype;
    Object.getOwnPropertyDescriptor(proto, "value").set.call(el, text);
    el.dispatchEvent(new Event("input", { bubbles: true }));
  } else {                                                                  // rich editor
    document.execCommand("selectAll");
    document.execCommand("insertText", false, text);
  }
  await sleep(600);                                                         // let send button enable
  const norm = s => (s || "").replace(/\s+/g, " ").trim();
  const probe = norm(text).slice(0, 20);
  if (!norm(el.value ?? el.innerText).includes(probe)) { log("FAIL: text box mein dikha nahi"); return false; }
  const btn = getSendBtn(el);
  const _f = window.__bridgeFind && window.__bridgeFind(); window.__bridgeWant = { old: _f ? _f.text : "" }; if (btn) { flash(btn, "dodgerblue"); btn.click(); log("sent via button:", labelOf(btn)); }
  else {
    for (const type of ["keydown", "keypress", "keyup"])
      el.dispatchEvent(new KeyboardEvent(type, { key: "Enter", code: "Enter", keyCode: 13, which: 13, bubbles: true, cancelable: true }));
    log("sent via Enter key (send button nahi mila)");
  }
  await sleep(1200);                                                        // verify: box should be empty now
  if (norm(el.value ?? el.innerText).includes(probe)) log("WARN: text abhi bhi box mein hai, send shayad nahi hua");
  return true;
}

let busy = false;
async function poll() {
  if (busy) return; busy = true;
  try {
    const r = await chrome.runtime.sendMessage({ type: "next" });
    if (!r || !r.ok) { setBadge("server off", "#c33"); return; }
    setBadge("on", "#2a2");
    if (r.data && r.data.text) { log("got:", r.data.text.slice(0, 60)); await typeAndSend(r.data.text); }
  } catch (e) { setBadge("error", "#c33"); }
  finally { busy = false; }
}
setInterval(poll, 500);
log("loaded");
})();
