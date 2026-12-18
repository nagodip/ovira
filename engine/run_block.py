"""run_block.py - ek .ps1 block ko risk.py se jaanch ke chalata hai.
usage: py -3.10 run_block.py <file.ps1> [--auto-medium]
low -> chalta hai | medium -> y/n puchta hai (ya --auto-medium) | high -> kabhi nahi."""
import subprocess, sys, time, os
from risk import classify

WS = r"C:\Users\hp\AI-Terminal-Bridge"
TIMEOUT = 120

def main():
    if len(sys.argv) < 2:
        print("usage: run_block.py <file.ps1> [--auto-medium]"); return 2
    path = os.path.abspath(sys.argv[1])
    auto_medium = "--auto-medium" in sys.argv
    code = open(path, encoding="utf-8-sig").read()

    r = classify(code, WS)
    print("RISK own=%s declared=%s FINAL=%s" % (r["own"], r["declared"], r["final"]))
    for why in r["reasons"]:
        print("  -", why)

    if r["final"] == "high":
        print("BLOCKED: high risk, auto-run kabhi nahi."); return 3
    if r["final"] == "medium" and not auto_medium:
        if input("Medium risk. Chalayein? (y/n): ").strip().lower() != "y":
            print("SKIPPED: user ne mana kiya."); return 4

    print("--- chal raha hai (timeout %ds) ---" % TIMEOUT)
    t0 = time.time()
    try:
        p = subprocess.run(
            ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", path],
            cwd=WS, capture_output=True, text=True, timeout=TIMEOUT)
    except subprocess.TimeoutExpired:
        print("TIMEOUT: %ds mein khatam nahi hua" % TIMEOUT); return 5
    print("exit=%d  time=%.1fs" % (p.returncode, time.time() - t0))
    print("--- STDOUT ---"); print(p.stdout.strip())
    if p.stderr.strip():
        print("--- STDERR ---"); print(p.stderr.strip())
    return p.returncode

sys.exit(main())
