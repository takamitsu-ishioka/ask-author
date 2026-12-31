#!/usr/bin/env bash
# What the visitor sees: a question goes to <answer_command> (stdin to stdout;
# its arguments are <taught_file> and the id of the conversation; the file has what the author taught: question and answer, one JSON a line, the last one counts). When its answer ends with [[ask_author]],
# the author has to decide: the visitor waits while he is asked, or, when his page is not open, is told that he is busy.
# It cannot call the author's PC. ask_author_desk.sh comes with the token in <token_file> and gets the questions.
# One visitor can ask <each> questions a day, all together <all>. The author can take the limit off while his page is open.
# What the author answered is added to <record_file>, one JSON a line. Prototype: listens on 127.0.0.1 only.
# [queue_dir] (optional, for production): a local queue dir on this server (asked/ answered/). When set, an escalated
# question is also written to queue/asked/, and answers left in queue/answered/ by the remote desk are delivered.
set -euo pipefail
NAME="$(basename "${BASH_SOURCE[0]}")"; HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <port> <answer_command> <token_file> <record_file> <each> <all> <taught_file> [queue_dir]"; echo "example: $NAME 18801 tests/stub_answer.sh _token _answers.jsonl 10 30 _taught.jsonl"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "${BASH_SOURCE[0]}"; } >&2; exit 2; }
[ "$#" -eq 7 ] || [ "$#" -eq 8 ] || usage "Wrong number of arguments"
[[ "$1" =~ ^[0-9]+$ ]] || usage "Not a port: $1"
[ -x "$2" ] || usage "Not a program: $2"
[ -s "$3" ] || usage "No token in $3. Make one: (umask 077; openssl rand -hex 16 > $3)"
echo "$NAME: http://127.0.0.1:$1/ (visitor); answers: $2; record: $4" >&2
[[ "$5 $6" =~ ^[0-9]+\ [0-9]+$ ]] || usage "Not numbers: $5 $6"
exec python3 "$HERE/ask_author_front.py" "$1" "$(realpath "$2")" "$3" "$4" "$HERE/visitor.html" "$5" "$6" "$7" "${8:-}"
