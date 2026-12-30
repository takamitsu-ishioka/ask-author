#!/usr/bin/env bash
# Try the voice of one page (draw: how the visitor's page draws answers, and what it remembers) with a false voice and a false server, in Chrome without a window. No microphone, nothing is sent.
set -euo pipefail
[ "$#" -eq 2 ] && [[ "$2" =~ ^(author|visitor|draw)$ ]] || { N="$(basename "$0")"; { echo "$N: Give Chrome and a page"; echo "usage: $N <chrome> author|visitor|draw"; echo "example: $N '/mnt/c/Program Files/Google/Chrome/Application/chrome.exe' author"; } >&2; exit 2; }
cd "$(dirname "${BASH_SOURCE[0]}")/.."; W="$(mktemp -d /mnt/c/Temp/aa_XXXX)"; trap 'sleep 1; rm -rf "$W" 2>/dev/null || true' EXIT
python3 - "$2" "$W/p.html" <<'P'
import sys
r=lambda p: open(p,encoding="utf-8").read(); s=r("bin/"+{"draw":"visitor"}.get(sys.argv[1],sys.argv[1])+".html"); a='<script src="/shared.js"></script>'; assert s.count(a)==1
open(sys.argv[2],"w",encoding="utf-8").write('<!DOCTYPE html><meta charset="utf-8"><script>'+r(f"tests/{sys.argv[1]}_voice_try.js")+'</script>'+s.replace(a,'<script>'+r("bin/shared.js")+'</script>'))
P
timeout 40 "$1" --headless --disable-gpu --user-data-dir="$(wslpath -w "$W")\\p" --window-size=500,760 --virtual-time-budget=16000 --dump-dom "file:///$(wslpath -m "$W")/p.html" 2>/dev/null | python3 -c '
import sys,re,html; m=re.findall(r"<pre id=\"result\">((?:ok|NG) .*?)</pre>",sys.stdin.read(),re.S); t=html.unescape(m[-1]) if m else "NG   no result"; print(t); sys.exit("NG" in t)'
