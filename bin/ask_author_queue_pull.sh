#!/usr/bin/env bash
# 公開側の待ち行列から、作者にエスカレートされた質問を取ってくる（pull、読むだけ）。
# 戦略4（Pull 鉄則）: 公開側は積むだけ、作者 PC が取りに行く。公開側から作者 PC へ押し込む口は作らない。
# <host:queue_dir> の asked/ にあって answered/ にまだ無い質問を、1 行 1 JSON で stdout に出す（ファイル名=id の古い順）。
# サーバーには一切書き込まない。副作用なし。answered/ 済みは出さないので、何度流しても未処理の分だけが出る。
set -euo pipefail
NAME="$(basename "$0")"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <host:queue_dir>"; echo "example: $NAME jibundev-ghost:/home/ghost/ask_author_try/queue"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 1; }
[ "$#" -eq 1 ] || usage "Wrong number of arguments"
[[ "$1" =~ ^[A-Za-z0-9_.-]+:/[A-Za-z0-9_/.-]+$ ]] || usage "Not <host>:<abs path>: $1"
H="${1%%:*}"; Q="${1#*:}"
far() { ssh -o ConnectTimeout=10 -o BatchMode=yes "$H" "cd / && sudo -n -u ghost -H bash -c $(printf %q "$1")"; }
# $Q はローカルで安全な文字だけ（上の regex）。$f $b はリモートで展開させる。空のときは nullglob で何も出さない。
far 'shopt -s nullglob; for f in '"$Q"'/asked/*.json; do b="$(basename "$f")"; [ -e "'"$Q"'/answered/$b" ] && continue; cat "$f"; echo; done'
