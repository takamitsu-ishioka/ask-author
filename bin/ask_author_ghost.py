"""Not to be called by itself; see ask_author_ghost.sh."""
import json, os, re, sys

if sys.argv[1] == "taught":
    got = {}
    for line in open(sys.argv[2], encoding="utf-8") if os.path.exists(sys.argv[2]) else ():
        o = json.loads(line); got.pop(o["question"], None)
        if o["answer"]:
            got[o["question"]] = o["answer"]
    print("# 作者が教えた答え\n")
    for q, a in got.items():
        print(f"## 質問: {' '.join(q.split())}\n\n{a}\n")
    if not got:
        print("まだ無い")
else:
    s = sys.stdin.read(); ask = "[[ask_author]]" in s and sys.argv[2] == "answer"
    print(re.sub(r"\n{3,}", "\n\n", re.sub(r"[ \t]*\[\[(?:ask_author|audience:\w+)\]\]", "", s)).strip() + ("\n[[ask_author]]" if ask else ""))
