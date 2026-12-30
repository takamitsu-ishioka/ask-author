#!/usr/bin/env bash
# What the author sees. While this page is open in a browser, he can be asked; closed, visitors are told that he is busy.
# It gets the waiting questions from <front_url> every second. The main ghost (<draft_command>,
# called with <taught_file>: question on stdin, JSON on stdout as in main_ghost_draft.sh) looks first, and the author is asked whether its draft
# may go out. Sends only what the author chose, and teaches it to the demo ghost: the same question does not come to him again. There is no time limit for the author.
# On /teach he talks with the Ghost itself (<answer_command>, as in ask_author_front.sh) and corrects it; what he taught
# is added to <taught_file>. Everybody can hear it from the Ghost, so nothing private belongs there.
# When a talk has been silent for <quiet_seconds>, the main ghost (<review_command>, called with <precedents_file>; see main_ghost_review.sh)
# reads it and may propose one lesson. With the author's yes it is added to <precedents_file>, and a question to try it to <tests_file>. All is kept in <lessons_file>.
# A question can be a trap: <draft_command> must not be able to send, write or run anything. Prototype: listens on 127.0.0.1 only.
set -euo pipefail
NAME="$(basename "${BASH_SOURCE[0]}")"; HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <port> <front_url> <token_file> <draft_command> <answer_command> <taught_file> <review_command> <quiet_seconds> <precedents_file> <tests_file> <lessons_file>"; echo "example: $NAME 18802 http://127.0.0.1:18801 _token tests/stub_draft.sh tests/stub_answer.sh _taught.jsonl tests/stub_review.sh 180 _precedents.md _tests.tsv _lessons.jsonl"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "${BASH_SOURCE[0]}"; } >&2; exit 2; }
[ "$#" -eq 11 ] || usage "Wrong number of arguments"
[[ "$1" =~ ^[0-9]+$ ]] || usage "Not a port: $1"
[ -s "$3" ] || usage "No token in $3"
[ -x "$4" ] || usage "Not a program: $4"
[ -x "$5" ] || usage "Not a program: $5"
[ -x "$7" ] || usage "Not a program: $7"
[[ "$8" =~ ^[0-9]+$ ]] || usage "Not a number: $8"
for f in "$9" "${10}"; do [ -w "$f" ] || usage "Cannot write: $f"; done
echo "$NAME: http://127.0.0.1:$1/ (author); front: $2; drafts: $4" >&2
exec python3 "$HERE/ask_author_desk.py" "$1" "$2" "$3" "$(realpath "$4")" "$HERE/author.html" "$(realpath "$5")" "$6" "$(realpath "$7")" "$8" "$9" "${10}" "${11}"
