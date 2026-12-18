import shutil, py_compile
p = r"C:\Users\hp\AI-Terminal-Bridge\engine\loop.py"
s = open(p, encoding="utf-8").read()
shutil.copy(p, p + ".prepatch")
subs = [
(r'''WS = r"C:\Users\hp\AI-Terminal-Bridge"
STEP1 = WS + r"\step1"
''', r'''def _app_dir():
    if getattr(sys, "frozen", False):
        return os.path.dirname(sys.executable)
    return os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP = _app_dir()
WS = os.environ.get("AITB_WS", APP)
STEP1 = os.path.join(WS, "step1")
'''),
(r'''_HERE = os.path.dirname(os.path.abspath(__file__))''',
 r'''_HERE = APP if getattr(sys, "frozen", False) else os.path.dirname(os.path.abspath(__file__))'''),
(r'''
def is_fresh(t):''', r'''
STARTER = STARTER.replace("C:/Users/hp/AI-Terminal-Bridge", WS.replace("\\", "/"))

def is_fresh(t):'''),
]
for old, new in subs:
    assert s.count(old) == 1, "NAHI MILA / 1 se zyada: " + old[:40]
    s = s.replace(old, new)
open(p, "w", encoding="utf-8").write(s)
py_compile.compile(p, doraise=True)
print("SYNTAX OK")
