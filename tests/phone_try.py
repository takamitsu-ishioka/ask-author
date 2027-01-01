"""The author's phone, the real relay, the real bridge, and a false desk. Called by tests_run.sh: phone_try.py <empty_dir> <relay_program>"""
import importlib.util, json, os, subprocess, sys, threading, time, urllib.error, urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

T, RELAY = sys.argv[1:3]
spec = importlib.util.spec_from_file_location("relay", RELAY); relay = importlib.util.module_from_spec(spec); spec.loader.exec_module(relay)
state, got, refuse = {"trouble": "まだ取りに行っていません", "waiting": []}, [], [False]


class Desk(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def give(self, code, o):
        b = json.dumps(o).encode(); self.send_response(code); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
    def do_GET(self): self.give(200, state)
    def do_POST(self):
        o = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        if refuse[0]: return self.give(502, {})
        got.append((o["id"], o["text"], o["kind"])); self.give(200, {"ok": True})  # as with the real one, the question may be seen once more


def serve(h):
    s = ThreadingHTTPServer(("127.0.0.1", 0), h); threading.Thread(target=s.serve_forever, daemon=True).start(); return f"http://127.0.0.1:{s.server_port}"


def ok(what, a, b):
    if a != b: print(f"NG   {what}: {a!r}, expected {b!r}"); stop(); sys.exit(1)
    print("ok   " + what)


def until(f, seconds=14):
    end = time.time() + seconds
    while time.time() < end:
        if f(): return True
        time.sleep(0.3)
    return False


relay.Handler.folder = T + "/box"; os.mkdir(T + "/box")
desk, server, kf, df = serve(Desk), serve(relay.Handler), T + "/key.json", T + "/done.json"
subprocess.run(["bin/ask_author_phone_key_make.sh", kf, server], check=True, stderr=subprocess.DEVNULL)
ok("the key is for the owner only, and is not made twice", (oct(os.stat(kf).st_mode)[-3:], subprocess.run(["bin/ask_author_phone_key_make.sh", kf, server], stderr=subprocess.DEVNULL).returncode), ("600", 1))
key = json.load(open(kf))["key"]
bridge = lambda: subprocess.Popen(["bin/ask_author_phone_bridge.sh", kf, desk, df], stderr=open(T + "/log", "a"))
phone = lambda k: subprocess.Popen(["node", "tests/phone_try.js", k, server], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
P, other, B = phone(key), phone("A" * 43), bridge()
def stop():
    for p in (P, other, B): p.kill()
def tell(o, p=None):
    p = p or P; p.stdin.write(json.dumps(o) + "\n"); p.stdin.flush(); return json.loads(p.stdout.readline())
see = lambda: tell({}) or {"waiting": [], "done": {}, "trouble": ""}

ok("the phone hears that the PC is on, before any question", until(lambda: "time" in see()), True)
private_words = "昔の日記の秘密の下書き"
state.update(trouble="", waiting=[{"id": "ext-1", "name": "花子", "question": "なぜ？", "draft": None}])
ok("a question reaches the phone", until(lambda: [w["id"] for w in see()["waiting"]] == ["ext-1"]), True)
state["waiting"] = [{"id": "ext-1", "name": "花子", "question": "なぜ？", "draft": {"answer": private_words, "sources": [], "note": ""}}]
ok("the draft follows", until(lambda: see()["waiting"][0]["draft"] and see()["waiting"][0]["draft"]["answer"] == private_words), True)
boxes = [open(f"{T}/box/{f}", "rb").read() for f in os.listdir(T + "/box")]
ok("the server holds sealed bytes only", any(x in b for b in boxes for x in (private_words.encode(), b"ext-1", b"waiting", b"\x1f\x8b\x08")), False)
ok("another key finds nothing", tell({}, other), None)
bid = os.listdir(T + "/box")[0][:32]
try: urllib.request.urlopen(urllib.request.Request(f"{server}/box/{bid}", b"x", {"X-Box-Token": "0" * 32}, method="PUT")); code = 200
except urllib.error.HTTPError as e: code = e.code
ok("nobody else can write into the box", code, 403)
refuse[0] = True
A = {"id": "ext-1", "text": "欲しかったからです。\n<b>", "time": 1}
ok("the phone leaves an answer", tell({"put": {"answers": [A]}}), "ok"); time.sleep(6)
ok("while the desk cannot send, nothing is said to be sent", (got, see()["done"]), ([], {}))
refuse[0] = False
ok("then it is sent, and the phone is told", (until(lambda: see()["done"] == {"ext-1": "sent"}), got), (True, [("ext-1", A["text"], "answer")]))
ok("an answered question is not shown again", see()["waiting"], [])
time.sleep(5); ok("it is sent once only", len(got), 1)
B.kill(); B.wait(); state.update(trouble="まだ取りに行っていません", waiting=[])
tell({"put": {"answers": [A, {"id": "ext-2", "text": "二つ目"}]}}); B = bridge(); time.sleep(6)
ok("after a restart: known answers stay known, and nothing is judged before the desk has looked", (see()["done"], len(got)), ({"ext-1": "sent"}, 1))
state.update(trouble="", waiting=[])
ok("a question that is not waiting any more is told as such", until(lambda: see()["done"].get("ext-2") == "gone"), True)
state.update(waiting=[{"id": "ext-1-1", "name": "花子", "question": "なぜ？", "note": "戻りました", "draft": None}], taught={"question": "q", "answer": "a"})
ok("the same question came back to him: it is shown again, with why; and he sees what the Ghost said", until(lambda: [(w["id"], w["note"]) for w in see()["waiting"]] == [("ext-1-1", "戻りました")]) and see()["taught"]["answer"], "a")
tell({"put": {"answers": [{"id": "ext-1-1", "text": "理由を話せ", "kind": "approach"}]}})
ok("a way to answer goes as a way, not as an answer", until(lambda: len(got) == 2) and got[1], ("ext-1-1", "理由を話せ", "approach"))
ok("the log has no words of the talk", any(w in open(T + "/log").read() for w in ("欲し", "二つ目", "なぜ", private_words)), False)
stop()
