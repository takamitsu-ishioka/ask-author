#!/usr/bin/env bash
# Stands in for the main ghost: question on stdin, JSON on stdout as in main_ghost_draft.sh. No AI.
set -euo pipefail
sleep 2
case "$(cat)" in *なぜ*) echo '{"answer": "自分が欲しかったからです。", "sources": [{"title": "作り物の対話", "quote": "自分が欲しい", "public": false, "found": true}], "note": ""}' ;;
  *) echo '{"answer": "", "sources": [], "note": "記録にありません。"}' ;;
esac
