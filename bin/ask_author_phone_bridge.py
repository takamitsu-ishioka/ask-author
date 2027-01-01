"""The PC's side of the author's phone. See ask_author_phone_bridge.sh and ask_author_phone_key_make.sh; phone/phone.js is the phone's side."""
import base64
import datetime
import gzip
import hashlib
import hmac
import json
import os
import re
import secrets
import sys
import time
import urllib.error
import urllib.request

from cryptography.exceptions import InvalidTag
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

EVERY, BEAT, KEEP = 4, 60, 200  # seconds between looks, seconds between signs of life, answered ids remembered


def say(text):
    print(f"{datetime.datetime.now():%Y-%m-%d %H:%M:%S} ask_author_phone_bridge: {text}", file=sys.stderr, flush=True)


class Box:
    def __init__(self, key, what, base):
        def made(t):
            return hmac.new(key, f"ask-author phone v1 {what} {t}".encode(), "sha256").digest()
        token = made("token")[:16]
        self.token, self.id, self.lock = token.hex(), hashlib.sha256(token).hexdigest()[:32], AESGCM(made("key"))
        self.url = f"{base}/box/{self.id}"

    def put(self, o):
        iv = secrets.token_bytes(12)
        body = b"\x01" + iv + self.lock.encrypt(iv, gzip.compress(json.dumps(o, ensure_ascii=False).encode()), self.id.encode())
        call(self.url, "PUT", body, {"X-Box-Token": self.token})

    def get(self):
        try:
            b = call(self.url)
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return None
            raise
        if b[:1] != b"\x01":
            raise ValueError("not a box of version 1")
        return json.loads(gzip.decompress(self.lock.decrypt(b[1:13], b[13:], self.id.encode())))


def call(url, method="GET", body=None, headers=None):
    with urllib.request.urlopen(urllib.request.Request(url, body, {"User-Agent": "box"} | (headers or {}), method=method), timeout=20) as r:
        return r.read()


def read_key(path):
    with open(path) as f:
        o = json.load(f)
    return base64.urlsafe_b64decode(o["key"] + "="), o["server"]


def remember(path, done):
    with open(path + ".new", "w") as f:
        json.dump(dict(list(done.items())[-KEEP:]), f)
    os.replace(path + ".new", path)


def take(answers, state, desk, done, done_path):
    """Hand the phone's answers to the desk. What became of each is kept in done: trying -> sent, or gone."""
    waiting = {w["id"] for w in state["waiting"]}
    for a in answers:
        who, text = a.get("id"), a.get("text")
        if not (isinstance(who, str) and re.fullmatch(r"[A-Za-z0-9_-]{1,64}", who) and isinstance(text, str) and text.strip()) or done.get(who) in ("sent", "gone"):
            continue
        if who in waiting:
            done[who] = "trying"
            remember(done_path, done)  # before: if this stops half-way, the next start still knows that it was sent
            try:
                call(f"{desk}/answer", "POST", json.dumps({"id": who, "text": text, "kind": "approach" if a.get("kind") == "approach" else "answer"}).encode(), {"Content-Type": "application/json"})
            except OSError as e:
                say(f"the desk did not take the answer to {who}: {e}; trying again")
                continue
            done[who] = "sent"
            say(f"the answer to {who} is sent")
        elif state["trouble"]:
            continue  # the desk does not know yet what is waiting
        else:
            done[who] = "sent" if done.get(who) == "trying" else "gone"
            say(f"{who} is not waiting any more: {done[who]}")
        remember(done_path, done)


def run(key_path, desk, done_path):
    key, server = read_key(key_path)
    q, a = Box(key, "q", server), Box(key, "a", server)
    done = json.load(open(done_path)) if os.path.exists(done_path) else {}
    told, at, bad = None, 0, ""
    while True:
        try:
            try:
                state = json.loads(call(f"{desk}/state"))
            except OSError:
                state = {"trouble": "机が動いていません。1 分ほどで、自動で動き直します", "waiting": []}
            mine = a.get()
            answers = mine.get("answers", []) if isinstance(mine, dict) else []
            take([x for x in answers if isinstance(x, dict)], state, desk, done, done_path)
            view = {"trouble": state["trouble"], "taught": state.get("taught"), "waiting": [w for w in state["waiting"] if done.get(w["id"]) != "sent"],
                    "done": {x["id"]: done[x["id"]] for x in answers if isinstance(x, dict) and done.get(x.get("id")) in ("sent", "gone")}}
            if view != told or time.time() - at > BEAT:
                q.put({"time": int(time.time()), **view})
                told, at = view, time.time()
            if bad:
                say("working again")
            bad = ""
        except (OSError, ValueError, InvalidTag, KeyError, TypeError) as e:
            if repr(e) != bad:  # once, not every 4 seconds
                say(f"failed: {e!r}; trying again")
            bad = repr(e)
        time.sleep(EVERY)


if __name__ == "__main__":
    if sys.argv[1] == "make":
        with open(sys.argv[2], "x") as f:
            json.dump({"server": sys.argv[3].rstrip("/"), "key": base64.urlsafe_b64encode(secrets.token_bytes(32)).decode().rstrip("=")}, f)
    elif sys.argv[1] == "ids":
        k, s = read_key(sys.argv[2])
        print(Box(k, "q", s).id, Box(k, "a", s).id)
    else:
        run(*sys.argv[2:5])
