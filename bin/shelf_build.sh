#!/usr/bin/env bash
# Put what is already public on one shelf for the Ghost, one document a line (JSON): the note articles in <note_dir>
# (note_published_fetch.sh) and what is pushed to the public repositories in <list_tsv>. Drafts and private repositories cannot get in.
# Email addresses are blotted out. Nothing is written if one remains, or if a repository is not public.
set -euo pipefail
NAME="$(basename "$0")"; HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <list_tsv> <note_dir> <shelf_file>"; echo "example: $NAME bin/shelf_list.tsv _note _shelf.jsonl"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 1; }
[ "$#" -eq 3 ] || usage "Wrong number of arguments"
[ -r "$1" ] || usage "Cannot read: $1"; [ -d "$2" ] || usage "Not a directory: $2"
exec python3 "$HERE/shelf_build.py" "$@"
