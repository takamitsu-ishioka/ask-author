#!/usr/bin/env bash
# Try both sides together on this PC, without AI and without the internet. Takes no arguments.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."; T="$(mktemp -d)"; P=(); trap 'kill "${P[@]}" 2>/dev/null || true; rm -rf "$T"' EXIT
port() { python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])'; }
F=$(port); D=$(port); (umask 077; openssl rand -hex 16 >"$T/token")
bin/ask_author_front.sh "$F" tests/stub_answer.sh "$T/token" "$T/rec" 10 30 2>/dev/null & P+=($!); bin/ask_author_desk.sh "$D" "http://127.0.0.1:$F" "$T/token" tests/stub_draft.sh 2>/dev/null & P+=($!); sleep 1.5
is() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "NG   $1: $2, expected $3"; exit 1; fi; }
J=(-H 'Content-Type: application/json'); get() { python3 -c 'import json,sys; o=json.load(sys.stdin); print(eval(sys.argv[1]))' "$1"; }
ask() { curl -s "${J[@]}" -d "{\"question\":\"$1\"}" "http://127.0.0.1:$F/ask" | get 'o["id"]'; }; see() { curl -s "http://127.0.0.1:$F/wait/$1" | get 'o["state"]+" "+o["answer"]'; }
desk() { curl -s -o /dev/null -w '%{http_code}' "${J[@]}" -d "$2" "http://127.0.0.1:$D/$1"; }; state() { curl -s "http://127.0.0.1:$D/state" | get "$1"; }
is "known: the Ghost answers" "$(see "$(ask 料金は)")" "ghost 無料です。気が向いたら、ご寄付をお願いします。"
is "no interview: nobody is asked" "$(see "$(ask 好きな酒は)")" "ghost 資料には書いてありません。"
is "the interview begins" "$(desk interview '{"on":true}')" 200
is "known: still the Ghost" "$(see "$(ask 料金は)" | cut -d' ' -f1)" ghost
A=$(ask "なぜライフレコーダーを作ったのですか"); B=$(ask "好きな酒は"); sleep 2.5
is "unknown: the visitor waits" "$(see "$A")" "asking "
is "the author sees both; nobody thinks before he asks" "$(state '[len(o["waiting"]), [w["asked"] for w in o["waiting"]]]')" "[2, [False, False]]"
is "he asks for a draft: it is being written" "$(desk draft "{\"id\":\"$A\"}") $(state 'o["waiting"][0]["draft"]')" "200 None"; sleep 2.5
is "the draft is there, for him only" "$(state '[o["waiting"][0]["draft"][:4], o["waiting"][1]["asked"]]') $(see "$A")" "['自分がい', False] asking "
is "a draft for an unknown question is refused" "$(desk draft '{"id":"x"}')" 409
is "the author sends his own words" "$(desk answer "{\"id\":\"$A\",\"text\":\"欲しかったから\",\"how\":\"own\"}") $(see "$A")" "200 author 欲しかったから"
is "a second answer is refused" "$(desk answer "{\"id\":\"$A\",\"text\":\"別の答え\"}") $(see "$A")" "409 author 欲しかったから"
is "the author does not answer" "$(desk answer "{\"id\":\"$B\",\"text\":\"\"}") $(see "$B" | cut -d' ' -f1)" "200 declined"
is "a visitor cannot see the questions, begin an interview, or answer" "$(for p in waiting; do curl -s -o /dev/null -w '%{http_code} ' "http://127.0.0.1:$F/home/$p"; done; for p in interview answer; do curl -s -o /dev/null -w '%{http_code} ' "${J[@]}" -H 'X-Home-Token: x' -d '{"on":true}' "http://127.0.0.1:$F/home/$p"; done)" "403 403 403 "
is "another site cannot use the author's page" "$(curl -s -o /dev/null -w '%{http_code} ' -d '{"on":true}' "http://127.0.0.1:$D/interview"; curl -s -o /dev/null -w '%{http_code}' -H 'Host: evil.example' "http://127.0.0.1:$D/state")" "400 403"
is "he sees all that was said, also what the Ghost answered" "$(state '[[t["state"], t["question"][:3]] for t in o["talk"]]')" "[['ghost', '料金は'], ['author', 'なぜラ'], ['declined', '好きな']]"
C=$(ask "好きな酒は"); is "the interview ends: nobody is left waiting" "$(desk interview '{"on":false}') $(see "$C" | cut -d' ' -f1)" "200 closed"
is "no interview: the limit stays" "$(desk limit '{"free":true}')" 409
code() { curl -s -o /dev/null -w '%{http_code}' "${J[@]}" -d '{"question":"料金は"}' "http://127.0.0.1:$F/ask"; }; desk interview '{"on":true}' >/dev/null
is "ten questions a day, then no more" "$(for i in 1 2 3 4 5; do code; echo -n ' '; done)" "200 200 200 200 429 "; sleep 1.2
is "the author sees that the visitor is stopped" "$(state '[o["limit"]["stopped"], o["limit"]["used"]]')" "[True, 10]"
is "he takes the limit off" "$(desk limit '{"free":true}') $(code) $(code) $(state '[o["limit"]["free"], o["limit"]["stopped"], o["limit"]["used"]]')" "200 200 200 [True, False, 10]"
is "the interview ends: the limit is back" "$(desk interview '{"on":false}') $(code)" "200 429"
is "a visitor cannot take it off" "$(curl -s -o /dev/null -w '%{http_code}' "${J[@]}" -d '{"free":true}' "http://127.0.0.1:$F/home/limit")" 403
is "only what the author decided is recorded" "$(get 'o["op"]' < <(head -1 "$T/rec")) $(wc -l <"$T/rec")" "author 2"
kill "${P[0]}"; sleep 2.5; is "the front is gone: the author is told" "$(state 'o["trouble"][:7]')" "質問の置き場に"
echo "all ok"
