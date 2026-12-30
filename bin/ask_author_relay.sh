#!/usr/bin/env bash
# From a chat (without the two pages): asks the Ghost one question (stdin), and shows its answer, or the draft of the main ghost for the author to decide.
# What the author decided is sent with the <id> shown before, his words on stdin; empty: he does not answer. The caller must have his yes.
# <talk>: 16 digits (0-9a-f); the same one goes on with the same talk. While a question waits, call this again within 90 seconds,
# or keep the author's page open: without him, visitors are told that he is busy.
set -euo pipefail
NAME="$(basename "${BASH_SOURCE[0]}")"; HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <front_url> <desk_url> <talk> ask|<id>"; echo "example: echo 'こんばんは' | $NAME http://127.0.0.1:18801 http://127.0.0.1:18802 0123456789abcdef ask"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "${BASH_SOURCE[0]}"; } >&2; exit 2; }
[ "$#" -eq 4 ] || usage "Wrong number of arguments"
[[ "$3" =~ ^[0-9a-f]{16}$ ]] || usage "Not a talk: $3"
[[ "$4" =~ ^(ask|[0-9a-f]{32})$ ]] || usage "Neither ask nor an id: $4"
exec python3 "$HERE/ask_author_relay.py" "$@"
