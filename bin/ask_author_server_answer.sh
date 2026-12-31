#!/usr/bin/env bash
# 本番の front が呼ぶ、この server ローカルの答え口（demo ghost）。front からは <taught_file> <conversation_id> <asker_name>、質問は stdin。
# ask_author_ghost.sh を、この server 上の本物の ~/ghost にローカルで通す（ssh 委譲しない＝Claude API の鍵はこの server にだけある）。
# server の道具・置き場は、隣の設定ファイル _server_answer.conf（gitignore、配備スクリプトが書く）から読む。既定値は持たない。
set -euo pipefail
NAME="$(basename "$0")"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <taught_file> <conversation_id> <asker_name>  （質問は stdin）"; echo "example: echo 'JibunDev とは？' | $NAME /home/ghost/ask_author/_taught.jsonl ext-0123456789abcdef taro"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 2; }
[ "$#" -eq 3 ] || usage "Wrong number of arguments"
DIR="$(cd "$(dirname "$0")" && pwd)"
CONF="$DIR/_server_answer.conf"
[ -f "$CONF" ] || usage "No config: $CONF（_server_answer.conf.template からコピーして書く。配備スクリプトが自動で書く）"
# shellcheck disable=SC1090
. "$CONF"   # GHOST_SH GHOST_DIR PERSONA_DIR MATERIAL_DIR MODEL CONV_DIR USAGE_FILE
for v in GHOST_SH GHOST_DIR PERSONA_DIR MATERIAL_DIR MODEL CONV_DIR USAGE_FILE; do [ -n "${!v:-}" ] || usage "config に $v がありません"; done
[ -x "$GHOST_SH" ] || usage "GHOST_SH が実行できません: $GHOST_SH"
exec "$GHOST_SH" answer "$GHOST_DIR" "$PERSONA_DIR" "$MATERIAL_DIR" "$MODEL" "$CONV_DIR" "$USAGE_FILE" "$1" "$2" "$3"
