#!/usr/bin/env bash
# The main ghost, with the places of the author's PC. Called by the desk with: <taught_file>
set -euo pipefail
[ "$#" -eq 1 ] || { N="$(basename "$0")"; echo "$N: Wrong number of arguments"; echo "usage: $N <taught_file>"; echo "example: echo 'なぜ作ったのですか？' | $N ~/_taught/taught.jsonl"; } >&2
[ "$#" -eq 1 ] || exit 2
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
"$R/bin/main_ghost_draft.sh" "$R/_shelf.jsonl" ~/_dialogue_log ~/.claude/projects/-home-developer-projects-survival-strategy/memory ~/ghost/bin claude-opus-5-6 "$1"
