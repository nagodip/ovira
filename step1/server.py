# server.py - Step 2: queue for text going TO the browser, slot for the reply coming BACK
import json
from collections import deque
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

TOKEN = "step1-token"
PORT = 8765
Q = deque()                         # PowerShell -> browser
REPLY = {"seq": 0, "text": ""}      # browser -> PowerShell (latest reply + counter)

class H(BaseHTTPRequestHandler):
    def _cors(self):
        o = self.headers.get("Origin", "")
        if o.startswith("chrome-extension://"):
            self.send_header("Access-Control-Allow-Origin", o)
            self.send_header("Access-Control-Allow-Headers", "X-Bridge-Token, Content-Type")
            self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
            self.send_header("Access-Control-Allow-Private-Network", "true")
            self.send_header("Vary", "Origin")

    def _send(self, obj, code=200):
        b = json.dumps(obj).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(b)))
        self._cors()
        self.end_headers()
        self.wfile.write(b)

    def _auth(self):
        return self.headers.get("X-Bridge-Token") == TOKEN

    def _body_text(self):
        n = int(self.headers.get("Content-Length", 0))
        return json.loads(self.rfile.read(n).decode("utf-8")).get("text", "")

    def do_OPTIONS(self):
        self.send_response(204)
        self._cors()
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_POST(self):
        if not self._auth():
            return self._send({"error": "denied"}, 403)
        if self.path == "/say":                 # from say.ps1
            text = self._body_text()
            if text.strip():
                Q.append(text)
                print("QUEUED:", text[:80])
            return self._send({"queued": len(Q)})
        if self.path == "/reply":               # from the extension
            text = self._body_text()
            REPLY["seq"] += 1
            REPLY["text"] = text
            print("REPLY #%d: %d chars" % (REPLY["seq"], len(text)))
            return self._send({"seq": REPLY["seq"]})
        self._send({"error": "not found"}, 404)

    def do_GET(self):
        if not self._auth():
            return self._send({"error": "denied"}, 403)
        if self.path == "/next":                # extension asks for text to type
            return self._send({"text": Q.popleft()} if Q else {})
        if self.path == "/reply":               # ask.ps1 asks for latest reply
            return self._send(REPLY if REPLY["seq"] else {})
        self._send({"error": "not found"}, 404)

    def log_message(self, *a):
        pass

print("Step1 server v3 on http://127.0.0.1:%d  (Ctrl+C to stop)" % PORT)
ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
