#!/usr/bin/env bash
# 訪問者に届いた答えを 1 つ読む（pull、読むだけ）。まだ届いていなければ、何も出さずに 0 で終わる。
# 「考え方を教える」の後、demo ghost がどう答え直したかを、作者が見るため。
# <host:queue_dir> <id>  delivered/<id>.json（{"state","answer","kind"}）を stdout に出す。
set -euo pipefail
NAME="$(basename "$0")"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <host:queue_dir> <id>"; echo "example: $NAME jibundev-ghost:/home/ghost/ask_author_try/queue 0123456789abcdef0123456789abcdef"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 1; }
[ "$#" -eq 2 ] || usage "Wrong number of arguments"
[[ "$1" =~ ^[A-Za-z0-9_.-]+:/[A-Za-z0-9_/.-]+$ ]] || usage "Not <host>:<abs path>: $1"
[[ "$2" =~ ^[A-Za-z0-9_-]{1,64}$ ]] || usage "Bad id (A-Za-z0-9_- だけ、1〜64 文字): $2"
H="${1%%:*}"; F="${1#*:}/delivered/$2.json"
ssh -o ConnectTimeout=10 -o BatchMode=yes "$H" "cd / && sudo -n -u ghost -H bash -c $(printf %q "[ ! -f $F ] || cat $F")"
