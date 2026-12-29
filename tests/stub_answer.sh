#!/usr/bin/env bash
# Stands in for ghost_public_answer.sh: question on stdin, answer on stdout. No AI. What it does not know ends with [[ask_author]].
set -euo pipefail
case "$(cat)" in
  *料金*|*いくら*) echo "無料です。気が向いたら、ご寄付をお願いします。" ;;
  *) printf '資料には書いてありません。\n[[ask_author]]\n' ;;
esac
