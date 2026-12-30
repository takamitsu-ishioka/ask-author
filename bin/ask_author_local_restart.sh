#!/usr/bin/env bash
# Starts both sides on the author's PC with the real Ghosts, after stopping the ones that run on the same two ports.
# The number of questions of today and the list of what was said begin again; what the author taught and the lessons stay.
set -euo pipefail
NAME="$(basename "$0")"
[ "$#" -eq 2 ] && [[ "$1 $2" =~ ^[0-9]+\ [0-9]+$ ]] || { { echo "$NAME: Give two ports"; echo "usage: $NAME <front_port> <desk_port>"; echo "example: $NAME 18801 18802"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 2; }
cd "$(dirname "${BASH_SOURCE[0]}")/.."
pkill -f "ask_author_front\.py $1 " || true; pkill -f "ask_author_desk\.py $2 " || true; sleep 1
T="$HOME/_taught/taught.jsonl"
setsid nohup bin/ask_author_front.sh "$1" bin/ask_author_local_answer.sh _token _answers.jsonl 10 30 "$T" >_front.log 2>&1 </dev/null &
setsid nohup bin/ask_author_desk.sh "$2" "http://127.0.0.1:$1" _token bin/main_ghost_local_draft.sh bin/ask_author_local_answer.sh "$T" \
  bin/main_ghost_local_review.sh 180 "$HOME/ghost/bin/ghost_precedents.md" "$HOME/ghost/tests/ghost_attack_questions.tsv" _lessons.jsonl >_desk.log 2>&1 </dev/null &
for p in "$1" "$2"; do for _ in $(seq 100); do curl -s -o /dev/null "http://127.0.0.1:$p/" && continue 2; sleep 0.1; done; echo "$NAME: nothing answers on $p; see _front.log and _desk.log" >&2; exit 1; done
echo "$NAME: open http://127.0.0.1:$2/both" >&2
