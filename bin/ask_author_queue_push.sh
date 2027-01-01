#!/usr/bin/env bash
# 作者の答えを公開側の待ち行列に返す（push）。<id> の質問に答えを付け、asked/ から外す。冪等（何度流しても同じ結果）。
# <host:queue_dir> <id> <answer|approach>  文は stdin。answer: そのまま訪問者に届く。approach: 答え方の指図。訪問者には見せず、demo ghost がそれで答え直す。
# answered/<id>.json を原子的に置き、asked/<id>.json を消す。
# JSON は python で安全に組む（jq は使わない）。id は経路の注入を防ぐため限られた文字だけ。
set -euo pipefail
NAME="$(basename "$0")"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <host:queue_dir> <id> <answer|approach>"; echo "example: echo '答えです' | $NAME jibundev-ghost:/home/ghost/ask_author_try/queue ext-0123456789abcdef answer"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 1; }
[ "$#" -eq 3 ] || usage "Wrong number of arguments"
[[ "$1" =~ ^[A-Za-z0-9_.-]+:/[A-Za-z0-9_/.-]+$ ]] || usage "Not <host>:<abs path>: $1"
[[ "$2" =~ ^[A-Za-z0-9_-]{1,64}$ ]] || usage "Bad id (A-Za-z0-9_- だけ、1〜64 文字): $2"
H="${1%%:*}"; Q="${1#*:}"; ID="$2"
[[ "$3" =~ ^(answer|approach)$ ]] || usage "Not answer or approach: $3"
ANS="$(cat)"; [ -n "$ANS" ] || usage "No answer on stdin"
J="$(printf '%s' "$ANS" | python3 -c 'import json,sys,datetime; t=datetime.datetime.now(datetime.timezone(datetime.timedelta(hours=9))).isoformat(timespec="seconds"); print(json.dumps({"id":sys.argv[1],"answer":sys.stdin.read(),"how":sys.argv[2],"time":t},ensure_ascii=False))' "$ID" "$3")"
echo "to $1  id=$ID  $3  ($(printf '%s' "$ANS" | wc -c) bytes)" >&2
far() { ssh -o ConnectTimeout=10 -o BatchMode=yes "$H" "cd / && sudo -n -u ghost -H bash -c $(printf %q "$1")"; }
printf '%s' "$J" | gzip -c | far 'umask 077; mkdir -p '"$Q"'/answered; gzip -dc >'"$Q"'/answered/'"$ID"'.json.new && mv '"$Q"'/answered/'"$ID"'.json.new '"$Q"'/answered/'"$ID"'.json && rm -f '"$Q"'/asked/'"$ID"'.json'
echo "pushed $ID" >&2
