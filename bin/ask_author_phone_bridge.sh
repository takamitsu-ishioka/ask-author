#!/usr/bin/env bash
# 作者の机（ask_author_queue_desk.sh）と作者のスマホの間をつなぐ。止めるまで動く。
# 机の質問と下書きに封をしてサーバーの箱に置き、スマホが封をして置いた答えを取り出して、机に渡す。サーバーには中身が読めない。
# 外からこの PC に入る口は作らない（4 秒ごとに、この PC が取りに行く）。答えた質問の id を <done_file> に覚える。
set -euo pipefail
NAME="$(basename "$0")"; DIR="$(cd "$(dirname "$0")" && pwd)"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <key_file> <desk_url> <done_file>"; echo "example: $NAME _phone_key.json http://127.0.0.1:18803 _phone_done.json"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 1; }
[ "$#" -eq 3 ] || usage "Wrong number of arguments"
[ -r "$1" ] || usage "No key file: $1"
[[ "$2" =~ ^http://127\.0\.0\.1:[0-9]+$ ]] || usage "Not a desk on this PC: $2"
[ -d "$(dirname "$3")" ] || usage "No such directory for done_file: $3"
umask 077; exec python3 "$DIR/ask_author_phone_bridge.py" run "$1" "$2" "$3"
