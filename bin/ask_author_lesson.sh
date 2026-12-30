#!/usr/bin/env bash
# From a chat (without the author's page): shows the lessons that wait for the author, or sends what he decided. The caller must have his yes.
# With yes, his own wording of the lesson can come on stdin; empty: as proposed.
set -euo pipefail
NAME="$(basename "$0")"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <desk_url> list"; echo "       $NAME <desk_url> <id> yes|no"; echo "example: $NAME http://127.0.0.1:18802 list"; echo "         $NAME http://127.0.0.1:18802 0123456789abcdef yes </dev/null"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 2; }
if [ "$#" -eq 2 ] && [ "$2" = list ]; then curl -sf "$1/lessons" | python3 -c 'import json,sys; print(json.dumps(json.load(sys.stdin), ensure_ascii=False, indent=1))'; exit; fi
[ "$#" -eq 3 ] || usage "Wrong number of arguments"
[[ "$2" =~ ^[0-9a-f]{16}$ ]] || usage "Not an id: $2"
[[ "$3" =~ ^(yes|no)$ ]] || usage "Neither yes nor no: $3"
python3 -c 'import json,sys; print(json.dumps({"id": sys.argv[1], "yes": sys.argv[2] == "yes", "lesson": sys.stdin.read().strip()}))' "$2" "$3" | curl -sf -H 'Content-Type: application/json' --data-binary @- "$1/lesson"; echo
