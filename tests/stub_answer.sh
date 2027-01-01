#!/usr/bin/env bash
# Stands in for ghost_public_answer.sh: question on stdin, answer on stdout. No AI. What the author taught (file: $1) is known word for word. What it does not know ends with [[ask_author]].
set -euo pipefail
[ -z "${STUB_COUNT:-}" ] || echo x >>"$STUB_COUNT"
Q="$(cat)"
python3 - "$1" "$Q" <<'P' && exit 0
import json, os, sys
got = ""
for line in open(sys.argv[1], encoding="utf-8") if os.path.exists(sys.argv[1]) else ():
    o = json.loads(line); got = o["answer"] if o["question"] == sys.argv[2] else got
print("分かりません。\n[[ask_author]]" if "答えられない" in got else got) if got else sys.exit(1)
P
case "$Q" in
  残高切れ) exit 3 ;;
  *料金*|*いくら*) echo "無料です。気が向いたら、ご寄付をお願いします。" ;;
  *) printf '資料には書いてありません。\n[[ask_author]]\n' ;;
esac
