#!/usr/bin/env bash
# The real Ghost with the places of the author's PC (answer). Called by the front and the desk with: <taught_file> <conversation_id>
set -euo pipefail
[ "$#" -eq 2 ] || { N="$(basename "$0")"; echo "$N: Wrong number of arguments"; echo "usage: $N <taught_file> <conversation_id>"; echo "example: echo 'Ghost とは？' | $N _taught.jsonl ext-0123456789abcdef"; } >&2
[ "$#" -eq 2 ] || exit 2
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"; mkdir -p "$R/_conversations"
"$R/bin/ask_author_ghost.sh" answer "$HOME/ghost" "$HOME/.ghost_constitution" "$R/_material" claude-sonnet-5-5 "$R/_conversations" "$R/_usage.log" "$1" "$2"
