#!/usr/bin/env bash
# The real Ghost on the server, with the places of the author's PC (answer). Called by the front and the desk with: <taught_file> <conversation_id> <asker_name>
set -euo pipefail
[ "$#" -eq 3 ] || { N="$(basename "$0")"; echo "$N: Wrong number of arguments"; echo "usage: $N <taught_file> <conversation_id> <asker_name>"; echo "example: echo 'Ghost とは？' | $N _taught.jsonl ext-0123456789abcdef taro"; } >&2
[ "$#" -eq 3 ] || exit 2
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
"$R/bin/ask_author_ghost.sh" answer "$R/remote_ghost" jibundev-ghost:/home/ghost/constitution "$R/_base" claude-sonnet-5-5 jibundev-ghost:/home/ghost/ask_author_try/conversations "$R/_usage.log" "$1" "$2" "$3"
