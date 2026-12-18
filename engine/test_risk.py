"""test_risk.py - proves the scanner with real assertions."""
import sys
from risk import classify

WS = r"C:\Users\hp\AI-Terminal-Bridge"
CASES = [
    ("read-only",            "Get-Date",                                         "low"),
    ("pip install",          "py -3.10 -m pip install flask",                    "medium"),
    ("delete",               "Remove-Item .\\x.txt",                             "high"),
    ("declared high wins",   "# RISK: high\nGet-Date",                           "high"),
    ("declared low ignored", "# RISK: low\nRemove-Item .\\x.txt",                "high"),
    ("outside path",         "Get-Content C:\\Windows\\win.ini",                 "high"),
    ("inside path",          "Get-Content " + WS + "\\a.txt",                    "low"),
    ("traversal",            "Get-Content ..\\..\\secret.txt",                   "high"),
    ("comment ignored",      "# WHY: Remove-Item later\nGet-Date",               "low"),
    ("registry",             "reg add HKCU\\Software\\X",                        "high"),
    ("admin",                "Start-Process cmd -Verb RunAs",                    "high"),
]
fails = 0
for name, code, want in CASES:
    got = classify(code, WS)["final"]
    ok = got == want
    fails += not ok
    print(("PASS" if ok else "FAIL"), "|", name, "| want", want, "got", got)
print("RESULT:", "ALL PASS" if not fails else str(fails) + " FAILED")
sys.exit(1 if fails else 0)
