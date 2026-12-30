#!/usr/bin/env bash
# Stands in for the main ghost that reads talks: JSON on stdin and stdout as in main_ghost_review.sh. No AI. It finds a failure when the visitor says 違う and the lesson was not proposed before.
set -euo pipefail
python3 -c '
import json, sys
o = json.load(sys.stdin); bad = any("違う" in t["text"] for t in o["talk"] if t["who"] == "visitor") and not o["already"]
print(json.dumps({"found": True, "title": "料金", "what": "料金を聞かれ、違う答えをした。", "lesson": "料金は確かめて言う。", "quote": o["talk"][0]["who"], "question": "料金は？"} if bad else {"found": False}))'
