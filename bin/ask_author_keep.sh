#!/usr/bin/env bash
# <command> を 1 つだけ動かし続けるためのもの。cron から毎分流す。もう動いていれば何もせずに終わる。止まっていれば起動する。
# cron の PATH には claude が無いので、~/.local/bin を足す。
set -euo pipefail
NAME="$(basename "$0")"; DIR="$(cd "$(dirname "$0")" && pwd)"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <lock_file> <command> [args...]"; echo "example: $NAME _queue_desk.lock bin/ask_author_queue_desk.sh 18803 ..."; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 1; }
[ "$#" -ge 2 ] || usage "Too few arguments"
[ -d "$(dirname "$1")" ] || usage "No such directory for lock_file: $1"
lock="$1"; shift; exec 8>"$lock"; flock -n 8 || exit 0
echo "$(date '+%F %T') $NAME: starting $(basename "$1")" >&2
PATH="$HOME/.local/bin:$PATH" exec "$@"
