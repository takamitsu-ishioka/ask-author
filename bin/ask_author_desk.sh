#!/usr/bin/env bash
# What the author sees. While this page is open in a browser, he can be asked; closed, visitors are told that he is busy.
# It gets the waiting questions from <front_url> every second. When the author asks for it,
# <draft_command> writes a draft (question on stdin, draft on stdout). Sends only what the author chose. There is no time limit for the author.
# On /teach he talks with the Ghost itself (<answer_command>, as in ask_author_front.sh) and corrects it; what he taught
# is added to <taught_file>. Everybody can hear it from the Ghost, so nothing private belongs there.
# <draft_command> must know public material only: a question can be a trap. Prototype: listens on 127.0.0.1 only.
set -euo pipefail
NAME="$(basename "${BASH_SOURCE[0]}")"; HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <port> <front_url> <token_file> <draft_command> <answer_command> <taught_file>"; echo "example: $NAME 18802 http://127.0.0.1:18801 _token tests/stub_draft.sh tests/stub_answer.sh _taught.jsonl"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "${BASH_SOURCE[0]}"; } >&2; exit 2; }
[ "$#" -eq 6 ] || usage "Wrong number of arguments"
[[ "$1" =~ ^[0-9]+$ ]] || usage "Not a port: $1"
[ -s "$3" ] || usage "No token in $3"
[ -x "$4" ] || usage "Not a program: $4"
[ -x "$5" ] || usage "Not a program: $5"
echo "$NAME: http://127.0.0.1:$1/ (author); front: $2; drafts: $4" >&2
exec python3 "$HERE/ask_author_desk.py" "$1" "$2" "$3" "$(realpath "$4")" "$HERE/author.html" "$(realpath "$5")" "$6"
