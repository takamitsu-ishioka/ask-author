"""The author's side. Not to be called by itself; see ask_author_desk.sh."""
import json, os, re, secrets, subprocess, sys, threading, time, urllib.request, urllib.error
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

port, front, token_file, draft_cmd, page = int(sys.argv[1]), sys.argv[2].rstrip("/"), sys.argv[3], sys.argv[4], sys.argv[5]
ghost_cmd, taught_file = sys.argv[6], sys.argv[7]
MARK, KIND, KEEP = re.compile(r"\s*\[\[ask_author\]\]\s*$"), re.compile(r"\s*\[\[audience:\w+\]\]\s*$"), threading.Lock()
TOKEN = open(token_file).read().strip()
BESIDE = {"/shared.js": ("shared.js", "text/javascript"), "/shared.css": ("shared.css", "text/css"), "/icon.png": ("icon_author.png", "image/png"), "/icon_teach.png": ("icon_teach.png", "image/png"), "/teach": ("teach.html", "text/html")}
TABS, SILENT = {}, 90  # a tab in the background speaks once a minute only
drafts, one, state = {}, threading.Lock(), {"waiting": [], "talk": [], "limit": None, "break": False, "trouble": "まだつながっていません"}


def call(path, o=None):
    r = urllib.request.Request(front + path, None if o is None else json.dumps(o).encode(), {"X-Home-Token": TOKEN, "X-Author-Open": "1" if not state["break"] and any(time.monotonic() - t < SILENT for t in list(TABS.values())) else "0", "Content-Type": "application/json"})
    with urllib.request.urlopen(r, timeout=10) as a:
        return json.load(a)


def draft(k, question):  # the main ghost looks into the author's records; what it finds is shown to him only. One at a time
    with one:
        if not any(w["id"] == k for w in state["waiting"]):  # over before its turn came
            return drafts.pop(k, None)
        r = subprocess.run([draft_cmd, taught_file], input=question, capture_output=True, text=True)
        try:
            drafts[k] = json.loads(r.stdout)
        except ValueError:
            drafts[k] = {"answer": "", "sources": [], "note": "main ghost が動きませんでした"}


def teach(question, answer):
    with KEEP, open(taught_file, "a", encoding="utf-8") as f:
        f.write(json.dumps({"time": time.strftime("%Y-%m-%dT%H:%M:%S%z"), "question": question, "answer": answer}, ensure_ascii=False) + "\n")


def fetch():  # the home goes and gets; nothing outside can call the home
    while True:
        try:
            a = call("/home/waiting"); state.update(a, trouble="")
            for w in state["waiting"]:  # demo ghost => main ghost, before it comes to the author
                if w["id"] not in drafts:
                    drafts[w["id"]] = None; threading.Thread(target=draft, args=(w["id"], w["question"]), daemon=True).start()
        except (OSError, ValueError) as e:
            state["trouble"] = f"質問の置き場につながりません（{type(e).__name__}）。つながるまで、自動で試します"
        time.sleep(1)


def taught():
    """What the author taught; the last one for a question counts, an empty answer takes it back."""
    got = {}
    if os.path.exists(taught_file):
        for line in open(taught_file, encoding="utf-8"):
            o = json.loads(line); got.pop(o["question"], None)
            if o["answer"]:
                got[o["question"]] = o["answer"]
    return got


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
        if self.path == "/both":  # while developing: the visitor on the left, the author on the right
            return self.give(200, open(os.path.join(os.path.dirname(page), "both.html"), encoding="utf-8").read().replace("@FRONT@", front), "text/html")
        if self.path in BESIDE:
            name, kind = BESIDE[self.path]
            return self.give(200, open(os.path.join(os.path.dirname(page), name), "rb").read(), kind)
        m = re.fullmatch(r"/state\?tab=([0-9a-f]{8})", self.path)
        if m:
            TABS[m[1]] = time.monotonic()
            return self.give(200, {**state, "waiting": [{**w, "draft": drafts.get(w["id"])} for w in state["waiting"]]})
        if self.path == "/taught":
            got = taught(); missed = [t["question"] for t in state["talk"] if t["state"] in ("busy", "declined") and t["question"] not in got]
            return self.give(200, {"taught": [{"question": q, "answer": a} for q, a in reversed(got.items())], "missed": list(dict.fromkeys(reversed(missed)))})
        self.give(404, {})

    def do_POST(self):
        n = int(self.headers.get("Content-Length") or 0)
        if self.headers.get("Host") not in (f"127.0.0.1:{port}", f"localhost:{port}") or self.headers.get("Content-Type") != "application/json" or not 0 < n < 20000 or self.path not in ("/answer", "/seen", "/notice", "/limit", "/closed", "/break", "/try", "/teach"):
            return self.give(400, {})
        try:
            o = json.loads(self.rfile.read(n))
            if self.path == "/closed":  # not at once: when he only loads the page again, the next one speaks within these 5 seconds
                if isinstance(o, dict) and o.get("tab") in TABS:
                    TABS[o["tab"]] = time.monotonic() - SILENT + 5
                return self.give(200, {})
            if self.path == "/break":  # his page is open, but he does not want to be asked; until he says so again
                if not isinstance(o, dict) or type(o.get("on")) is not bool:
                    return self.give(400, {})
                state["break"] = o["on"]; state.update(call("/home/waiting"))
                return self.give(200, {})
            if self.path in ("/try", "/teach"):  # straight to the Ghost: no limit, and visitors see nothing of it
                q = o.get("question") if isinstance(o, dict) else None
                if not isinstance(q, str) or not q.strip() or len(q) > 2000:
                    return self.give(400, {})
                if self.path == "/try":
                    r = subprocess.run([ghost_cmd, taught_file, "ext-" + secrets.token_hex(8), "作者"], input=q.strip(), capture_output=True, text=True)
                    return self.give(503 if r.returncode == 3 else 502, {}) if r.returncode else self.give(200, {"answer": KIND.sub("", MARK.sub("", r.stdout)).strip(), "knows": not MARK.search(r.stdout)})
                if not isinstance(o.get("answer"), str) or len(o["answer"]) > 4000:
                    return self.give(400, {})
                teach(q.strip(), o["answer"].strip())
                return self.give(200, {})
            w = next((w for w in state["waiting"] if isinstance(o, dict) and w["id"] == o.get("id")), None)
            a = call("/home" + self.path, o)
            if self.path == "/answer" and w and o["text"].strip() and o.get("how") != "taught":  # what he let out, the demo ghost knows from now on; "taught": the teaching page has kept it
                teach(w["question"], o["text"].strip())
            state.update(call("/home/waiting")); self.give(200, a)
        except urllib.error.HTTPError as e:
            self.give(e.code, {})
        except (OSError, ValueError):
            self.give(502, {})


threading.Thread(target=fetch, daemon=True).start()
ThreadingHTTPServer(("127.0.0.1", port), Desk).serve_forever()
