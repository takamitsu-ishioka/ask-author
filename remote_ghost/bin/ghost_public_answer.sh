#!/usr/bin/env bash
# Stands in for ghost_public_answer.sh of the ghost repository, with the same arguments, but lets the Ghost on the server answer.
# So the API key stays there only. The Ghost that answers is the one under trial (../server): it can look at the shelf that shelf_send.sh put beside <conversation_dir>. <persona_dir> and <conversation_dir> are places on the server, as <ssh_host>:<path>.
# <material_dir> is on this PC; it is sent each time and removed after the answer. The public Ghost's own material and records are not touched.
# What it was once fooled by (ghost_precedents.md) is the same paper that the public Ghost reads.
# The server is small: one question at a time (the others wait), and when memory runs out this one stops, not the public Ghost.
set -euo pipefail
NAME="$(basename "${BASH_SOURCE[0]}")"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <host:persona_dir> <material_dir> <model> <host:conversation_dir> <conversation_id> <asker_name>"; echo "example: echo 'Ghost とは？' | $NAME jibundev-ghost:/home/ghost/constitution _material claude-sonnet-5-5 jibundev-ghost:/home/ghost/ask_author_try/conversations ext-0123456789abcdef taro"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "${BASH_SOURCE[0]}"; } >&2; exit 2; }
[ "$#" -eq 6 ] || usage "Wrong number of arguments"
[ -d "$2" ] || usage "No material: $2"
[ "${1%%:*}" = "${4%%:*}" ] || usage "Two different hosts"
[[ "${1#*:}${4#*:}" =~ ^[A-Za-z0-9_/.-]+$ && "$3" =~ ^[a-z0-9.-]+$ && "$5" =~ ^ext-[0-9a-f]{16}$ ]] || usage "Unexpected characters in an argument"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT; cp -r "$2" "$T/m"; cp -r "$(dirname "${BASH_SOURCE[0]}")/../server" "$T/s"; cp "$HOME/ghost/bin/ghost_precedents.md" "$T/s/"; rm -rf "$T/s/__pycache__"; cat >"$T/q"; printf '%s' "$6" >"$T/name"
R='set -euo pipefail; umask 077; T="$(mktemp -d)"; trap "rm -rf \"$T\"" EXIT; tar -x -C "$T"; mkdir -p "$3"; echo 1000 >/proc/self/oom_score_adj; exec 9>"$3/lock"; flock 9; code=0; G="$HOME/ghost"; "$1/llint_bin/llint_cache_check.sh" "$1" >&2 || exit 4; python3 -I "$T/s/ghost_shelf_answer.py" "$G/bin/ghost_public_answer.py" "$1/CLAUDE.md" "$T/m" "$2" "$G/.env" "$G/_pylib" "$3" "$4" "$(cat "$T/name")" "$(dirname "$3")/shelf.jsonl" <"$T/q" || code=$?; exit "$code"'
tar -c -C "$T" m s q name | ssh -o ConnectTimeout=10 -o BatchMode=yes "${1%%:*}" "cd / && sudo -n -u ghost -H bash -c $(printf %q "$R") ask $(printf '%q ' "${1#*:}" "$3" "${4#*:}" "$5")"
