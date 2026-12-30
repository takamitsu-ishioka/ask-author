"""One question from a chat to the Ghost. Not to be called by itself; see ask_author_relay.sh."""
import json, sys, time, urllib.error, urllib.request

front, desk, talk, what = sys.argv[1].rstrip("/"), sys.argv[2].rstrip("/"), sys.argv[3], sys.argv[4]


def call(url, o=None):
    r = urllib.request.Request(url, None if o is None else json.dumps(o).encode(), {"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(r, timeout=200) as a:
            return json.load(a)
    except urllib.error.HTTPError as e:
        sys.exit(f"ask_author_relay.sh: {url.rsplit('/', 1)[1][:10]}: {e.code} " + {429: "no more questions today", 503: "no money left for the AI", 409: "this question is over"}.get(e.code, "no answer"))


def lesson(s):  # what the main ghost noticed in earlier talks
    for g in s.get("lessons", []):
        print(json.dumps({"lesson_waits_for_the_author": g}, ensure_ascii=False, indent=1))


state, text = lambda: call(f"{desk}/state?tab={talk[:8]}"), sys.stdin.read().strip()
if what == "ask":
    state(); time.sleep(1.5)  # the author is here: he looks through this chat
    k = call(front + "/ask", {"question": text, "talk": talk})["id"]
    while True:
        s, w = state(), call(f"{front}/wait/{k}")
        if w["state"] != "asking":
            print(json.dumps({"id": k, "who": w["state"], "answer": w["answer"]}, ensure_ascii=False, indent=1)); lesson(s); break
        d = next((q["draft"] for q in s["waiting"] if q["id"] == k), None)
        if d:
            print(json.dumps({"id": k, "who": "main ghost asks the author", "draft": d}, ensure_ascii=False, indent=1)); break
        time.sleep(1)
else:
    state(); time.sleep(1.5); call(desk + "/answer", {"id": what, "text": text, "how": "own"}); print(json.dumps(call(f"{front}/wait/{what}"), ensure_ascii=False, indent=1))
