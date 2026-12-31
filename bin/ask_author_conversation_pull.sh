#!/usr/bin/env bash
# 公開側の会話記録から、ある会話のこれまでのやり取りを取ってくる（pull、読むだけ）。
# エスカレーションされた質問の「これ」などが、会話の前の答えを指すとき、main ghost に渡す履歴に使う。
# 戦略4（Pull 鉄則）: 公開側は積むだけ、作者 PC が取りに行く。公開側から押し込む口は作らない。
# <host:conv_dir> の <conversation_id>.jsonl を 1 行 1 ターン（{time,name,question,answer,model}）で stdout に出す。無ければ何も出さない。副作用なし。
set -euo pipefail
NAME="$(basename "$0")"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <host:conv_dir> <conversation_id>"; echo "example: $NAME jibundev-ghost:/home/ghost/ask_author_try/conversations ext-00112233aabbccdd"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 1; }
[ "$#" -eq 2 ] || usage "Wrong number of arguments"
[[ "$1" =~ ^[A-Za-z0-9_.-]+:/[A-Za-z0-9_/.-]+$ ]] || usage "Not <host>:<abs path>: $1"
[[ "$2" =~ ^[A-Za-z0-9_-]{1,64}$ ]] || usage "Bad conversation_id: $2"
H="${1%%:*}"; D="${1#*:}"; C="$2"
far() { ssh -o ConnectTimeout=10 -o BatchMode=yes "$H" "cd / && sudo -n -u ghost -H bash -c $(printf %q "$1")"; }
# $D はローカルで安全な文字だけ、$C は filename-safe（上の regex）。リモートで組み立てて読むだけ。
far 'f="'"$D"'/'"$C"'.jsonl"; [ -e "$f" ] && cat "$f" || true'
