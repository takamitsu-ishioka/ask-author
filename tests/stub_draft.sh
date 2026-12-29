#!/usr/bin/env bash
# Stands in for the AI that writes the draft: question on stdin, draft on stdout (nothing: no draft). No AI.
set -euo pipefail
case "$(cat)" in *ライフレコーダー*) echo "自分がいつ、どこで、何をしていたかを、自動で残すためです。記録は自分のスマホと自宅の PC だけに残ります。" ;; esac
