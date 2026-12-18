"""bridge.py v5 - one terminal, two modes.
  1 = terminal : normal commands (cd, dir, copy ...) run right here, inside the bridge
  2 = chat     : talk to the AI in your browser tab; scripts in its replies appear as
                 purple boxes - press Up/Down to select one (turns green), Enter to run
usage: py -3.10 bridge.py"""
import sys, os, re, json, time, shutil, subprocess, threading
from collections import deque
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from loop import WS, STEP1, RUN_TIMEOUT, WAIT_TIMEOUT, redact, trim, classify, audit

TOKEN, PORT = "step1-token", 8765
EXT_ORIGIN = "chrome-extension://bkcijldfebkfdagbmnomphaijghhghjo"
def _load_allowed():
    ids = {EXT_ORIGIN, "chrome-extension://hbkphdbamcchppfgmgodklnjchlaidoc"}
    for d in (os.path.dirname(os.path.abspath(sys.executable)), os.path.dirname(os.path.abspath(__file__)), os.getcwd()):
        for f in (os.path.join(d, "extension-id.txt"), os.path.join(os.path.dirname(d), "extension-id.txt")):
            try:
                v = open(f, encoding="utf-8-sig").read().strip()
                if re.fullmatch(r"[a-p]{32}", v): ids.add("chrome-extension://" + v)
            except Exception: pass
    return ids
ALLOWED = _load_allowed()
Q = deque()
CV = threading.Condition()
REPLY = {"seq": 0, "text": ""}   # final reply from the chat tab
LIVE = {"seq": 0, "text": ""}    # text while the AI is still typing (not shown any more)

class H(BaseHTTPRequestHandler):
    def _cors(self):
        if self.headers.get("Origin", "") in ALLOWED:
            self.send_header("Access-Control-Allow-Origin", self.headers.get("Origin"))
            self.send_header("Access-Control-Allow-Headers", "X-Bridge-Token, Content-Type")
            self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
            self.send_header("Access-Control-Allow-Private-Network", "true")
            self.send_header("Vary", "Origin")
    def _send(self, obj, code=200):
        b = json.dumps(obj).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(b)))
        self._cors(); self.end_headers(); self.wfile.write(b)
    def _auth(self):
        return (self.headers.get("Host", "") in ("127.0.0.1:%d" % PORT, "localhost:%d" % PORT)
                and self.headers.get("Origin", EXT_ORIGIN) in ALLOWED
                and self.headers.get("X-Bridge-Token") == TOKEN)
    def _body_text(self):
        n = int(self.headers.get("Content-Length", 0))
        return json.loads(self.rfile.read(n).decode("utf-8")).get("text", "")
    def do_OPTIONS(self):
        self.send_response(204); self._cors()
        self.send_header("Content-Length", "0"); self.end_headers()
    def do_POST(self):
        if not self._auth(): return self._send({"error": "denied"}, 403)
        if self.path == "/say":
            t = self._body_text()
            if t.strip(): Q.append(t)
            return self._send({"queued": len(Q)})
        if self.path in ("/reply", "/live"):
            box = REPLY if self.path == "/reply" else LIVE
            t = self._body_text()
            with CV:
                box["seq"] += 1; box["text"] = t; s = box["seq"]; CV.notify_all()
            return self._send({"seq": s})
        self._send({"error": "not found"}, 404)
    def do_GET(self):
        if not self._auth(): return self._send({"error": "denied"}, 403)
        if self.path == "/next": return self._send({"text": Q.popleft()} if Q else {})
        if self.path == "/reply": return self._send(REPLY if REPLY["seq"] else {})
        self._send({"error": "not found"}, 404)
    def log_message(self, *a): pass

def start_server():
    srv = ThreadingHTTPServer(("127.0.0.1", PORT), H)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv

# ---------------------------------------------------------------- look & feel
os.system("")  # turn on ANSI colours in the Windows console
_G, _R, _Y, _D, _X = "\033[32m", "\033[31m", "\033[33m", "\033[90m", "\033[0m"
_P, _PB = "\033[38;5;141m", "\033[1;38;5;183m"   # purple (code boxes), bright purple
_GL = "\033[1;38;5;120m"                          # light green (selected box)
_DANGER = re.compile(r"(?i)(Remove-Item|Invoke-WebRequest|Invoke-Expression|Start-Process|Set-ExecutionPolicy|\biex\b|\breg\s|HKLM|HKCU|-Force|\bformat\b|\bdel\s|\brmdir\b|\brd\s)")

INTRO = ("Hi! I'm chatting with you through a small program called Bridge. It connects my PowerShell/CMD "
         "terminal directly to you: what I type there reaches you here, and your replies appear in my terminal. "
         "Just reply normally, like a regular chat. If you want me to run something, put it in a normal code block "
         "with the language name (powershell, cmd, python, etc.) and I'll choose whether to run it.")

STATE = {"intro_on": True, "intro_pending": True}
CWD = os.getcwd()
LAST = {"blocks": [], "parts": [], "rows": 0}

def term_width():
    return max(40, min(shutil.get_terminal_size((100, 30)).columns, 110))

# ---------------------------------------------------------------- reply handling
def clean(s):
    s = s or ""
    had = re.match(r"^\s*(Claude|ChatGPT)\s+responded:\s*", s)
    s = re.sub(r"^\s*(Claude|ChatGPT)\s+responded:\s*", "", s)
    for _ in range(3):
        s = re.sub(r"\s*(just now|\d+\s+(second|minute|hour)s?\s+ago|\d{1,2}:\d{2}\s*[AaPp][Mm])\s*$", "", s)
    s = s.strip()
    if had:   # the page repeats the first line as hidden text; drop that copy
        lines = s.split("\n")
        first = lines[0].strip()
        rest = [l for l in lines[1:] if l.strip()]
        if first and rest and rest[0].strip().startswith(first):
            s = "\n".join(lines[1:]).strip()
    return s

FENCE_RX = re.compile(r"(?ms)^[ \t]*`{3}([^\n`]*)\r?\n(.*?)^[ \t]*`{3}[ \t]*$")
LANG_MAP = {"powershell": "powershell", "ps1": "powershell", "ps": "powershell", "pwsh": "powershell", "posh": "powershell",
            "cmd": "cmd", "bat": "cmd", "batch": "cmd", "dos": "cmd",
            "python": "python", "py": "python", "python3": "python"}

def guess_lang(code):
    if re.search(r"(?m)^\s*(import \w+|from [\w.]+ import |def \w+\(|print\()", code): return "python"
    if re.search(r"(?im)^\s*(@echo\b|rem\s|goto\s|set /p|%~dp0)", code): return "cmd"
    if re.search(r"(?im)(\bGet-\w+|\bSet-\w+|\bNew-Item|\bWrite-Host|\bInvoke-\w+|^\s*\$\w+\s*=|^\s*cd\s+\S)", code): return "powershell"
    if re.search(r"(?im)^\s*(py|python|where\.exe|node|npm|git|dir|ls|echo)\b", code): return "powershell"
    return ""

def split_reply(text):
    parts, pos, n = [], 0, 0
    for m in FENCE_RX.finditer(text):
        if m.start() > pos: parts.append({"t": "text", "s": text[pos:m.start()]})
        lang, code = m.group(1).strip().lower(), m.group(2).rstrip()
        kind = LANG_MAP.get(lang, "") if lang else guess_lang(code)
        if not kind and not lang: kind = guess_lang(code)
        label = lang if lang else (kind + " (guessed)" if kind else "code")
        n += 1
        parts.append({"t": "code", "n": n, "lang": lang, "kind": kind, "label": label, "code": code})
        pos = m.end()
    if pos < len(text): parts.append({"t": "text", "s": text[pos:]})
    return parts

def box_lines(b, selected=False):
    c = _GL if selected else _P
    w = term_width() - 1
    label = " %s  [%d]%s%s " % (b["label"], b["n"], "" if b["kind"] else "  (not runnable here)", "  SELECTED" if selected else "")
    out = [c + "\u256d\u2500" + label + "\u2500" * max(2, w - len(label) - 2) + _X]
    for l in b["code"].replace("\t", "    ").splitlines():
        l = l[:w - 3]
        out.append(c + "\u2502 " + _DANGER.sub(lambda m: _R + m.group(0) + c, l) + _X)
    out.append(c + "\u2570" + "\u2500" * (w - 1) + _X)
    return out

def render_reply(parts, sel=None):
    real = shutil.get_terminal_size((100, 30)).columns
    lines, rows = [], 0
    for p in parts:
        if p["t"] == "text":
            s = re.sub(r"\n{3,}", "\n\n", p["s"].strip("\n"))
            if s.strip():
                for l in s.split("\n"):
                    lines.append(l); rows += max(1, -(-len(l) // real))
        else:
            bl = box_lines(p, p["n"] == sel)
            lines += [""] + bl + [""]; rows += len(bl) + 2
    return lines, rows

def show_reply(parts, sel=None):
    lines, rows = render_reply(parts, sel)
    print("\n".join(lines))
    return rows

# ---------------------------------------------------------------- talking to the chat tab
def wait_reply(seq0):
    t0 = time.time()
    while time.time() - t0 < WAIT_TIMEOUT:
        with CV:
            CV.wait(0.5)
            final = REPLY["text"] if REPLY["seq"] > seq0 else None
        if final is not None:
            sys.stdout.write("\r" + " " * 40 + "\r"); sys.stdout.flush(); return final
        sys.stdout.write("\r" + _D + "waiting for reply... %ds" % (time.time() - t0) + _X); sys.stdout.flush()
    sys.stdout.write("\n"); return None

def send_to_chat(text):
    if STATE["intro_on"] and STATE["intro_pending"]:
        text = INTRO + "\n\n" + text
        STATE["intro_pending"] = False
    with CV: seq0 = REPLY["seq"]
    Q.append(text)
    return wait_reply(seq0)

# ---------------------------------------------------------------- arrow-key selection
def select_block(parts, blocks, rows):
    try:
        import msvcrt
    except ImportError:
        a = input("script number to run (Enter = skip): ").strip()
        return next((b for b in blocks if a.isdigit() and b["n"] == int(a)), None)
    n, sel = len(blocks), None
    can_redraw = rows + 2 < shutil.get_terminal_size((100, 30)).lines
    def status():
        s = "Up/Down = select   Enter = run   Esc = skip"
        return _D + s + _X + ("   " + _GL + "selected: [%d]" % blocks[sel]["n"] + _X if sel is not None else "")
    print(status())
    while True:
        ch = msvcrt.getwch()
        if ch in ("\x00", "\xe0"):
            k = msvcrt.getwch()
            if k not in ("H", "P"): continue
            if n == 1: sel = 0 if sel is None else None
            elif sel is None: sel = 0 if k == "P" else n - 1
            else: sel = (sel + (1 if k == "P" else -1)) % n
            if can_redraw:
                sys.stdout.write("\033[%dA\033[J" % (rows + 1))
                show_reply(parts, blocks[sel]["n"] if sel is not None else None)
                print(status())
            else:
                sys.stdout.write("\r\033[2K" + status()); sys.stdout.flush()
        elif ch == "\r":
            if sel is not None: return blocks[sel]
        elif ch == "\x1b": return None
        elif ch == "\x03": raise KeyboardInterrupt

# ---------------------------------------------------------------- running a chosen script
def py_cmd():
    if shutil.which("py"): return ["py", "-3"]
    if shutil.which("python"): return ["python"]
    return None

def run_block(b):
    kind, code = b["kind"], b["code"]
    ext = {"powershell": ".ps1", "cmd": ".cmd", "python": ".py"}[kind]
    d = os.path.join(STEP1, "blocks"); os.makedirs(d, exist_ok=True)
    path = os.path.join(d, "run_%s%s" % (time.strftime("%Y%m%d_%H%M%S"), ext))
    with open(path, "w", encoding="utf-8-sig" if kind == "powershell" else "utf-8", newline="\r\n" if kind == "cmd" else None) as f:
        f.write(code + "\n")
    try: r = classify(code, WS)
    except Exception: r = {"final": "medium", "reasons": ["risk check failed"]}
    print("RISK:", r.get("final"), r.get("reasons"))
    if r.get("final") == "high":
        print(_R + "HIGH risk script." + _X)
        if input("Type RUN (capital letters) to run it anyway: ").strip() != "RUN":
            print("skipped."); audit(event="SKIPPED", risk="high", script=path); return None
    elif r.get("final") == "medium":
        if input("Medium risk. Run it? (y/n): ").strip().lower() != "y":
            print("skipped."); audit(event="SKIPPED", risk="medium", script=path); return None
    if kind == "powershell": cmd = ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", path]
    elif kind == "cmd": cmd = ["cmd", "/c", path]
    else:
        py = py_cmd()
        if not py: print(_R + "Python was not found on this PC (no 'py' launcher)." + _X); return None
        cmd = py + [path]
    print(_D + "running in " + CWD + " ..." + _X); t1 = time.time()
    try:
        p = subprocess.run(cmd, cwd=CWD, capture_output=True, text=True, encoding="utf-8", errors="replace",
                           timeout=RUN_TIMEOUT, env=dict(os.environ, PYTHONIOENCODING="utf-8"))
        out = p.stdout.strip() + (("\nSTDERR:\n" + p.stderr.strip()) if p.stderr.strip() else "")
        status = "OK" if p.returncode == 0 else "FAIL (exit %d)" % p.returncode
    except subprocess.TimeoutExpired:
        out, status = "TIMEOUT", "FAIL (timeout)"
    print(_D + "--- output ---" + _X + "\n" + out + "\n" + _D + "--------------" + _X)
    print((_G if status == "OK" else _R) + status + _X + _D + "   (%.1fs)" % (time.time() - t1) + _X)
    audit(event="run", kind=kind, risk=r.get("final"), script=path, status=status, output=trim(redact(out), 600))
    return status, out

def pick_and_run():
    blocks = LAST["blocks"]
    if not blocks: return None
    b = select_block(LAST["parts"], blocks, LAST["rows"])
    if b is None:
        print(_D + "skipped (type /pick to choose again)." + _X); return None
    res = run_block(b)
    if res is None: return None
    status, out = res
    a = input(_P + "Send the output to the AI? " + _X + "(y = yes, e = add a note, Enter = no): ").strip().lower()
    if a in ("y", "e"):
        note = ("\nMy note: " + input("note> ").strip()) if a == "e" else ""
        return "I ran script [%d] (%s). Output:\n%s%s" % (b["n"], status, trim(redact(out)), note)
    return None

def chat_turn(text):
    reply = send_to_chat(text)
    if reply is None:
        print(_R + "No reply in %d s. Is the chat tab open with the extension on?" % WAIT_TIMEOUT + _X); return None
    parts = split_reply(clean(reply))
    LAST["parts"] = parts
    LAST["rows"] = show_reply(parts)
    LAST["blocks"] = [p for p in parts if p["t"] == "code" and p["kind"]]
    return pick_and_run()

def chat_loop(text):
    while text:
        text = chat_turn(text)

# ---------------------------------------------------------------- terminal mode
def run_terminal(line):
    global CWD
    m = re.match(r"(?i)^(cd|chdir|set-location|sl)(\s+(.*))?$", line)
    if m:
        arg = (m.group(3) or "").strip()
        if re.match(r"(?i)^/d\s+", arg): arg = arg[3:].strip()
        arg = arg.strip('"').strip("'")
        if arg in ("", "~"): arg = os.path.expanduser("~")
        target = os.path.normpath(os.path.join(CWD, os.path.expandvars(os.path.expanduser(arg))))
        if os.path.isdir(target): CWD = target; os.chdir(target)
        else: print(_R + "Path not found: " + target + _X)
        return
    if re.fullmatch(r"[A-Za-z]:", line):
        if os.path.isdir(line + "\\"): CWD = line.upper() + "\\"; os.chdir(CWD)
        else: print(_R + "Drive not found." + _X)
        return
    try: subprocess.run(["powershell", "-NoProfile", "-Command", line], cwd=CWD)
    except KeyboardInterrupt: print("^C")

HELP = """  1 or /1     terminal mode (normal commands run here, inside the bridge)
  2 or /2     chat mode (talk to the AI in your browser tab)
  /pick       choose again from the scripts in the AI's last reply
  /intro      send the short intro again with your next message (use after opening a new chat)
  /intro off  never send the intro   (/intro on = back to normal)
  /exit       quit"""

def main():
    global CWD
    try:
        start_server()
    except OSError as e:
        print("Server did not start (port 8765 busy?). Close the other bridge window.", e); return 1
    CWD = os.getcwd(); mode = 2
    print(_PB + "AI Terminal Bridge v5" + _X + "   1 = terminal   2 = chat   /help")
    print("Server running on 127.0.0.1:%d. You are in chat mode: type a message and press Enter." % PORT)
    while True:
        try:
            prompt = "\n" + (_P + "[chat]" + _X + " > " if mode == 2 else _G + "[terminal] " + _X + CWD + "> ")
            line = input(prompt).strip()
        except (EOFError, KeyboardInterrupt): print(); break
        if not line: continue
        low = line.lower()
        if low in ("/exit", "/quit") or (mode == 1 and low == "exit"): break
        if low in ("1", "/1"): mode = 1; print(_G + "terminal mode" + _X + " - normal commands run here."); continue
        if low in ("2", "/2"): mode = 2; print(_P + "chat mode" + _X + " - messages go to the AI."); continue
        if low == "/help": print(HELP); continue
        if low in ("/intro", "/intro on"): STATE["intro_on"] = True; STATE["intro_pending"] = True; print("intro will go with your next chat message."); continue
        if low == "/intro off": STATE["intro_on"] = False; print("intro is off."); continue
        if low == "/pick":
            try:
                LAST["rows"] = show_reply(LAST["parts"])
                chat_loop(pick_and_run())
            except KeyboardInterrupt: print("\ncancelled.")
            continue
        try:
            if mode == 1: run_terminal(line)
            else: chat_loop(line)
        except KeyboardInterrupt: print("\ncancelled (Ctrl+C).")
        except Exception as e: print("ERROR:", e)
    return 0

if __name__ == "__main__":
    sys.exit(main())