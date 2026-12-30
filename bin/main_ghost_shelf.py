"""The shelf of the main ghost, and its way to it (MCP over stdin and stdout). Not to be called by itself; see main_ghost_draft.sh."""
import glob, json, os, re, sys

SECRET = re.compile(r"sk-[A-Za-z0-9_-]{16,}|AKIA[A-Z0-9]{12,}|gh[opsu]_[A-Za-z0-9]{20,}|xox[a-z]-[A-Za-z0-9-]{10,}|AIza[A-Za-z0-9_-]{30,}|-----BEGIN[^-]*KEY-----.*?(?:-----END[^-]*-----|$)|(?i:(?:password|passwd|secret|token|api_?key)\w*\s*[=:]\s*)[^\s\\]{8,}", re.S)
MAIL = re.compile(r"[A-Za-z0-9._%+@*-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}")


def build(public, talks, memos, taught, out):
    def put(f, id_, kind, title, date, text, url="（公開していない）"):
        text = MAIL.sub("〔メールアドレス〕", SECRET.sub("〔伏せ字〕", text))
        f.write(json.dumps({"id": id_, "kind": kind, "title": title, "date": date, "url": url, "text": text}, ensure_ascii=False) + "\n")
    with open(out, "w", encoding="utf-8") as f:
        for path in sorted(glob.glob(os.path.join(talks, "*.tsv")), reverse=True):
            days = {}
            for line in open(path, encoding="utf-8"):
                c = line.rstrip("\n").split("\t")
                if len(c) == 4 and c[3].strip():
                    days.setdefault(c[0][:10], []).append(f"[{c[0][11:16]} {c[2]}] " + c[3].replace("\\n", "\n").replace("\\t", "\t"))
            for day in sorted(days, reverse=True):
                put(f, f"talk/{day}/{os.path.basename(path)[20:28]}", "対話の記録", f"{day} の対話", day, "\n".join(days[day]))
        for path in sorted(glob.glob(os.path.join(memos, "*.md"))):
            text = open(path, encoding="utf-8").read()
            if "公開しない" in text or os.path.basename(path) == "MEMORY.md":  # what he said not to publish does not even get this far
                continue
            put(f, "memo/" + os.path.basename(path)[:-3], "メモ", os.path.basename(path)[:-3], "", text)
        if os.path.exists(taught):
            put(f, "taught", "作者が教えた答え", "作者が教えた答え", "", open(taught, encoding="utf-8").read())
        for line in open(public, encoding="utf-8"):
            f.write(line)


def serve(shelf, bin_dir):
    sys.path.insert(0, bin_dir); sys.dont_write_bytecode = True
    import ghost_shelf
    names = {"search_shelf": "作者の記録・メモ・公開済みの文書を、言葉で探す。", "read_shelf": "文書を 1 つ読む。"}
    tools = [{"name": t["name"], "description": names[t["name"]] + t["description"].split("。", 1)[1], "inputSchema": t["input_schema"]} for t in ghost_shelf.TOOLS]
    for line in sys.stdin:
        m = json.loads(line)
        if "id" not in m:
            continue
        a = {"jsonrpc": "2.0", "id": m["id"]}
        if m["method"] == "initialize":
            a["result"] = {"protocolVersion": m["params"]["protocolVersion"], "capabilities": {"tools": {}}, "serverInfo": {"name": "shelf", "version": "1"}}
        elif m["method"] == "tools/list":
            a["result"] = {"tools": tools}
        elif m["method"] == "tools/call":
            text, bad = ghost_shelf.use(shelf, m["params"]["name"], m["params"].get("arguments") or {})
            a["result"] = {"content": [{"type": "text", "text": text}], "isError": bad}
        elif m["method"] == "ping":
            a["result"] = {}
        else:
            a["error"] = {"code": -32601, "message": "no such method"}
        print(json.dumps(a, ensure_ascii=False), flush=True)


def check(shelf):
    """What the AI said, made into what the author sees. A quote that is not in the document it names is marked: the AI does not judge itself."""
    text = json.load(sys.stdin)["result"]
    o = json.loads(text[text.index("{"):text.rindex("}") + 1])
    docs, same = {json.loads(l)["id"]: json.loads(l) for l in open(shelf, encoding="utf-8")}, lambda s: re.sub(r"\s+", "", s)
    sources = []
    for s in o.get("sources") or []:
        d = docs.get(str(s.get("id"))); q = str(s.get("quote", "")).strip()
        sources.append({"title": d["title"] if d else str(s.get("id")), "quote": q, "public": bool(d) and d["url"].startswith("https://"), "found": bool(d and q) and same(q) in same(d["text"])})
    print(json.dumps({"answer": str(o.get("answer") or "").strip(), "sources": sources, "note": str(o.get("note") or "").strip()}, ensure_ascii=False))


{"build": build, "serve": serve, "check": check}[sys.argv[1]](*sys.argv[2:])
