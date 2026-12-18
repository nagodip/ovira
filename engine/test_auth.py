import urllib.request, urllib.error
def t(name, h):
    h = dict(h); h.setdefault("X-Bridge-Token", "step1-token")
    req = urllib.request.Request("http://127.0.0.1:8765/reply", headers=h)
    try: code = urllib.request.urlopen(req, timeout=5).status
    except urllib.error.HTTPError as e: code = e.code
    except Exception as e: code = "ERR " + str(e)
    print("%-22s -> %s" % (name, code))
t("sahi", {})
t("galat Host", {"Host": "evil.example:8765"})
t("galat Origin", {"Origin": "https://evil.example"})
t("doosra extension", {"Origin": "chrome-extension://aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"})
t("galat token", {"X-Bridge-Token": "galat"})
