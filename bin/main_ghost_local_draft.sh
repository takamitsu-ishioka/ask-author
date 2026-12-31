#!/usr/bin/env bash
# The main ghost, with the places of the author's PC. Called by the desk with: <taught_file>
# The author's own paths are not in git. Copy bin/main_ghost_local.template to _main_ghost_local and edit it.
set -euo pipefail
N="$(basename "$0")"
{ [ "$#" -eq 1 ] || [ "$#" -eq 2 ]; } || { echo "$N: Wrong number of arguments"; echo "usage: $N <taught_file> [history_file]"; echo "example: echo 'なぜ作ったのですか？' | $N ~/_taught/taught.jsonl"; exit 2; } >&2
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
C="$R/_main_ghost_local"
[ -r "$C" ] || { echo "$N: No config: $C"; echo "Copy $R/bin/main_ghost_local.template to $C and edit it (the author's PC paths)."; exit 2; } >&2
# _main_ghost_local sets: TALKS_DIR MEMOS_DIR GHOST_BIN_DIR MODEL
# shellcheck source=/dev/null
. "$C"
"$R/bin/main_ghost_draft.sh" "$R/_shelf.jsonl" "$TALKS_DIR" "$MEMOS_DIR" "$GHOST_BIN_DIR" "$MODEL" "$1" ${2:+"$2"}
