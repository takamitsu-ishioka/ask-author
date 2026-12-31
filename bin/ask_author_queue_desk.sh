#!/usr/bin/env bash
# 本番用の作者側 web desk（待ち行列 queue 専用）の薄いラッパー。
# サーバーの待ち行列から質問を pull → main ghost が作者だけに下書き → 作者が答えると push。front とは話さない。
# 画面は http://127.0.0.1:<port>/ で開く。Q&A に絞る（teaching/review/quota は無い）。
set -euo pipefail
NAME="$(basename "$0")"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <port> <host:queue_dir> <host:conv_dir> <draft_cmd> <taught_file> <poll_seconds>"; echo "example: $NAME 18803 jibundev-ghost:/home/ghost/ask_author_try/queue jibundev-ghost:/home/ghost/ask_author_try/conversations \"\$PWD/bin/main_ghost_local_draft.sh\" ~/_taught/taught.jsonl 20"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 1; }
[ "$#" -eq 6 ] || usage "Wrong number of arguments"
[[ "$1" =~ ^[0-9]+$ ]] || usage "port は数字: $1"
[[ "$2" =~ ^[A-Za-z0-9_.-]+:/[A-Za-z0-9_/.-]+$ ]] || usage "Not <host>:<abs path>: $2"
[[ "$3" =~ ^[A-Za-z0-9_.-]+:/[A-Za-z0-9_/.-]+$ ]] || usage "Not <host>:<abs path>: $3"
[ -x "$4" ] || usage "draft_cmd が実行できません: $4"
[ -f "$5" ] || usage "taught_file がありません: $5"
[[ "$6" =~ ^[0-9]+$ ]] || usage "poll_seconds は数字: $6"
DIR="$(cd "$(dirname "$0")" && pwd)"
echo "queue desk on http://127.0.0.1:$1/  （待ち行列: $2, 会話: $3, $6 秒ごとに取りに行く）" >&2
exec python3 "$DIR/ask_author_queue_desk.py" "$1" "$2" "$3" "$4" "$5" "$6"
