#!/usr/bin/env bash
# 作者のスマホと、この PC だけが持つ鍵を 1 つ作る。すでにあれば作らずに止まる。
# 鍵を替えるとき（スマホを無くしたときなど）は、古い <key_file> を消してから作り、ask_author_phone_setup.sh と ask_author_phone_pair.sh をもう一度実行し、橋を起動し直す。
set -euo pipefail
NAME="$(basename "$0")"; DIR="$(cd "$(dirname "$0")" && pwd)"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <key_file> <https_origin>"; echo "example: $NAME _phone_key.json https://ask.jibundev.starship.jp"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 1; }
[ "$#" -eq 2 ] || usage "Wrong number of arguments"
[ ! -e "$1" ] || usage "Already there, left as it is: $1"
[[ "$2" =~ ^https?://[A-Za-z0-9.:-]+$ ]] || usage "Not an origin: $2"
umask 077; python3 "$DIR/ask_author_phone_bridge.py" make "$1" "$2"
echo "$NAME: made $1. Next: run ask_author_phone_setup.sh" >&2
