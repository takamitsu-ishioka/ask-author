#!/usr/bin/env python3
# 本番用の作者側 web desk（待ち行列 queue 専用）。ask_author_queue_desk.sh から呼ぶ。実行許可は付けない。
# やること: サーバーの待ち行列から質問を pull → main ghost が作者だけに下書き → 作者が答え、または考え方を書くと push。
# 考え方は訪問者に見せず、サーバーの demo ghost がそれで答え直す。どう答えたかを読んで作者に見せ、うまくいった考え方はこの PC の記録にも残す。
# front とは話さない（review/quota は無い）。エスカレーションの Q&A に絞る。127.0.0.1 だけで待つ。
import sys, os, re, json, time, threading, subprocess, tempfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

port, queue, conv_dir, draft_cmd, taught_file, poll = int(sys.argv[1]), sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5], int(sys.argv[6])
HERE = os.path.dirname(os.path.abspath(__file__))
PULL = os.path.join(HERE, "ask_author_queue_pull.sh")
PUSH = os.path.join(HERE, "ask_author_queue_push.sh")
RESULT = os.path.join(HERE, "ask_author_queue_result.sh")
CONV = os.path.join(HERE, "ask_author_conversation_pull.sh")
PAGE = os.path.join(HERE, "queue_desk.html")
MARK = re.compile(r"\s*\[\[(?:ask_author|audience:\w+)\]\]\s*")  # ghost の内部マーカーは履歴から除く

teaching = {}  # the visitor's number -> what he taught, until the demo ghost has answered with it or the question came back
waiting, drafts, lock, mainghost = {}, {}, threading.Lock(), threading.Lock()
state = {"trouble": "まだ取りに行っていません", "taught": None}  # taught: the last way he taught, and what the demo ghost then said

def history(conv_id):  # サーバーからこの会話のこれまでのやり取りを取り、前のやり取りを transcript にする（「これ」などが前の答えを指すとき用）。失敗しても空を返すだけ
    try:
        r = subprocess.run([CONV, conv_dir, conv_id], capture_output=True, text=True, timeout=30)
        if r.returncode != 0:
            return ""
        turns = []
        for line in r.stdout.splitlines():
            line = line.strip()
            if not line:
                continue
            try:
                d = json.loads(line)
            except Exception:
                continue
            q = (d.get("question") or "").strip()
            a = MARK.sub("", d.get("answer") or "").strip()
            if q:
                turns.append((q, a))
        turns = turns[:-1]  # 末尾は今まさにエスカレーションされた質問。別に渡すので落とす
        return "\n\n".join(f"訪問者: {q}" + (f"\nGhost: {a}" if a else "") for q, a in turns)
    except Exception:
        return ""

def draft(k, question, conv_id=""):  # main ghost は作者の記録をのぞく。見えるのは作者だけ。一度に一つ（mainghost ロック）
    with mainghost:
        with lock:
            if k not in waiting:  # 作者の番が来る前に消えた
                drafts.pop(k, None); return
        hist = history(conv_id) if conv_id else ""  # 前のやり取り。main ghost は訪問者の画面も会話の記録も持たないので、ここで渡す
        hf = None
        try:
            args = [draft_cmd, taught_file]
            if hist:
                hfd, hf = tempfile.mkstemp(prefix="askauthor_hist_")
                os.write(hfd, hist.encode()); os.close(hfd)
                args.append(hf)
            r = subprocess.run(args, input=question, capture_output=True, text=True, timeout=180)
            d = json.loads(r.stdout) if r.returncode == 0 and r.stdout.strip() else {"answer": "", "sources": [], "note": "main ghost が動きませんでした"}
        except Exception as e:
            d = {"answer": "", "sources": [], "note": f"main ghost が動きませんでした（{type(e).__name__}）"}
        finally:
            if hf:
                try: os.unlink(hf)
                except Exception: pass
        with lock:
            if k in waiting:
                drafts[k] = d

def fetch():  # 作者 PC が取りに行く（pull）。外からは誰も呼べない
    try:
        r = subprocess.run([PULL, queue], capture_output=True, text=True, timeout=30)
        if r.returncode != 0:
            with lock: state["trouble"] = "サーバーにつながりません"
            return
        got = {}
        for line in r.stdout.splitlines():
            line = line.strip()
            if not line: continue
            try:
                o = json.loads(line)
            except Exception:
                continue
            if isinstance(o, dict) and isinstance(o.get("id"), str):
                o["ask"] = o["id"]  # the visitor's number. A question that came back gets a new number here, so that the phone does not take it for the one answered before
                if o.get("again"): o["id"] = f'{o["ask"]}-{o["again"]}'
                got[o["id"]] = o
        new = []
        with lock:
            state["trouble"] = ""
            for k in list(waiting):  # もう待ち行列に無い（他で処理済み）なら外す
                if k not in got:
                    waiting.pop(k, None); drafts.pop(k, None)
            for k, o in got.items():
                if k not in waiting:
                    if o.get("again"): teaching.pop(o["ask"], None)
                    if state["taught"] and o.get("again") and state["taught"]["id"] == o["ask"]: state["taught"] = None  # it did not work: the note on the question says so
                    waiting[k] = o; drafts[k] = None; new.append((k, o.get("question", ""), o.get("conversation_id", "")))
        for k, q, cid in new:
            threading.Thread(target=draft, args=(k, q, cid), daemon=True).start()
    except Exception:
        with lock: state["trouble"] = "サーバーにつながりません"

def result(t):  # what did the demo ghost say with the way he taught? Seen by him too, and kept on this PC when it worked
    n = 0
    while True:  # also after he went on to the next question: what worked is always kept
        n += 1; time.sleep(5 if n <= 50 else 60)
        with lock:
            if teaching.get(t["id"]) is not t: return  # it came back
            if n == 50 and state["taught"] and state["taught"]["id"] == t["id"]: state["taught"] = {**t, "late": True}
        try:
            r = subprocess.run([RESULT, queue, t["id"]], capture_output=True, text=True, timeout=30)
            d = json.loads(r.stdout) if r.returncode == 0 and r.stdout.strip() else None
        except Exception:
            d = None
        if d:
            with lock:
                with open(taught_file, "a", encoding="utf-8") as f:
                    f.write(json.dumps({"time": time.strftime("%Y-%m-%dT%H:%M:%S%z"), "question": t["question"], "answer": t["text"], "type": "approach"}, ensure_ascii=False) + "\n")
                teaching.pop(t["id"], None)
                if state["taught"] and state["taught"]["id"] == t["id"]: state["taught"] = {**t, "answer": d["answer"]}
            return

def watch():
    while True:
        fetch(); time.sleep(poll)

class Desk(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def local(self): return self.headers.get("Host") in (f"127.0.0.1:{port}", f"localhost:{port}")
    def give(self, code, body, kind="application/json"):
        b = body if isinstance(body, bytes) else (json.dumps(body, ensure_ascii=False) if kind == "application/json" else body).encode()
        self.send_response(code); self.send_header("Content-Type", kind); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)

    def do_GET(self):
        if not self.local(): return self.give(403, {"error": "local only"})
        if self.path == "/":
            return self.give(200, open(PAGE, encoding="utf-8").read(), "text/html; charset=utf-8")
        if self.path == "/state":
            with lock:
                items = sorted(waiting.values(), key=lambda o: o.get("time", ""))
                return self.give(200, {"trouble": state["trouble"], "taught": state["taught"], "waiting": [{**o, "draft": drafts.get(o["id"])} for o in items]})
        return self.give(404, {"error": "no"})

    def do_POST(self):
        if not self.local(): return self.give(403, {"error": "local only"})
        n = int(self.headers.get("Content-Length") or 0)
        if not 0 < n < 60000 or self.headers.get("Content-Type") != "application/json":
            return self.give(400, {"error": "bad"})
        try:
            o = json.loads(self.rfile.read(n))
        except Exception:
            return self.give(400, {"error": "bad json"})
        if self.path == "/answer" and isinstance(o, dict) and isinstance(o.get("id"), str) and isinstance(o.get("text"), str) and o["text"].strip():
            how = "approach" if o.get("kind") == "approach" else "answer"
            with lock:
                w = waiting.get(o["id"])
                if not w: return self.give(409, {"error": "もう待ち行列にありません"})
            try:
                r = subprocess.run([PUSH, queue, w["ask"], how], input=o["text"], capture_output=True, text=True, timeout=30)
            except Exception:
                return self.give(502, {"error": "サーバーにつながりません"})
            if r.returncode != 0:
                return self.give(502, {"error": "push に失敗しました", "detail": r.stderr[-300:]})
            with lock:
                waiting.pop(o["id"], None); drafts.pop(o["id"], None)
                state["taught"] = t = {"id": w["ask"], "question": w["question"], "text": o["text"].strip(), "answer": ""} if how == "approach" else None
                if t: teaching[w["ask"]] = t
            if t: threading.Thread(target=result, args=(t,), daemon=True).start()
            return self.give(200, {"ok": True})
        return self.give(400, {"error": "bad"})

threading.Thread(target=watch, daemon=True).start()
ThreadingHTTPServer(("127.0.0.1", port), Desk).serve_forever()
