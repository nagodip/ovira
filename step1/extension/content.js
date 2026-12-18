// content.js - find chat input box, type the text, press send
(() => {
if (window.__bridge1) return; window.__bridge1 = true;
const sleep = ms => new Promise(r => setTimeout(r, ms));
const log = (...a) => console.log("[AI Bridge]", ...a);

// small status badge (green = server reachable, red = server off)
const badge = document.createElement("div");
badge.style.cssText = "position:fixed;top:6px;right:6px;z-index:2147483647;font:11px sans-serif;padding:2px 6px;border-radius:6px;color:#fff;background:#888;pointer-events:none";
badge.textContent = "Bridge: ...";
document.documentElement.appendChild(badge);
const setBadge = (t, c) => { badge.textContent = "Bridge: " + t; badge.style.background = c; };

// Input box: try known selectors, then generic ones
function getInput() {
  return document.querySelector("#prompt-textarea")
      || document.querySelector('div.ProseMirror[contenteditable="true"]')
      || document.querySelector('div[contenteditable="true"][role="textbox"]')
      || document.querySelector('div[contenteditable="true"]')
      || document.querySelector("textarea");
}
// Send button: known labels, else Enter key
function getSendBtn() {
  return document.querySelector('button[data-testid="send-button"]')
      || document.querySelector('button[aria-label="Send message"]')
      || document.querySelector('button[aria-label="Send Message"]')
      || [...document.querySelectorAll("button[aria-label]")]
           .find(b => /^send/i.test(b.getAttribute("aria-label")));
}

async function typeAndSend(text) {
  const el = getInput();
  if (!el) { log("FAIL: input box nahi mila"); return false; }
  el.focus();
  if (el.tagName === "TEXTAREA") {          // plain textarea (React-safe setter)
    Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype, "value").set.call(el, text);
    el.dispatchEvent(new Event("input", { bubbles: true }));
  } else {                                  // rich editor (ProseMirror)
    document.execCommand("selectAll");
    document.execCommand("insertText", false, text);
  }
  await sleep(500);                         // let the editor/send button update
  const got = el.value ?? el.innerText ?? "";
  const probe = text.split("\n")[0].trim().slice(0, 20);
  if (!got.includes(probe)) { log("FAIL: text box mein dikha nahi"); return false; }
  const btn = getSendBtn();
  if (btn && !btn.disabled) { btn.click(); log("sent via button"); }
  else {
    el.dispatchEvent(new KeyboardEvent("keydown", { key: "Enter", code: "Enter", keyCode: 13, which: 13, bubbles: true }));
    log("sent via Enter key");
  }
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
setInterval(poll, 2000);
log("loaded");
})();
