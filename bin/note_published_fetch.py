"""Keep what is really published on note, one JSON a file. Not to be called by itself; see note_published_fetch.sh."""
import json, os, re, sys, time, urllib.request
from concurrent.futures import ThreadPoolExecutor

account, out = sys.argv[1], sys.argv[2]
started = time.monotonic()


def get(path):
    for wait in (1, 3, 8, None):
        try:
            with urllib.request.urlopen("https://note.com/api/" + path, timeout=20) as r:
                return json.load(r)["data"]
        except (OSError, ValueError):
            if wait is None:
                raise
            time.sleep(wait)


def page(n):
    return get(f"v2/creators/{account}/contents?kind=note&page={n}")


def one(row):
    key, path = row["key"], os.path.join(out, row["key"] + ".json")
    if not os.path.exists(path):
        d = get("v3/notes/" + key)
        time.sleep(0.3)  # gently: it is somebody else's server
        if d["status"] != "published" or d.get("price"):
            return "skipped"
        kept = {"key": key, "title": d["name"], "date": d["publish_at"][:10], "url": f"https://note.com/{account}/n/{key}", "body": d["body"] or ""}
        with open(path + ".new", "w", encoding="utf-8") as f:
            json.dump(kept, f, ensure_ascii=False)
        os.replace(path + ".new", path)
        return "fetched"
    return "kept"


first = page(1)
size = len(first["contents"])
with ThreadPoolExecutor(3) as pool:
    rows = {r["key"]: r for p in [first, *pool.map(page, range(2, -(-first["totalCount"] // size) + 1))] for r in p["contents"]
            if r.get("status") == "published" and re.fullmatch(r"n[0-9a-f]{12}", r["key"])}
    done = {}
    for n, what in enumerate(pool.map(one, rows.values()), 1):
        done[what] = done.get(what, 0) + 1
        if n % 50 == 0:
            print(f"{time.strftime('%F %T')} {n}/{len(rows)}", file=sys.stderr)
for name in os.listdir(out):  # taken back on note: taken back here too
    if name.endswith(".json") and name[:-5] not in rows:
        os.remove(os.path.join(out, name)); done["removed"] = done.get("removed", 0) + 1
print(f"published: {len(rows)}, {done}, {time.monotonic() - started:.0f} s", file=sys.stderr)
