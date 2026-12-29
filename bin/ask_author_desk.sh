#!/usr/bin/env bash
# What the author sees: gets the waiting questions from <front_url> every second. When the author asks for it,
# <draft_command> writes a draft (question on stdin, draft on stdout). Sends only what the author chose. There is no time limit for the author.
# <draft_command> must know public material only: a question can be a trap. Prototype: listens on 127.0.0.1 only.
set -euo pipefail
NAME="$(basename "${BASH_SOURCE[0]}")"; HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <port> <front_url> <token_file> <draft_command>"; echo "example: $NAME 18802 http://127.0.0.1:18801 _token tests/stub_draft.sh"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "${BASH_SOURCE[0]}"; } >&2; exit 2; }
[ "$#" -eq 4 ] || usage "Wrong number of arguments"
[[ "$1" =~ ^[0-9]+$ ]] || usage "Not a port: $1"
[ -s "$3" ] || usage "No token in $3"
[ -x "$4" ] || usage "Not a program: $4"
echo "$NAME: http://127.0.0.1:$1/ (author); front: $2; drafts: $4" >&2
exec python3 "$HERE/ask_author_desk.py" "$1" "$2" "$3" "$(realpath "$4")" "$HERE/author.html"
