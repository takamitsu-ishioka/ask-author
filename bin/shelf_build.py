"""Put what is already public on one shelf: one document a line. Not to be called by itself; see shelf_build.sh."""
import html, json, os, re, subprocess, sys, unicodedata, urllib.error, urllib.request
from concurrent.futures import ThreadPoolExecutor

list_path, note_dir, out, words_path = sys.argv[1:5]
MAIL = re.compile(r"[A-Za-z0-9._%+@*-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}")
WORDS = [w[1] for w in (l.rstrip("\n").split("\t") for l in open(words_path, encoding="utf-8")) if len(w) > 1 and w[0] == "ng" and w[1].strip()]
if not WORDS:
    sys.exit("shelf_build.sh: no ng words in " + words_path)
NG = re.compile("|".join(re.escape(unicodedata.normalize("NFC", w)) for w in sorted(WORDS, key=len, reverse=True)), re.I)


def blot(s):
    return NG.sub("〔伏せ字〕", MAIL.sub("〔メールアドレス〕", unicodedata.normalize("NFC", s)))


docs = []


def git(repo, *a):
    return subprocess.run(["git", "-C", os.path.expanduser(repo), "-c", "core.quotepath=off", *a], check=True, capture_output=True, text=True).stdout


def add(id_, kind, title, date, url, text):
    text = blot(text)
    text = re.sub(r"\n{3,}", "\n\n", re.sub(r"[ \t]+\n", "\n", text)).strip()
    if text:
        docs.append({"id": id_, "kind": kind, "title": blot(title.strip()), "date": date, "url": url, "text": text})


def plain(b):  # the body of a note article, as text
    b = re.sub(r"(?i)<br ?/?>", "\n", b)
    b = re.sub(r"<h([23])[^>]*>", lambda m: "\n\n" + "#" * int(m[1]) + " ", b)
    b = re.sub(r"<li[^>]*>", "\n- ", b)
    b = re.sub(r"<hr[^>]*>", "\n\n---\n\n", b)
    b = re.sub(r"<blockquote[^>]*>", "\n\n〔引用〕", b)
    b = re.sub(r"</blockquote>", "〔引用おわり〕\n\n", b)
    b = re.sub(r"</(?:p|h[23]|pre|figure|ul|ol)>", "\n\n", b)
    return html.unescape(re.sub(r"<[^>]+>", "", b))


for name in sorted(os.listdir(note_dir)):
    if name.endswith(".json"):
        d = json.load(open(os.path.join(note_dir, name), encoding="utf-8"))
        add("note/" + d["key"], "作者の note 記事", d["title"], d["date"], d["url"], plain(d["body"]))


def there(url):
    try:
        with urllib.request.urlopen(urllib.request.Request(url, method="HEAD"), timeout=15) as r:
            return r.url == url
    except urllib.error.HTTPError:
        return False


def repo(row):  # only what is pushed to a public repository, not what lies on this PC
    where, kind, base, want, never = row
    full = re.sub(r".*github\.com[:/]|\.git$", "", git(where, "remote", "get-url", "origin").strip())
    about = json.loads(subprocess.run(["gh", "repo", "view", full, "--json", "visibility,defaultBranchRef"], check=True, capture_output=True, text=True).stdout)
    if about["visibility"] != "PUBLIC":
        sys.exit(f"shelf_build.sh: not a public repository: {full}")
    main = about["defaultBranchRef"]["name"]
    git(where, "fetch", "-q", "origin", main)
    files = set(git(where, "ls-tree", "-r", "--name-only", "origin/" + main).splitlines())
    got = []
    for f in sorted(files):
        if not re.fullmatch(want, f) or re.search(never, f):
            continue
        text = git(where, "show", f"origin/{main}:{f}")
        head = re.match(r"---\n(.*?)\n---\n", text, re.S)
        meta = head[1] if head else ""
        if base == "zenn" and not re.search(r"^published: true$", meta, re.M):
            continue
        date = git(where, "log", "--format=%as", *(["--diff-filter=A"] if base == "zenn" else ["-1"]), "origin/" + main, "--", f).split()[-1]
        title = re.search(r'^title: *"?(.*?)"?$', meta, re.M) or re.search(r"^# +(.+)$", text, re.M)
        stem = f[:-3]
        page = stem[:-6] if stem.endswith("README") else stem + ".html"
        url = (f"https://zenn.dev/kisaburo_y/articles/{os.path.basename(stem)}" if base == "zenn"
               else base + page if base != "-" and there(base + page) else f"https://github.com/{full}/blob/{main}/{f}")
        got.append((full.split("/")[1] + "/" + stem, kind, title[1] if title else f, date, url, text[head.end():] if head else text))
    return got


rows = [l.rstrip("\n").split("\t") for l in open(list_path, encoding="utf-8") if l.strip() and not l.startswith("#")]
with ThreadPoolExecutor(4) as pool:
    for got in pool.map(repo, rows):
        for g in got:
            add(*g)

if len({d["id"] for d in docs}) != len(docs):
    sys.exit("shelf_build.sh: two documents with the same id")
if any(MAIL.search(s) or NG.search(s) for d in docs for s in d.values()):
    sys.exit("shelf_build.sh: an email address or an ng word remains: stopped")
docs.sort(key=lambda d: d["date"], reverse=True)  # new ones first
with open(out + ".new", "w", encoding="utf-8") as f:
    for d in docs:
        f.write(json.dumps(d, ensure_ascii=False) + "\n")
os.replace(out + ".new", out)
kinds = {}
for d in docs:
    kinds[d["kind"]] = kinds.get(d["kind"], 0) + 1
print(f"shelf: {len(docs)} documents, {sum(len(d['text']) for d in docs)} characters, {kinds}", file=sys.stderr)
