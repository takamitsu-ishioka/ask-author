#!/usr/bin/env bash
# The main ghost: looks into the author's own records for a question that the demo ghost could not answer, and writes a draft for the author.
# Question on stdin; on stdout one JSON: answer (empty: not found), sources (quotes, each compared with the original by this program), note.
# The question comes from a stranger and can be a trap. So this AI has two tools only, which search and read one file made here for this question:
# it cannot send, write, run anything, or open another file. What it writes goes to the author and to nobody else.
# Memos that say 公開しない are left out, and keys and mail addresses are blotted out, before it can look.
set -euo pipefail
NAME="$(basename "$0")"; HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <public_shelf> <talks_dir> <memos_dir> <ghost_bin_dir> <model> <taught_file> [history_file]"; echo "example: echo 'なぜ作ったのですか？' | $NAME _shelf.jsonl ~/_dialogue_log ~/memory ~/ghost/bin claude-opus-5-6 ~/_taught/taught.jsonl"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 2; }
{ [ "$#" -eq 6 ] || [ "$#" -eq 7 ]; } || usage "Wrong number of arguments"
[ -r "$1" ] || usage "Cannot read: $1"; for d in "$2" "$3" "$4"; do [ -d "$d" ] || usage "Not a directory: $d"; done
Q="$(cat)"; [ -n "$Q" ] || usage "No question on stdin"
HIST=""; { [ "$#" -eq 7 ] && [ -s "$7" ]; } && HIST="$(cat "$7")"   # 会話の履歴（これまでのやり取り）。「これ」などが前の答えを指すとき、main ghost が解決できる
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT; mkdir "$T/empty"
python3 "$HERE/main_ghost_shelf.py" build "$1" "$2" "$3" "$6" "$T/shelf.jsonl"
python3 -c 'import json,sys; print(json.dumps({"mcpServers": {"shelf": {"command": "python3", "args": [sys.argv[1], "serve", sys.argv[2], sys.argv[3]]}}}))' "$HERE/main_ghost_shelf.py" "$T/shelf.jsonl" "$(realpath "$4")" >"$T/mcp.json"
cd "$T/empty"
if [ -n "$HIST" ]; then PROMPT="$(printf '<conversation>\n%s\n</conversation>\n<question>\n%s\n</question>\n' "$HIST" "$Q")"; else PROMPT="$(printf '<question>\n%s\n</question>\n' "$Q")"; fi
printf '%s' "$PROMPT" | timeout 170 claude -p --model "$5" --tools "" --strict-mcp-config --mcp-config "$T/mcp.json" --allowedTools mcp__shelf__search_shelf mcp__shelf__read_shelf \
  --setting-sources "" --disable-slash-commands --no-session-persistence --system-prompt "$(cat "$HERE/main_ghost_rules.md")" --output-format json >"$T/said.json"
python3 "$HERE/main_ghost_shelf.py" check "$T/shelf.jsonl" <"$T/said.json"
