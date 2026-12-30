#!/usr/bin/env bash
# The main ghost as the reader of talks, with its model. Called by the desk with: <precedents_file>
set -euo pipefail
[ "$#" -eq 1 ] || { N="$(basename "$0")"; { echo "$N: Wrong number of arguments"; echo "usage: $N <precedents_file>"; echo "example: $N ~/ghost/bin/ghost_precedents.md < talk.json"; } >&2; exit 2; }
"$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/main_ghost_review.sh" "$1" claude-opus-5-6
