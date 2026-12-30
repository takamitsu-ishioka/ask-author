#!/usr/bin/env bash
# Put the shelf (shelf_build.sh) on the server, where the Ghost under trial looks. Sent only if it differs from what is there; replaced in one step.
set -euo pipefail
NAME="$(basename "$0")"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <shelf_file> <ssh_host:path>"; echo "example: $NAME _shelf.jsonl jibundev-ghost:/home/ghost/ask_author_try/shelf.jsonl"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 1; }
[ "$#" -eq 2 ] || usage "Wrong number of arguments"
[ -s "$1" ] || usage "No shelf: $1"; [[ "$2" =~ ^[A-Za-z0-9_.-]+:/[A-Za-z0-9_/.-]+$ ]] || usage "Not <host>:<path>: $2"
H="${2%%:*}"; P="${2#*:}"; S="$(sha256sum <"$1" | cut -d' ' -f1)"; far() { ssh -o ConnectTimeout=10 -o BatchMode=yes "$H" "cd / && sudo -n -u ghost -H bash -c $(printf %q "$1")"; }
echo "from $1 ($(wc -l <"$1") documents, $(stat -c %s "$1") bytes) to $2" >&2
if [ "$(far "[ -e $P ] && sha256sum <$P | cut -d' ' -f1")" = "$S" ]; then echo "the same is there already" >&2; exit 0; fi
gzip -c "$1" | far "umask 077; gzip -dc >$P.new && [ \"\$(sha256sum <$P.new | cut -d' ' -f1)\" = $S ] && mv $P.new $P"
echo "sent" >&2
