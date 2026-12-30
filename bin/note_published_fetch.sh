#!/usr/bin/env bash
# Get the published, free articles of one note account, as they are on note now, into <out_dir> (one JSON a file).
# Only what is not there yet is fetched, gently; what was taken back on note is removed. To get an edited article again, delete its file.
set -euo pipefail
NAME="$(basename "$0")"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <account> <out_dir>"; echo "example: $NAME kisaburo_y _note"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 1; }
[ "$#" -eq 2 ] || usage "Wrong number of arguments"
[[ "$1" =~ ^[A-Za-z0-9_]+$ ]] || usage "Not an account: $1"
mkdir -p "$2"; exec python3 "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/note_published_fetch.py" "$1" "$2"
