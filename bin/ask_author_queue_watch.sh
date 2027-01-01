#!/usr/bin/env bash
# 作者にエスカレートされた質問が待ち行列に来たら、作者に知らせる。cron から毎分流す。AI も main ghost も呼ばない。
# 取り方は ask_author_queue_pull.sh に任せる（pull、サーバーは読むだけ）。知らせ方は <notify_cmd> に任せる（文を stdin で、開く先の <answer_url> を --open= で渡す）。
# 同じ質問は一度だけ知らせる。知らせた質問の id を <state_file> に覚える。知らせに失敗したら覚えず、次の回でまた試す。
# 知らせに入れるのは件数だけ。質問の文も名前も入れない（通知は外のサーバーを通るため）。
# この PC が止まっている間は見ない。その間に来た質問は、次に動いたときに知らせる。
# --dry-run: 知らせの文を stdout に出すだけ。送らず、覚えない。
set -euo pipefail
NAME="$(basename "$0")"; DIR="$(cd "$(dirname "$0")" && pwd)"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <host:queue_dir> <state_file> <notify_cmd> <answer_url> [--dry-run]"; echo "example: $NAME jibundev-ghost:/home/ghost/ask_author_try/queue _queue_told.txt ~/bin/ntfy/ntfy_notification_send.sh https://ask.jibundev.starship.jp/desk/ --dry-run"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 1; }
[ "$#" -eq 4 ] || [ "$#" -eq 5 ] || usage "Wrong number of arguments"
[[ "$1" =~ ^[A-Za-z0-9_.-]+:/[A-Za-z0-9_/.-]+$ ]] || usage "Not <host>:<abs path>: $1"
[ -d "$(dirname "$2")" ] || usage "No such directory for state_file: $2"
[ -x "$3" ] || usage "Not executable: $3"
dry=false; [[ "$4" =~ ^https://[A-Za-z0-9./_-]+$ ]] || usage "Not an https address: $4"
if [ "$#" -eq 5 ]; then [ "$5" = "--dry-run" ] || usage "Unknown option: $5"; dry=true; fi
say() { echo "$(date '+%F %T') $NAME: $1" >&2; }

exec 9>"$2.lock"
flock -n 9 || { say "another run is still working; leaving it to that one"; exit 0; }
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT

timeout 45 "$DIR/ask_author_queue_pull.sh" "$1" >"$work/waiting" || { say "could not look at the queue; the next run tries again"; exit 1; }
python3 -c '
import json, sys
for line in sys.stdin:
    if line.strip():
        o = json.loads(line); print(o["id"], o.get("again", 0), sep="-")' <"$work/waiting" | sort -u >"$work/ids" || { say "could not read the queue; the next run tries again"; exit 1; }
touch "$work/told"; [ ! -f "$2" ] || sort -u "$2" >"$work/told"
new="$(comm -23 "$work/ids" "$work/told" | wc -l)"; all="$(wc -l <"$work/ids")"

if [ "$new" -gt 0 ]; then
  message="JibunDev Ghost に、作者への質問が新しく $new 件来ました（答えを待っている質問は全部で $all 件）。次にすること: この知らせを押して、答えてください。"
  if $dry; then echo "$message"; else
    say "telling the author: new $new, waiting $all"
    printf '%s\n' "$message" | "$3" "--open=$4" || { say "could not tell the author; the next run tries again"; exit 1; }
  fi
fi
if $dry; then say "dry run: new $new, waiting $all; nothing sent or remembered"; exit 0; fi
mv "$work/ids" "$2" # 答えの済んだ id はここで忘れる
