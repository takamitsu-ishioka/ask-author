"""The visitor's side. Not to be called by itself; see ask_author_front.sh."""
import html, json, os, re, secrets, subprocess, sys, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

port, answer_cmd, token_file, record, page = int(sys.argv[1]), sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5]
EACH, ALL = int(sys.argv[6]), int(sys.argv[7])
TOKEN = open(token_file).read().strip()
BESIDE = {"/shared.js": ("shared.js", "text/javascript"), "/shared.css": ("shared.css", "text/css"), "/icon.png": ("icon_visitor.png", "image/png")}
MARK = re.compile(r"\s*\[\[ask_author\]\]\s*$")
LOCK, items, interview = threading.Lock(), {}, {"on": False, "number": 0}
count = {"day": "", "by": {}, "all": 0, "free": False, "stopped": False}  # questions of today; free: the author took the limit off


def today():
    if count["day"] != time.strftime("%F"):
        count.update(day=time.strftime("%F"), by={}, all=0, stopped=False)


def keep(o):
    with open(record, "a", encoding="utf-8") as f:
        f.write(json.dumps({"time": time.strftime("%Y-%m-%dT%H:%M:%S%z"), **o}, ensure_ascii=False) + "\n")


class Front(BaseHTTPRequestHandler):
    def log_message(self, *a): pass

    def give(self, code, body, kind="application/json"):
        b = body if isinstance(body, bytes) else body.encode() if isinstance(body, str) else json.dumps(body, ensure_ascii=False).encode()
        self.send_response(code); self.send_header("Content-Type", kind + "; charset=utf-8"); self.send_header("Content-Length", str(len(b)))
        self.send_header("Cache-Control", "no-store"); self.send_header("Content-Security-Policy", "default-src 'self' 'unsafe-inline'"); self.end_headers(); self.wfile.write(b)

    def home(self):
        return secrets.compare_digest(self.headers.get("X-Home-Token", "").encode(), TOKEN.encode())

    def body(self):
        n = int(self.headers.get("Content-Length") or 0)
        if not 0 < n <= 20000 or not self.headers.get("Content-Type", "").startswith("application/json"):  # a form of another site cannot send JSON
            return None
        try:
            o = json.loads(self.rfile.read(n))
        except ValueError:
            return None
        return o if isinstance(o, dict) else None

    def do_GET(self):
        if self.path == "/":
            return self.give(200, open(page, encoding="utf-8").read(), "text/html")
        if self.path in BESIDE:
            name, kind = BESIDE[self.path]
            return self.give(200, open(os.path.join(os.path.dirname(page), name), "rb").read(), kind)
        m = re.fullmatch(r"/wait/([0-9a-f]{32})", self.path)
        if m:  # only the browser that asked knows this number
            with LOCK:
                i = items.get(m[1])
                return self.give(200, {"state": i["state"], "answer": i["answer"], "seconds": int(time.time() - i["at"])}) if i else self.give(404, {})
        if self.path == "/home/waiting":
            if not self.home():
                return self.give(403, {})
            with LOCK:
                today()
                return self.give(200, {"interview": interview["on"], "limit": {"free": count["free"], "stopped": count["stopped"], "used": max(count["by"].values(), default=0), "each": EACH, "used_all": count["all"], "all": ALL}, "waiting": [{"id": k, "question": i["question"], "seconds": int(time.time() - i["at"])} for k, i in items.items() if i["state"] == "asking"],
                                       # all that was said in this interview, also what the Ghost answered by itself; the newest 50
                                       "talk": [{"id": k, "question": i["question"], "state": i["state"], "answer": i["answer"]} for k, i in items.items() if i["number"] == interview["number"] > 0][-50:]})
        self.give(404, {})

    def do_POST(self):
        o = self.body()
        if self.path.startswith("/home/"):
            if not self.home():
                return self.give(403, {})
            if self.path == "/home/interview" and o and type(o.get("on")) is bool:
                with LOCK:
                    interview["number"] += o["on"] and not interview["on"]
                    interview["on"] = o["on"]
                    count.update(free=False, stopped=False)  # the limit is off for one interview at most
                    if not o["on"]:  # nobody is there any more: do not let a visitor wait for ever
                        for i in items.values():
                            if i["state"] == "asking":
                                i.update(state="closed", answer="資料には書いてありません。")
                return self.give(200, {"on": o["on"]})
            if self.path == "/home/limit" and o and type(o.get("free")) is bool:
                with LOCK:
                    if not interview["on"]:
                        return self.give(409, {})
                    count.update(free=o["free"], stopped=False)
                return self.give(200, {"free": o["free"]})
            if self.path == "/home/answer" and o and isinstance(o.get("text"), str):
                with LOCK:
                    i = items.get(str(o.get("id")))
                    if not i or i["state"] != "asking":
                        return self.give(409, {})
                    t = o["text"].strip()
                    i.update(state="author" if t else "declined", answer=t or "この質問には、作者は答えません。")
                keep({"op": i["state"], "question": i["question"], "answer": i["answer"], "how": str(o.get("how"))[:20]})
                return self.give(200, {})
            return self.give(400, {})
        q = o.get("question") if o and self.path == "/ask" else None
        if not isinstance(q, str) or not 0 < len(q.strip()) <= 2000:
            return self.give(400, {})
        who = self.client_address[0]
        with LOCK:
            today()
            counted = not count["free"]  # what is asked while the limit is off does not use up the day of the others
            if counted:
                if count["by"].get(who, 0) >= EACH or count["all"] >= ALL:
                    count["stopped"] = True
                    return self.give(429, {"each": EACH, "all": ALL})
                count["by"][who] = count["by"].get(who, 0) + 1; count["all"] += 1
        r = subprocess.run([answer_cmd], input=q.strip(), capture_output=True, text=True)
        if r.returncode:
            with LOCK:
                if counted and count["by"].get(who):  # not answered: not counted
                    count["by"][who] -= 1; count["all"] -= 1
            return self.give(502, {})
        with LOCK:
            unknown, text = bool(MARK.search(r.stdout)), MARK.sub("", r.stdout).strip()
            k = secrets.token_hex(16); items[k] = {"question": q.strip(), "at": time.time(), "number": interview["number"] if interview["on"] else 0, "state": "asking" if unknown and interview["on"] else "ghost", "answer": "" if unknown and interview["on"] else text}
            for old in list(items)[:-500]:
                del items[old]
        self.give(200, {"id": k})


ThreadingHTTPServer(("127.0.0.1", port), Front).serve_forever()
