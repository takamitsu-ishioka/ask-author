"""Not to be called by itself; see ask_author_ghost.sh."""
import re, sys

s = sys.stdin.read(); ask = "[[ask_author]]" in s and sys.argv[1] == "answer"
print(re.sub(r"\n{3,}", "\n\n", re.sub(r"[ \t]*\[\[(?:ask_author|audience:\w+)\]\]", "", s)).strip() + ("\n[[ask_author]]" if ask else ""))
