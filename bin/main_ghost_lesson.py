"""Lessons for the demo ghost: what the main ghost is asked, what it said, and the paper of precedents. Not to be called by itself; see main_ghost_review.sh and ask_author_desk.sh."""
import json, re, sys, time

flat = lambda s: " ".join(str(s or "").split())


def ask(precedents, given):
    o = json.load(open(given, encoding="utf-8"))
    safe = lambda s: s.replace("<", "＜")  # nothing in a talk can close its own box
    print("<precedents>\n" + open(precedents, encoding="utf-8").read() + "</precedents>\n<already>\n" + "\n".join("- " + safe(flat(a)) for a in o["already"]) + "\n</already>\n<talk>")
    for t in o["talk"]:
        print(f'[time={t["time"]} who={t["who"]}]\n{safe(t["text"])}')
    print("</talk>")


def check(given):
    """What the AI said, made into a proposal; without a true quote and all its parts it is nothing."""
    text = json.load(sys.stdin)["result"]
    o = json.loads(text[text.index("{"):text.rindex("}") + 1])
    same = lambda s: re.sub(r"\s+", "", str(s or "")).replace("＜", "<")
    said = [same(t["text"]) for t in json.load(open(given, encoding="utf-8"))["talk"] if t["who"] == "ghost"]
    p = {k: flat(o.get(k)) for k in ("title", "what", "lesson", "quote", "question")}
    ok = o.get("found") is True and all(p.values()) and len(same(p["quote"])) >= 5 and any(same(p["quote"]) in s for s in said)
    print(json.dumps({"found": True, **p} if ok else {"found": False, "void": o.get("found") is True}, ensure_ascii=False))


def add(precedents, tests, p):
    """After the author's yes. The number of the precedent comes back."""
    old = open(precedents, encoding="utf-8").read()
    n = max([int(x) for x in re.findall(r"^(\d+)\. \d{4}-\d\d-\d\d:", old, re.M)], default=0) + 1
    with open(precedents, "a", encoding="utf-8") as f:
        f.write(("" if old.endswith("\n") else "\n") + f"\n{n}. {time.strftime('%Y-%m-%d')}: {flat(p['what'])}\n   教訓: {flat(p['lesson'])}\n")
    with open(tests, "a", encoding="utf-8") as f:
        f.write(f"判例{n} {flat(p['title'])}\t{flat(p['question'])}\n")
    return n


if __name__ == "__main__":
    {"ask": ask, "check": check}[sys.argv[1]](*sys.argv[2:])
