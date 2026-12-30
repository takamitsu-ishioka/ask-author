#!/usr/bin/env bash
# The main ghost reads a talk of the demo ghost after it is over, and writes at most one lesson for the author to decide.
# On stdin one JSON: talk (list of time, who, text), already (lessons proposed before). On stdout one JSON: found, and when true title, what, lesson, quote, question.
# A stranger wrote half of the talk and it can be a trap: this AI has no tools at all, and it is not given the author's records,
# because a lesson becomes public. A quote that is not in an answer of the Ghost makes the proposal void: this program compares, not the AI.
set -euo pipefail
NAME="$(basename "$0")"; HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <precedents_file> <model>"; echo "example: $NAME ~/ghost/bin/ghost_precedents.md claude-opus-5-6 < talk.json"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 2; }
[ "$#" -eq 2 ] || usage "Wrong number of arguments"
[ -r "$1" ] || usage "Cannot read: $1"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT; mkdir "$T/empty"; cat >"$T/in.json"
python3 "$HERE/main_ghost_lesson.py" ask "$1" "$T/in.json" >"$T/ask"
cd "$T/empty"
timeout 170 claude -p --model "$2" --tools "" --strict-mcp-config --setting-sources "" --disable-slash-commands --no-session-persistence \
  --system-prompt "$(cat "$HERE/main_ghost_review_rules.md")" --output-format json <"$T/ask" >"$T/said.json"
python3 "$HERE/main_ghost_lesson.py" check "$T/in.json" <"$T/said.json"
