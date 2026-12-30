#!/usr/bin/env bash
# The real public Ghost, for ask_author_front.sh and ask_author_desk.sh: question on stdin, answer on stdout. Costs money (Claude API).
# Calls <ghost_dir>/bin/ghost_public_answer.sh once, as it is. Beside <material_dir> it is given ghost_rules.md (when to ask the author)
# and what the author taught (<taught_file>). What the author has to decide ends with [[ask_author]].
# <mode>: answer, or draft (a draft for the author to change). Questions and answers are kept in <conversation_dir>; what each cost, in <usage_file>.
set -euo pipefail
NAME="$(basename "${BASH_SOURCE[0]}")"; HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
usage() { { echo "$NAME: $1"; echo "usage: $NAME answer|draft <ghost_dir> <persona_dir> <material_dir> <model> <conversation_dir> <usage_file> <taught_file> <conversation_id> <asker_name>"; echo "example: echo 'Ghost とは？' | $NAME answer ~/ghost ~/.ghost_constitution _material claude-sonnet-5-5 _conversations _usage.log _taught.jsonl ext-0123456789abcdef taro"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "${BASH_SOURCE[0]}"; } >&2; exit 2; }
[ "$#" -eq 10 ] || usage "Wrong number of arguments"
[[ "$1" =~ ^(answer|draft)$ ]] || usage "Not a mode: $1"
[ -x "$2/bin/ghost_public_answer.sh" ] || usage "No Ghost in $2"
[ -d "$4" ] || usage "No material: $4"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
cp -r "$4" "$T/m"; mkdir "$T/m/zz_author"; cp "$HERE/ghost_rules.md" "$T/m/zz_author/rules.md" # zz: after the rest
[ -e "$8" ] || : >>"$8"; "$HOME/ghost/bin/ghost_taught_print.sh" <"$8" >"$T/m/zz_author/taught.md" # the same text that the standard Ghost reads
{ [ "$1" = answer ] || printf '【答えの案】'; cat; } >"$T/q"
code=0; "$2/bin/ghost_public_answer.sh" "$3" "$T/m" "$5" "$6" "$9" "${10}" <"$T/q" >"$T/a" 2>"$T/e" || code=$?
{ printf '%s %s exit=%s ' "$(date '+%F %T')" "$1" "$code"; grep -o 'usage: .*' "$T/e" || echo "no usage"; grep -oE 'looked: .*|ended without a word.*|no answer .*|API error.*|cannot reach.*' "$T/e" | sed 's/^/  /' || true; } >>"$7"
[ "$code" = 0 ] || { cat "$T/e" >&2; exit "$code"; }
python3 "$HERE/ask_author_ghost.py" "$1" <"$T/a"
