#!/usr/bin/env bash
# Stands in for the AI that writes the draft: question on stdin, draft on stdout (nothing: no draft). No AI.
set -euo pipefail
case "$(cat)" in *ライフレコーダー*) sleep 2; echo "自分がいつ、どこで、何をしていたかを、自動で残すためです。記録は自分のスマホと自宅の PC だけに残ります。" ;;
  *案なし*) ;;
  *) sleep 2; echo "（作り物の案です。本物では、Ghost が公開済みの資料から考えて書きます）" ;;
esac
