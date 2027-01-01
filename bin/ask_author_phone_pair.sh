#!/usr/bin/env bash
# スマホに鍵を渡す QR コードを、この端末に出す。スマホのカメラで読み取ると、作者の机が開く。
# QR コードを読んだ人は、質問と下書きを読め、作者として答えられる。人に見せない。画像にして残さない。AI との会話の中で実行しない。
set -euo pipefail
NAME="$(basename "$0")"; DIR="$(cd "$(dirname "$0")" && pwd)"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <key_file>"; echo "example: $NAME _phone_key.json"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 1; }
[ "$#" -eq 1 ] || usage "Wrong number of arguments"
[ -r "$1" ] || usage "No key file: $1"
[ -t 1 ] || usage "端末で実行してください（鍵をファイルや会話に残さないため）"
node -e '
const o = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")), m = require(process.argv[2]).matrix(o.server + "/desk/#" + o.key), n = m.length, q = 3, at = (y, x) => !!(m[y] && m[y][x]);
for (let y = -q; y < n + q; y += 2) { let s = ""; for (let x = -q; x < n + q; x++) s += at(y, x) ? (at(y + 1, x) ? " " : "▄") : at(y + 1, x) ? "▀" : "█"; console.log("\x1b[97;40m" + s + "\x1b[0m"); }' "$1" "$DIR/phone_qr.js"
echo "次にすること: スマホのカメラで、この QR コードを読み取ってください。読み取ったら、clear と打って消してください。" >&2
