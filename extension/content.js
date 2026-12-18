(() => {
if (window.__bridge) return; window.__bridge = true;

// ---------- Overlay panel (Shadow DOM: page ki CSS isse chhoo nahi sakti) ----------
const host = document.createElement('div');
host.style.cssText = 'all:initial;position:fixed;z-index:2147483647;right:12px;bottom:12px;';
const root = host.attachShadow({ mode: 'open' });
root.innerHTML = `
<style>
 .p{font:12px sans-serif;background:#111;color:#eee;padding:8px;border-radius:8px;width:270px}
 button{margin:2px;cursor:pointer} textarea{width:100%;height:80px;box-sizing:border-box}
 #log{max-height:100px;overflow:auto;white-space:pre-wrap;color:#9f9}
</style>
<div class="p"><b>AI Bridge</b><br>
 <button id="scan">Scan</button><button id="run">Run</button>
 <button id="stop">STOP</button><label><input type="checkbox" id="auto"> auto</label>
 <textarea id="plan" placeholder='[{"do":"goto","url":"https://example.com"},{"do":"click","text":"More"}]'></textarea>
 <div id="step"></div><div id="log"></div></div>`;
document.documentElement.appendChild(host);
const $ = id => root.getElementById(id);
const log = m => { $('log').textContent += m + '\n'; };

// ---------- Visual layer: elements ke upar boxes ----------
const layer = document.createElement('div');
layer.style.cssText = 'all:initial;position:fixed;inset:0;z-index:2147483646;pointer-events:none;';
document.documentElement.appendChild(layer);
const clear = () => { layer.innerHTML = ''; };
function box(r, label, color) {
  const d = document.createElement('div');
  d.style.cssText = `position:fixed;left:${r.left}px;top:${r.top}px;width:${r.width}px;height:${r.height}px;border:2px solid ${color};font:11px sans-serif;color:${color};`;
  d.textContent = label; layer.appendChild(d);
}

// ---------- Machine view: page ke interactive elements ki list ----------
const SEL = 'a[href],button,input,textarea,select,[role=button],[contenteditable=true]';
function scan() {
  return [...document.querySelectorAll(SEL)]
    .filter(e => { const r = e.getBoundingClientRect(); return r.width > 0 && r.height > 0; })
    .map((e, i) => ({
      id: i, el: e, tag: e.tagName.toLowerCase(),
      text: (e.innerText || e.value || e.placeholder || e.getAttribute('aria-label') || '').trim().slice(0, 40)
    }));
}
// Target: id se ya text se (text zyada stable hai, page badalne par id badal jaati hai)
function find(s) {
  const list = scan();
  if (s.id != null) return list[s.id]?.el;
  const t = (s.text || '').toLowerCase();
  return list.find(x => x.text.toLowerCase().includes(t))?.el;
}

$('scan').onclick = () => {
  clear(); $('log').textContent = '';
  const list = scan();
  list.forEach(x => box(x.el.getBoundingClientRect(), x.id, 'dodgerblue')); // visual
  list.slice(0, 30).forEach(x => log(`${x.id} <${x.tag}> ${x.text}`));       // machine
};

// ---------- Approval: step dikhao, Approve/Cancel ----------
let pending = null;
function confirmStep(s) {
  return new Promise(res => {
    pending = res;
    $('step').innerHTML = `Next: <code>${JSON.stringify(s)}</code><br>
      <button id="ok">Approve</button><button id="no">Cancel</button>`;
    $('ok').onclick = () => { $('step').innerHTML = ''; pending = null; res(true); };
    $('no').onclick = () => { $('step').innerHTML = ''; pending = null; res(false); };
  });
}
async function stopAll() {
  await chrome.storage.local.set({ queue: [] });
  if (pending) { pending(false); pending = null; }
  $('step').innerHTML = ''; clear();
}
$('stop').onclick = async () => { await stopAll(); log('STOPPED'); };

// ---------- Plan runner (queue storage mein, taaki navigation ke baad bhi chale) ----------
$('run').onclick = async () => {
  let plan;
  try { plan = JSON.parse($('plan').value); } catch { return log('Plan JSON galat hai'); }
  await chrome.storage.local.set({ queue: plan, auto: $('auto').checked });
  next();
};

async function next() {
  const { queue = [], auto = false } = await chrome.storage.local.get(['queue', 'auto']);
  if (!queue.length) return log('DONE');
  const s = queue[0]; clear();
  let el = null;
  if (s.do === 'click' || s.do === 'type') {
    el = find(s);
    if (!el) { log('FAIL: element nahi mila ' + JSON.stringify(s)); return stopAll(); }
    el.scrollIntoView({ block: 'center' });
    await new Promise(r => setTimeout(r, 200));       // scroll settle
    box(el.getBoundingClientRect(), '▶', 'red');      // kya karne wala hai, wo dikhao
  }
  if (!auto && !(await confirmStep(s))) { log('CANCELLED'); return stopAll(); }
  await chrome.storage.local.set({ queue: queue.slice(1) }); // pehle queue aage badhao

  if (s.do === 'goto') {
    if (!/^https?:\/\//.test(s.url)) { log('BLOCKED: sirf http/https'); return stopAll(); }
    location.href = s.url; return;                    // naya page load hoga, wahan se resume
  }
  if (s.do === 'click') { el.click(); log('clicked: ' + (s.text ?? s.id)); }
  if (s.do === 'type') {
    if (el.type === 'password') { log('BLOCKED: password field'); return stopAll(); }
    if (el.isContentEditable) { el.focus(); document.execCommand('insertText', false, s.text); }
    else {
      // React/Vue inputs ke liye native setter + input event
      const proto = el.tagName === 'TEXTAREA' ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype;
      Object.getOwnPropertyDescriptor(proto, 'value').set.call(el, s.text);
      el.dispatchEvent(new Event('input', { bubbles: true }));
    }
    log('typed: ' + s.text);
  }
  if (s.do === 'wait') await new Promise(r => setTimeout(r, s.ms || 1000));
  setTimeout(next, 500);
}

// Navigation ke baad agar queue bachi hai to resume karo
chrome.storage.local.get('queue').then(({ queue = [] }) => { if (queue.length) setTimeout(next, 800); });
})();