"""loop.py - bridge.py ke helper functions (prompt, script nikalna, redact, audit).
Asli entry point: py -3.10 bridge.py"""
import sys, re, time, os, json
from risk import classify

def _app_dir():
    if getattr(sys, "frozen", False):
        return os.path.dirname(sys.executable)
    return os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP = _app_dir()
WS = os.environ.get("AITB_WS", APP)
STEP1 = os.path.join(WS, "step1")
RUN_TIMEOUT, WAIT_TIMEOUT = 120, 180
sys.stdout.reconfigure(encoding="utf-8", errors="replace")

STARTER = """You are the planning brain of "AI Terminal Bridge". You cannot see my PC, but a local engine runs your PowerShell script and sends back the REAL output as my next message. Work in a loop: script -> real output -> next script. Never guess; base every step only on the output I send.
RULES: Windows PowerShell 5.1 only. No admin. User-scope installs only. Never tell me to do anything manually.
EVERY REPLY: exactly ONE ```powershell code block. First lines inside it:
# BRIDGE-TASK: <short-id>
# RISK: low | medium | high
# WHY: <one line>
Last line prints BRIDGE-RESULT: OK or BRIDGE-RESULT: FAIL, decided by real checks. Keep text outside the block to 1 line. Short, idempotent scripts.
When the goal is verified complete by real output, reply with a line: BRIDGE-DONE: <summary> (no code block). If you need a human decision: BRIDGE-ASK: <question>.
If output shows FAIL, fix from the real error. Never send the same script more than twice.
THIS PC (facts, do not guess): plain `python` and `pip` are WRONG (they are ESP-IDF). Always use `py -3.10` (Python 3.10.10). Install with `py -3.10 -m pip install --user <pkg>`. Check packages with `py -3.10 -c "import importlib.metadata as m;print(m.version('<pkg>'))"`. Do not search for Python elsewhere and do not touch any path outside C:/Users/hp/AI-Terminal-Bridge. Workspace: C:/Users/hp/AI-Terminal-Bridge.
CHAT: If my message needs no action on this PC (greeting, small talk, general question), do NOT write a script. Reply with one line: BRIDGE-CHAT: <your short answer>.
FINAL: If one script fully completes and verifies the goal by itself, add the line # FINAL: yes right after # WHY. Then I will not send the output back to you."""

STARTER = STARTER.replace("C:/Users/hp/AI-Terminal-Bridge", WS.replace("\\", "/"))

def is_fresh(t):
    return re.search(r"(?m)^\s*(#\s*BRIDGE-TASK:|BRIDGE-DONE:|BRIDGE-ASK:|BRIDGE-CHAT:)", t or "") is not None

def clean(s):
    s = re.sub(r"^\s*Claude responded:\s*", "", s)
    s = re.sub(r"\s*(just now|\d+\s+(second|minute|hour)s?\s+ago)\s*$", "", s)
    return s.strip()

def extract_script(text):
    rx = r"(?ms)^[ \t]*`{3}powershell[ \t]*\r?\n(.*?)^[ \t]*`{3}[ \t]*$"
    for m in re.finditer(rx, text or ""):
        code = m.group(1).strip()
        if re.search(r"(?m)^\s*#\s*BRIDGE-TASK:", code) and "BRIDGE-RESULT" in code:
            return code
    return extract_script_old(text)

def extract_script_old(text):
    lines = (text or "").splitlines()
    s = next((i for i, l in enumerate(lines) if re.match(r"\s*#\s*BRIDGE-TASK:", l)), None)
    if s is None: return None
    code = "\n".join(lines[s:]).rstrip()
    return code if "BRIDGE-RESULT" in code else None

REDACT = [(r"(?i)\b(api[_-]?key|token|secret|password|passwd)\b\s*[:=]\s*\S+", r"\1=[REDACTED]"),
          (r"\b(sk|ghp|gho|xox[bp])[-_][A-Za-z0-9_-]{16,}", "[REDACTED]"),
          (r"[A-Za-z0-9+/=_-]{40,}", "[REDACTED-LONG]")]
def redact(s):
    for rx, rep in REDACT: s = re.sub(rx, rep, s)
    return s
def trim(s, n=3000):
    return s if len(s) <= n else s[:n // 2] + "\n...[kata hua]...\n" + s[-n // 2:]

_HERE = APP if getattr(sys, "frozen", False) else os.path.dirname(os.path.abspath(__file__))
AUDIT = os.path.join(_HERE, "audit.jsonl")
STOPF = os.path.join(_HERE, "STOP")
def audit(**kw):
    try:
        kw["time"] = time.strftime("%Y-%m-%dT%H:%M:%S")
        with open(AUDIT, "a", encoding="utf-8") as f:
            f.write(json.dumps(kw, ensure_ascii=False) + "\n")
    except Exception:
        pass