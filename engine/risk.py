"""risk.py - rule-based risk scanner (no AI inside).
Final risk = stricter of (own scan, declared '# RISK:' hint)."""
import re

NAMES = ["low", "medium", "high"]
LEVEL = {n: i for i, n in enumerate(NAMES)}

# (regex, reason) - HIGH: never auto-run
HIGH = [
    (r"\bRemove-Item\b|\b(del|erase|rd|rmdir)\b", "delete command"),
    (r"\bFormat-(Volume|Disk)\b|\bformat\s+[a-z]:", "format disk"),
    (r"\breg(\.exe)?\s+(add|delete|import)\b", "registry edit"),
    (r"\bHK(LM|CU|CR|U|CC):|\bHKEY_", "registry path"),
    (r"\bSet-ExecutionPolicy\b", "execution policy change"),
    (r"\b(bcdedit|netsh|schtasks|vssadmin)\b", "system tool"),
    (r"-Verb\s+RunAs\b", "admin elevation"),
    (r"\b(Set|Add)-MpPreference\b|\bDisable-\w+", "security setting"),
    (r"\bInvoke-Expression\b|\biex\b", "dynamic code execution"),
    (r"\.\.[\\/]", "path traversal"),
]
# MEDIUM: runs only if auto_medium is on
MEDIUM = [
    (r"\bpip\d?\s+install\b|-m\s+pip\s+install\b", "pip install"),
    (r"\b(scoop|winget)\s+(install|update)\b|\bInstall-(Module|Package|Script)\b|\bnpm\s+(install|i)\b", "tool install"),
    (r"\b(Invoke-WebRequest|Invoke-RestMethod|iwr|irm|curl|wget|Start-BitsTransfer)\b", "network download"),
    (r"\b(Set-Content|Add-Content|Out-File|Copy-Item|Move-Item|Rename-Item|Set-Item)\b", "file modification"),
    (r"\bgit\s+(clone|pull|push|checkout|reset|commit)\b", "git change"),
]
ABS_PATH = re.compile(r"[A-Za-z]:[\\/][^\s\"'`;|]*")


def strip_comments(code):
    """Comment-only lines (incl. BRIDGE header lines) must not trigger rules."""
    return "\n".join(l for l in code.splitlines() if not l.lstrip().startswith("#"))


def declared_risk(code):
    m = re.search(r"^\s*#\s*RISK:\s*(low|medium|high)", code, re.I | re.M)
    return m.group(1).lower() if m else None


def outside_paths(code, workspace):
    ws = workspace.replace("/", "\\").lower().rstrip("\\")
    bad = []
    for m in ABS_PATH.findall(code):
        p = m.replace("/", "\\").lower().rstrip(".,)\\")
        if p != ws and not p.startswith(ws + "\\"):
            bad.append(m)
    return bad


def classify(code, workspace):
    body = strip_comments(code)
    level, reasons = 0, []
    for rx, why in HIGH:
        if re.search(rx, body, re.I):
            level = max(level, 2); reasons.append("HIGH: " + why)
    for p in outside_paths(body, workspace):
        level = max(level, 2); reasons.append("HIGH: path outside workspace: " + p)
    for rx, why in MEDIUM:
        if re.search(rx, body, re.I):
            level = max(level, 1); reasons.append("MEDIUM: " + why)
    own = NAMES[level]
    decl = declared_risk(code)
    final = NAMES[max(level, LEVEL.get(decl, 0))]
    return {"own": own, "declared": decl, "final": final, "reasons": reasons}
