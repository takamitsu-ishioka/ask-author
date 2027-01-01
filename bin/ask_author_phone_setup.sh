#!/usr/bin/env bash
# 作者のスマホの画面（bin/phone/）と、封をした箱の中継（vital の vital_box.py）を、front と同じサーバーに置く。何度流してもよい。
# 中継が通すのは、<key_file> から決まる 2 つの箱だけ。知らない人は箱を作れない。鍵そのものはサーバーに送らない。
# 先に ask_author_server_setup.sh を流して、/etc/caddy/sites/ask.caddy が /etc/caddy/ask.d/ を読むようにしておく。
set -euo pipefail
NAME="$(basename "$0")"; DIR="$(cd "$(dirname "$0")" && pwd)"
usage() { { echo "$NAME: $1"; echo "usage: $NAME <ssh_host> <ssh_key> <key_file> <relay_program> <relay_port>"; echo "example: $NAME jibundev-ghost ~/.ssh/id_ed25519_jibundev_ghost _phone_key.json ../vital/server/vital_box.py 8789"; awk 'NR==1{next} /^#/{sub(/^# ?/, ""); print; next} {exit}' "$0"; } >&2; exit 1; }
[ "$#" -eq 5 ] || usage "Wrong number of arguments"
[ -r "$2" ] || usage "No ssh key: $2"; [ -r "$3" ] || usage "No key file: $3"; [ -r "$4" ] || usage "No relay program: $4"
[[ "$5" =~ ^[0-9]+$ ]] || usage "Not a port: $5"
read -r q a < <(python3 "$DIR/ask_author_phone_bridge.py" ids "$3")
SSH=(ssh -i "$2" -o ConnectTimeout=12 -o BatchMode=yes)
{ echo "== $NAME"; echo "   from: $DIR/phone/ and $4"; echo "   to:   $1:/srv/ask-author-phone/ (served at /desk/) and /opt/ask-author-phone/ (service ask-author-phone-box, 127.0.0.1:$5)"; echo "   boxes: $q $a"; } >&2
"${SSH[@]}" "$1" 'grep -q "import /etc/caddy/ask.d/" /etc/caddy/sites/ask.caddy' || { echo "$NAME: ask.caddy does not read /etc/caddy/ask.d/. Next: run ask_author_server_setup.sh first" >&2; exit 1; }
rsync -a --delete --chmod=D755,F644 -e "${SSH[*]}" --rsync-path="sudo rsync" --chown=root:root "$DIR/phone/" "$1:/srv/ask-author-phone/"
"${SSH[@]}" "$1" sudo mkdir -p /opt/ask-author-phone
rsync -a --chmod=F644 -e "${SSH[*]}" --rsync-path="sudo rsync" --chown=root:root "$4" "$1:/opt/ask-author-phone/box.py"
"${SSH[@]}" "$1" PORT="$5" Q="$q" A="$a" bash -s <<'R'
set -euo pipefail
sudo tee /etc/systemd/system/ask-author-phone-box.service >/dev/null <<U
[Unit]
Description=JibunDev ask-author: sealed boxes between the author's PC and phone (cannot read them)
After=network.target

[Service]
ExecStart=/usr/bin/python3 /opt/ask-author-phone/box.py /var/lib/ask-author-phone-box $PORT
DynamicUser=yes
StateDirectory=ask-author-phone-box
StateDirectoryMode=0700
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
NoNewPrivileges=yes
MemoryMax=60M
TasksMax=40
Restart=on-failure

[Install]
WantedBy=multi-user.target
U
sudo mkdir -p /etc/caddy/ask.d
sudo tee /etc/caddy/ask.d/phone.caddy >/dev/null <<C
@phone_box path /box/$Q /box/$A
handle @phone_box {
	request_body {
		max_size 256KB
	}
	reverse_proxy 127.0.0.1:$PORT
}
handle /box/* {
	respond 404
}
redir /desk /desk/
handle_path /desk/* {
	root * /srv/ask-author-phone
	header {
		Cache-Control no-cache
		Content-Security-Policy "default-src 'none'; script-src 'self'; style-src 'unsafe-inline'; connect-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'"
		Referrer-Policy no-referrer
		X-Content-Type-Options nosniff
	}
	file_server
}
C
sudo systemctl daemon-reload; sudo systemctl enable -q ask-author-phone-box; sudo systemctl restart ask-author-phone-box
sudo caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile 2>&1 | tail -1 >&2
sudo systemctl reload caddy; sleep 1; systemctl is-active ask-author-phone-box caddy >&2
R
echo "$NAME: done. Next: start ask_author_phone_bridge.sh on this PC, then run ask_author_phone_pair.sh in a terminal" >&2
