"""The visitor's side. Not to be called by itself; see ask_author_front.sh."""
import hashlib, html, json, os, re, secrets, subprocess, sys, tempfile, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

port, answer_cmd, token_file, record, page = int(sys.argv[1]), sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5]
EACH, ALL = int(sys.argv[6]), int(sys.argv[7])
TAUGHT = sys.argv[8]
QUEUE = (sys.argv[9].strip() if len(sys.argv) > 9 else "")  # production: a local queue dir (asked/ answered/); "" = local mode, the desk uses /home/*
CONV = os.path.join(os.path.dirname(QUEUE.rstrip("/")), "conversations") if QUEUE else ""  # conversations live beside the queue (both under ask_author_try/); "" in local mode
DELIVERED = os.path.join(QUEUE, "delivered") if QUEUE else ""  # production: a delivered answer is kept here, so a visitor who left can come back and still get it
TOKEN = open(token_file).read().strip()
BESIDE = {"/shared.js": ("shared.js", "text/javascript"), "/shared.css": ("shared.css", "text/css"), "/icon.png": ("icon_visitor.png", "image/png"), "/icon_author.png": ("icon_author.png", "image/png")}
MARK, KIND = re.compile(r"\s*\[\[ask_author\]\]\s*$"), re.compile(r"\s*\[\[audience:(\w+)\]\]\s*$")
LOCK, items, author = threading.Lock(), {}, {"until": 0}  # monotonic: the clock of a PC can jump back
BUSY = "いま山田は手が離せません"
TEACHING = "いま、demo ghost に教えています。2～3分お待ちください"
THINKING = "山田が答えを考えています"
LOOKING = "main ghost に聞いています"
count = {"day": "", "by": {}, "all": 0, "free": False, "stopped": False, "empty": False}  # empty: the money for the AI is used up; questions of today; free: the author took the limit off


def today():
    if count["day"] != time.strftime("%F"):
        count.update(day=time.strftime("%F"), by={}, all=0, stopped=False)


def keep(o):
    with open(record, "a", encoding="utf-8") as f:
        f.write(json.dumps({"time": time.strftime("%Y-%m-%dT%H:%M:%S%z"), **o}, ensure_ascii=False) + "\n")


def here():
    """Is the author's page open? His PC says so every second; when it is silent (closed, asleep, cut off), he is not here."""
    if time.monotonic() < author["until"]:
        return True
    count["free"] = False  # the limit is off only while he looks
    if not QUEUE:  # queue mode: the author answers asynchronously via the queue; a waiting question is not downgraded to busy
        for i in items.values():
            if i["state"] == "asking":
                busy(i)
    return False


def busy(i):
    i.update(state="busy", answer=BUSY); keep({"op": "busy", "question": i["question"]})


def deliver(k, i, text, how):  # set an asking item's answer; used by /home/answer (local desk) and the queue drain (production)
    t = text.strip()
    i.update(state="declined" if not t else "taught" if how == "taught" else "author", answer=t or "この質問には、作者は答えません。")
    keep({"op": i["state"], "question": i["question"], "answer": i["answer"], "how": str(how)[:20]})
    if DELIVERED:  # production: keep it so a visitor who left can come back and still read it, even after a restart
        try:
            os.makedirs(DELIVERED, exist_ok=True)
            p = os.path.join(DELIVERED, k + ".json"); old = os.umask(0o077)
            try:
                with open(p + ".new", "w", encoding="utf-8") as f:
                    f.write(json.dumps({"state": i["state"], "answer": i["answer"], "kind": i["kind"]}, ensure_ascii=False))
                os.replace(p + ".new", p)
            finally:
                os.umask(old)
        except Exception:
            pass


def enqueue(k, i):  # production: an escalated question is also written to queue/asked/, so the remote desk can pull it over ssh
    if not QUEUE:
        return
    try:
        d = json.dumps({"id": k, "name": i["name"], "question": i["question"], "conversation_id": "ext-" + i["talk"], "time": i["time"], "kind": i["kind"], **({"again": i["again"], "note": i["note"]} if i.get("again") else {})}, ensure_ascii=False)
        os.makedirs(os.path.join(QUEUE, "asked"), exist_ok=True)
        p = os.path.join(QUEUE, "asked", k + ".json"); old = os.umask(0o077)
        try:
            with open(p + ".new", "w", encoding="utf-8") as f:
                f.write(d)
            os.replace(p + ".new", p)
        finally:
            os.umask(old)
    except Exception as e:
        keep({"op": "enqueue_failed", "error": type(e).__name__})


def recall(k):  # production: a question the author has not answered yet outlives the memory (the front restarted, or the item was pruned): read it back from queue/asked/
    if k in items or not QUEUE or not re.fullmatch(r"[0-9a-f]{32}", k):
        return items.get(k)
    try:
        p = os.path.join(QUEUE, "asked", k + ".json")
        with open(p, encoding="utf-8") as f:
            o = json.load(f)
        items[k] = {"question": o["question"], "name": o["name"], "talk": o["conversation_id"][4:], "time": o["time"], "kind": o.get("kind", "unknown"),
                    "at": time.monotonic() - max(0, time.time() - os.path.getmtime(p)), "state": "asking", "answer": "", "again": o.get("again", 0), "note": o.get("note", "")}
    except (OSError, ValueError, KeyError, TypeError):
        return None
    return items[k]


def approach(k, i, way):
    """Not an answer but a way to answer: the demo ghost answers the waiting visitor again with it. What worked is kept for the next visitors too; if it did not, the question goes back to the author. True: delivered."""
    i["notice"] = True  # the visitor is told that the Ghost is being taught
    line = json.dumps({"time": time.strftime("%Y-%m-%dT%H:%M:%S%z"), "question": i["question"], "answer": way, "type": "approach"}, ensure_ascii=False) + "\n"
    with tempfile.NamedTemporaryFile("w", encoding="utf-8", suffix=".jsonl") as f:  # first on a copy: what did not work is not learned
        if os.path.exists(TAUGHT):
            f.write(open(TAUGHT, encoding="utf-8").read())
        f.write(line); f.flush()
        try:
            r = subprocess.run([answer_cmd, f.name, "ext-" + i["talk"], i["name"] or "訪問者"], input=i["question"], capture_output=True, text=True, timeout=180)
            code, text = r.returncode, r.stdout
        except subprocess.TimeoutExpired:
            code, text = 1, ""
    said = KIND.sub("", MARK.sub("", text).strip()).strip()
    with LOCK:
        if not code and said and not MARK.search(text):
            with open(TAUGHT, "a", encoding="utf-8") as f:
                f.write(line)
            deliver(k, i, said, "taught")
            return True
        why = "AI に前払いしているお金が尽きていて、答え直せませんでした。" if code == 3 else "demo ghost が動かず、答え直せませんでした。" if code else "この考え方では、demo ghost はまだ答えられませんでした。"
        give_back(k, i, why, way)
    return False


def give_back(k, i, why, way):  # the question goes back to the author, with why
    i.update(notice=False, again=i.get("again", 0) + 1, note=f"{why}訪問者はまだ待っています。\nあなたが教えた考え方: {way}")
    enqueue(k, i)


TRIED = set()  # every way he teaches is given to the AI once: it costs money, so a failure is never repeated by itself


def drain():  # production: answers the remote desk pushed into queue/answered/ are delivered to the waiting visitor
    while True:
        time.sleep(5)
        if not QUEUE:
            continue
        ans = os.path.join(QUEUE, "answered")
        try:
            names = [n for n in os.listdir(ans) if n.endswith(".json")]
        except OSError:
            continue
        for name in names:
            k = name[:-5]
            try:
                o = json.load(open(os.path.join(ans, name), encoding="utf-8"))
            except Exception:
                o = None
            back = False
            with LOCK:
                i = recall(k)
                good = i and i["state"] == "asking" and isinstance(o, dict) and isinstance(o.get("answer"), str)
                if good and o.get("how") != "approach":
                    deliver(k, i, o["answer"], "author")
            if good and o.get("how") == "approach":  # the AI is asked outside the lock: other visitors go on
                once = (k, str(o.get("time")), o["answer"])
                if once in TRIED:  # only the clearing of the queue had failed
                    back = True
                else:
                    TRIED.add(once)
                    try:
                        back = not approach(k, i, o["answer"].strip())
                    except Exception:  # a full disk, for example
                        with LOCK:
                            back = i["state"] == "asking"
                            if back:
                                give_back(k, i, "サーバーで失敗し、答え直せませんでした。", o["answer"].strip())
            for p in [os.path.join(QUEUE, "answered", name)] + ([] if back else [os.path.join(QUEUE, "asked", name)]):  # delivered, or answered before: clear the queue. Gone back to the author: it is asked again
                try:
                    os.remove(p)
                except OSError:
                    pass


class Front(BaseHTTPRequestHandler):
    def log_message(self, *a): pass

    def give(self, code, body, kind="application/json"):
        b = body if isinstance(body, bytes) else body.encode() if isinstance(body, str) else json.dumps(body, ensure_ascii=False).encode()
        self.send_response(code); self.send_header("Content-Type", kind + "; charset=utf-8"); self.send_header("Content-Length", str(len(b)))
        self.send_header("Cache-Control", "no-store"); self.send_header("Content-Security-Policy", "default-src 'self' 'unsafe-inline'; img-src 'self' data:; frame-src https://jibundev.starship.jp"); self.end_headers(); self.wfile.write(b)

    def home(self):
        return secrets.compare_digest(self.headers.get("X-Home-Token", "").encode(), TOKEN.encode())

    def who(self):  # whose questions are counted together. Production: everyone comes through Caddy on this machine, so the visitor is the last address Caddy wrote; what a visitor writes there himself is not believed
        told = self.headers.get("X-Forwarded-For", "").split(",")[-1].strip() if QUEUE and self.client_address[0] == "127.0.0.1" else ""
        return told or self.client_address[0]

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
        if self.path in ("/", "/?lang=en"):
            return self.give(200, open(page, encoding="utf-8").read(), "text/html")
        if self.path in BESIDE:
            name, kind = BESIDE[self.path]
            return self.give(200, open(os.path.join(os.path.dirname(page), name), "rb").read(), kind)
        m = re.fullmatch(r"/wait/([0-9a-f]{32})", self.path)
        if m:  # only the browser that asked knows this number
            with LOCK:
                here(); i = recall(m[1])
                if i:
                    return self.give(200, {"state": i["state"], "answer": i["answer"], "kind": i["kind"], "notice": TEACHING if i.get("notice") else THINKING if i.get("seen") else LOOKING if i["state"] == "asking" else "", "seconds": int(time.monotonic() - i["at"])})
            if DELIVERED:  # production: the item is gone from memory (pruned or the front restarted), but the delivered answer was kept
                try:
                    d = json.load(open(os.path.join(DELIVERED, m[1] + ".json"), encoding="utf-8"))
                    return self.give(200, {"state": d["state"], "answer": d["answer"], "kind": d.get("kind", "unknown"), "notice": "", "seconds": 0})
                except Exception:
                    pass
            return self.give(404, {})
        if self.path == "/quota":  # for the meter: what is left today, of this visitor and of everyone; remaining: how many he can still ask (the smaller one)
            with LOCK:
                today(); here()
                mine, everyone = max(0, EACH - count["by"].get(self.who(), 0)), max(0, ALL - count["all"])
                return self.give(200, {"free": count["free"], "limit": EACH, "mine": mine, "limit_all": ALL, "everyone": everyone, "remaining": min(mine, everyone), "later": bool(QUEUE)})
        if self.path == "/home/waiting":
            if not self.home():
                return self.give(403, {})
            with LOCK:
                author["until"] = time.monotonic() + 10 if self.headers.get("X-Author-Open") == "1" else 0
                today(); here()
                return self.give(200, {"empty": count["empty"], "limit": {"free": count["free"], "stopped": count["stopped"], "used": max(count["by"].values(), default=0), "each": EACH, "used_all": count["all"], "all": ALL}, "waiting": [{"id": k, "notice": bool(i.get("notice")), "seen": bool(i.get("seen")), "question": i["question"], "name": i["name"], "seconds": int(time.monotonic() - i["at"])} for k, i in items.items() if i["state"] == "asking"],
                                       # all that was said, also what the Ghost answered by itself; the newest 50
                                       "talk": [{"id": k, "talk": i["talk"], "time": i["time"], "question": i["question"], "state": i["state"], "answer": i["answer"]} for k, i in items.items()][-50:]})
        self.give(404, {})

    def do_POST(self):
        o = self.body()
        if self.path.startswith("/home/"):
            if not self.home():
                return self.give(403, {})
            if self.path == "/home/limit" and o and type(o.get("free")) is bool:
                with LOCK:
                    if not here():
                        return self.give(409, {})
                    count.update(free=o["free"], stopped=False)
                return self.give(200, {"free": o["free"]})
            if self.path in ("/home/seen", "/home/notice") and o:  # the question is before his eyes, or he goes to teach the Ghost; the visitor is told and goes on waiting
                with LOCK:
                    i = items.get(str(o.get("id")))
                    if not i or i["state"] != "asking":
                        return self.give(409, {})
                    i[self.path[6:]] = True
                return self.give(200, {})
            if self.path == "/home/answer" and o and isinstance(o.get("text"), str):
                with LOCK:
                    i = items.get(str(o.get("id")))
                    if not i or i["state"] != "asking":
                        return self.give(409, {})
                    deliver(str(o.get("id")), i, o["text"], o.get("how"))
                return self.give(200, {})
            return self.give(400, {})
        if self.path == "/forget":  # the visitor pressed "start over": forget the abandoned conversation's record (not any pending escalation, so its answer stays reusable)
            talk = o.get("talk") if o else None
            name = " ".join(o["name"].split()) if o and isinstance(o.get("name"), str) else ""
            if not isinstance(talk, str) or not re.fullmatch(r"[0-9a-f]{16}", talk) or len(name) > 32 or not name.isprintable():
                return self.give(400, {})
            if name:  # the conversation id is hashed from talk+name, as in /ask
                talk = hashlib.sha256(f"{talk}\n{name}".encode()).hexdigest()[:16]
            if CONV:
                try:
                    os.remove(os.path.join(CONV, "ext-" + talk + ".jsonl"))
                except OSError:
                    pass
            return self.give(200, {})
        q = o.get("question") if o and self.path == "/ask" else None
        if not isinstance(q, str) or not 0 < len(q.strip()) <= 2000:
            return self.give(400, {})
        talk = o.get("talk")  # one page of one visitor: the Ghost remembers what was said there
        if not isinstance(talk, str) or not re.fullmatch(r"[0-9a-f]{16}", talk):
            talk = secrets.token_hex(8)
        name = " ".join(o["name"].split()) if isinstance(o.get("name"), str) else ""
        if len(name) > 32 or not name.isprintable():
            return self.give(400, {})
        if name:  # another name in the same browser is another talk
            talk = hashlib.sha256(f"{talk}\n{name}".encode()).hexdigest()[:16]
        who = self.who()
        with LOCK:
            today(); here()
            counted = not count["free"]  # what is asked while the limit is off does not use up the day of the others
            if counted:
                if count["by"].get(who, 0) >= EACH or count["all"] >= ALL:
                    count["stopped"] = True
                    return self.give(429, {"each": EACH, "all": ALL})
                count["by"][who] = count["by"].get(who, 0) + 1; count["all"] += 1
        r = subprocess.run([answer_cmd, TAUGHT, "ext-" + talk, name or "訪問者"], input=q.strip(), capture_output=True, text=True)
        if r.returncode:
            with LOCK:
                if counted and count["by"].get(who):  # not answered: not counted
                    count["by"][who] -= 1; count["all"] -= 1
            count["empty"] = r.returncode == 3
            return self.give(503 if count["empty"] else 502, {})
        count["empty"] = False
        with LOCK:
            unknown, text = bool(MARK.search(r.stdout)), MARK.sub("", r.stdout).strip()
            kind = KIND.search(text); text = KIND.sub("", text).strip()
            k = secrets.token_hex(16); items[k] = {"question": q.strip(), "name": name, "talk": talk, "time": time.strftime("%Y-%m-%d %H:%M"), "kind": kind[1] if kind else "unknown", "at": time.monotonic(), "state": "asking" if unknown else "ghost", "answer": "" if unknown else text}
            here()
            if items[k]["state"] == "asking":
                enqueue(k, items[k])  # production: also put it in the queue for the remote desk
            for old in list(items)[:-500]:
                del items[old]
        self.give(200, {"id": k})


threading.Thread(target=drain, daemon=True).start()  # production: deliver answers the remote desk pushed into the queue
ThreadingHTTPServer(("127.0.0.1", port), Front).serve_forever()
