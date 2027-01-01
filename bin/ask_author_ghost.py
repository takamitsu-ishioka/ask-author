"""Tidy the Ghost's answer, and decide by words, not by AI, that it does not know. Called by ask_author_ghost.sh with: answer|draft"""
import re
import sys

s = sys.stdin.read()
answering = sys.argv[1] == "answer"
ask = answering and "[[ask_author]]" in s
text = re.sub(r"\n{3,}", "\n\n", re.sub(r"[ \t]*\[\[(?:ask_author|audience:\w+)\]\]", "", s)).strip()
# The Ghost sometimes says it does not know and then guesses, without the mark (seen 2026-12-30). Its own words give it away.
# "Not written" counts only in the first paragraph: further down it is a remark beside a good answer (seen 2027-01-01). "A guess" counts anywhere.
UNKNOWN = r"(?:資料|文書|記録)に(?:は|も)?[^。\n]{0,20}(?:ありません|いません|ない|見当たり|見つかり)|(?:書いて|載って)(?:は)?(?:ありません|いません)"
if answering and not ask and (re.search(UNKNOWN, text.split("\n\n")[0]) or re.search(r"推測です|推測になります", text)):
    text, ask = "資料には書いてありません。", True
kind = re.search(r"\[\[audience:(?:expert|general|unknown)\]\]", s) if answering else None
print(text + (f"\n{kind[0]}" if kind else "") + ("\n[[ask_author]]" if ask else ""))
