#!/usr/bin/env bash
# ask-author の本番 front を公開サーバーに配備する。古い ghost とは別のサブドメインに並べる（古い ghost はそのまま残る）。
# https は Caddy が受け、127.0.0.1:<api_port> の front（ask_author_front.sh）へ渡す。front は systemd で動かす。
# demo ghost の答えは、この server の本物の ~/ghost にローカルで通す（Claude API の鍵は server にだけ残る）。
# escalation の待ち行列は /home/ghost/ask_author_try/queue。作者 PC の desk が ssh で pull/push する（公開側から PC へ押し込む口は作らない）。
# 先に ghost_server_setup.sh（conf.d 版）を流して /etc/caddy/sites/ghost.caddy を作っておくこと。古い ghost を落とさないため。
# <domain> の DNS が、この server を指している必要がある（CNAME → jibundev.ghost.starship.jp 等）。Caddy が TLS を自動取得する（解決後）。
set -euo pipefail
BASENAME="$(basename "$0")"; HERE="$(cd "$(dirname "$0")" && pwd)"
usage() { { echo "$BASENAME: $1"; echo "usage: $BASENAME <ssh_host> <ssh_key> <domain> <api_port> <model>"; echo "example: $BASENAME jibundev-ghost ~/.ssh/id_ed25519_jibundev_ghost ask.jibundev.starship.jp 8788 claude-sonnet-5-5"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 2; }
[ "$#" -eq 5 ] || usage "Wrong number of arguments"
host="$1"; key="$2"; domain="$3"; port="$4"; model="$5"
[ -r "$key" ] || usage "No ssh key: $key"
[[ "$domain" =~ ^[a-z0-9.-]+$ ]] || usage "Bad domain: $domain"
[[ "$port" =~ ^[0-9]+$ ]] || usage "Not a port: $port"
[[ "$model" =~ ^[a-z0-9.-]+$ ]] || usage "Bad model: $model"
SSH=(ssh -i "$key" -o ConnectTimeout=12 -o BatchMode=yes "$host")

# 1. 送るファイルを集める（足りなければ止まる）。鍵は送らない
STAGE="$(mktemp -d)"; trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/bin"
for f in ask_author_front.py ask_author_front.sh ask_author_ghost.sh ask_author_ghost.py ghost_rules.md ask_author_server_answer.sh visitor.html shared.css shared.js icon_visitor.png icon_author.png; do
  [ -e "$HERE/$f" ] || usage "送るファイルが無い: bin/$f"
  cp "$HERE/$f" "$STAGE/bin/$f"
done
sed "s#^MODEL=.*#MODEL=$model#" "$HERE/server_answer.conf.template" > "$STAGE/bin/_server_answer.conf"

# 入出力諸元（副作用のある配備。実行前に一か所で示す）
{ echo "== ask-author 本番配備 =="; echo "server     : $host"; echo "domain     : $domain  （DNS がこの server を指している要あり）"; echo "api_port   : 127.0.0.1:$port"; echo "model      : $model"; echo "置き場      : /home/ghost/ask_author （無ければ新規）"; echo "待ち行列    : /home/ghost/ask_author_try/queue"; echo "systemd    : ask-author-front.service"; echo "Caddy      : /etc/caddy/sites/ask.caddy （+ 本体を conf.d 化）"; } >&2

# 2. 送る
"${SSH[@]}" 'rm -rf ~/ask_author_in && mkdir -p ~/ask_author_in'
rsync -a -e "ssh -i $key -o ConnectTimeout=12 -o BatchMode=yes" "$STAGE/bin/" "$host:ask_author_in/bin/"

# 3. 据える（ghost として置き、Caddy と systemd を設定し、.env があれば起動）
"${SSH[@]}" DOMAIN="$domain" PORT="$port" bash -s <<'E'
set -euo pipefail
G=/home/ghost; A=$G/ask_author
# 古い ghost を落とさないための安全装置。ghost 側が conf.d 化済み（sites/ghost.caddy あり）でなければ止まる
if [ ! -f /etc/caddy/sites/ghost.caddy ]; then
  echo "中止: /etc/caddy/sites/ghost.caddy がありません。先に ghost_server_setup.sh（conf.d 版）を流してください。古い ghost を落とさないためです。" >&2
  exit 1
fi
sudo install -d -o ghost -g ghost -m 755 $A $A/bin
sudo rsync -a ~/ask_author_in/bin/ $A/bin/
sudo chown -R ghost:ghost $A
# グロブは root の find で展開する（/home/ghost は 700 で、ssh ユーザーのシェルからは覗けない）
sudo find $A/bin -name '*.sh' -exec chmod +x {} +
sudo find $A/bin -name '*.py' -exec chmod -x {} +
rm -rf ~/ask_author_in
# トークン・教えた記録・使用ログ・やり取りの記録（無ければ作る。冪等）
sudo -u ghost bash -c "umask 077; [ -s $A/_token ] || openssl rand -hex 16 > $A/_token; for f in _taught.jsonl _usage.log _answers.jsonl; do [ -e $A/\$f ] || : > $A/\$f; done"
# 待ち行列（既存のはず。無ければ作る）
sudo -u ghost bash -c "umask 077; mkdir -p $G/ask_author_try/queue/asked $G/ask_author_try/queue/answered $G/ask_author_try/queue/delivered"

# Caddy: 自分の site ファイルを置く。本体は conf.d（ghost 側と同じ内容。どちらが後に流れても同じ）。ghost.caddy は触らない
sudo mkdir -p /etc/caddy/sites /etc/caddy/ask.d  # ask.d: 作者のスマホの画面（ask_author_phone_setup.sh が置く。無くてもよい）
printf '{\n\tlog default {\n\t\texclude http.log.error http.log.access\n\t}\n\tservers {\n\t\ttimeouts {\n\t\t\tread_header 10s\n\t\t\tread_body 10s\n\t\t}\n\t}\n}\n\nimport /etc/caddy/sites/*.caddy\n' | sudo tee /etc/caddy/Caddyfile >/dev/null
printf '%s {\n\t@front not path /box/* /desk /desk/*\n\trequest_body @front {\n\t\tmax_size 16KB\n\t}\n\timport /etc/caddy/ask.d/*.caddy\n\treverse_proxy @front 127.0.0.1:%s\n}\n' "$DOMAIN" "$PORT" | sudo tee /etc/caddy/sites/ask.caddy >/dev/null
sudo caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile 2>&1 | tail -1 >&2
sudo systemctl reload-or-restart caddy

sudo tee /etc/systemd/system/ask-author-front.service >/dev/null <<U
[Unit]
Description=JibunDev ask-author front (visitor side; the demo ghost answers, and escalates to the author via the queue)
After=network-online.target
ConditionPathExists=$G/ghost/.env

[Service]
User=ghost
WorkingDirectory=$A
ExecStart=$A/bin/ask_author_front.sh $PORT $A/bin/ask_author_server_answer.sh $A/_token $A/_answers.jsonl 10 30 $A/_taught.jsonl $G/ask_author_try/queue
Restart=on-failure
RestartSec=10
NoNewPrivileges=true
ProtectSystem=strict
ReadWritePaths=$A $G/ask_author_try
PrivateTmp=true
TasksMax=100
# メモリーが足りないときは、答えている 1 件だけが止まる
OOMPolicy=continue

[Install]
WantedBy=multi-user.target
U
sudo systemctl daemon-reload
sudo systemctl enable -q ask-author-front
if sudo test -r $G/ghost/.env; then
  sudo systemctl restart ask-author-front
  echo "ask-author-front: restarted" >&2
else
  echo "ask-author-front: not started (no $G/ghost/.env)" >&2
fi
E
echo "次にすること: DNS が $domain → この server に解決したら、https://$domain/ を開いて確かめてください。作者側は ask_author_queue_desk.sh を起動して pull/push します。" >&2
