"""The author's side. Not to be called by itself; see ask_author_desk.sh."""
import json, os, subprocess, sys, threading, time, urllib.request, urllib.error
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

port, front, token_file, draft_cmd, page = int(sys.argv[1]), sys.argv[2].rstrip("/"), sys.argv[3], sys.argv[4], sys.argv[5]
TOKEN = open(token_file).read().strip()
BESIDE = {"/shared.js": ("shared.js", "text/javascript"), "/shared.css": ("shared.css", "text/css"), "/icon.png": ("icon_author.png", "image/png")}
drafts, state = {}, {"interview": False, "waiting": [], "talk": [], "limit": None, "trouble": "まだつながっていません"}


def call(path, o=None):
    r = urllib.request.Request(front + path, None if o is None else json.dumps(o).encode(), {"X-Home-Token": TOKEN, "Content-Type": "application/json"})
    with urllib.request.urlopen(r, timeout=10) as a:
        return json.load(a)


def draft(k, question):  # this program sees the question only: it has no tools and nothing private to give away
    r = subprocess.run([draft_cmd], input=question, capture_output=True, text=True)
    drafts[k] = r.stdout.strip() if r.returncode == 0 else ""


def fetch():  # the home goes and gets; nothing outside can call the home
    while True:
        try:
            a = call("/home/waiting"); state.update(a, trouble="")
        except (OSError, ValueError) as e:
            state["trouble"] = f"質問の置き場につながりません（{type(e).__name__}）。つながるまで、自動で試します"
        time.sleep(1)


class Desk(BaseHTTPRequestHandler):
    def log_message(self, *a): pass

    def give(self, code, body, kind="application/json"):
        b = body if isinstance(body, bytes) else body.encode() if isinstance(body, str) else json.dumps(body, ensure_ascii=False).encode()
        self.send_response(code); self.send_header("Content-Type", kind + "; charset=utf-8"); self.send_header("Content-Length", str(len(b))); self.send_header("Cache-Control", "no-store"); self.end_headers(); self.wfile.write(b)

    def do_GET(self):
        if self.headers.get("Host") not in (f"127.0.0.1:{port}", f"localhost:{port}"):
            return self.give(403, {})
        if self.path == "/":
            return self.give(200, open(page, encoding="utf-8").read(), "text/html")
        if self.path in BESIDE:
            name, kind = BESIDE[self.path]
            return self.give(200, open(os.path.join(os.path.dirname(page), name), "rb").read(), kind)
        if self.path == "/state":
            return self.give(200, {**state, "waiting": [{**w, "asked": w["id"] in drafts, "draft": drafts.get(w["id"])} for w in state["waiting"]]})
        self.give(404, {})

    def do_POST(self):
        n = int(self.headers.get("Content-Length") or 0)
        if self.headers.get("Host") not in (f"127.0.0.1:{port}", f"localhost:{port}") or self.headers.get("Content-Type") != "application/json" or not 0 < n < 20000 or self.path not in ("/answer", "/interview", "/draft", "/limit"):
            return self.give(400, {})
        try:
            o = json.loads(self.rfile.read(n))
            if self.path == "/draft":  # only when the author asks for it; once at a time for one question
                w = next((w for w in state["waiting"] if isinstance(o, dict) and w["id"] == o.get("id")), None)
                if not w:
                    return self.give(409, {})
                if drafts.get(w["id"], "") == "":
                    drafts[w["id"]] = None; threading.Thread(target=draft, args=(w["id"], w["question"]), daemon=True).start()
                return self.give(200, {})
            a = call("/home" + self.path, o); state.update(call("/home/waiting")); self.give(200, a)
        except urllib.error.HTTPError as e:
            self.give(e.code, {})
        except (OSError, ValueError):
            self.give(502, {})


threading.Thread(target=fetch, daemon=True).start()
ThreadingHTTPServer(("127.0.0.1", port), Desk).serve_forever()
