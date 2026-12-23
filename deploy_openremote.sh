#!/usr/bin/env bash
# OpenRemote v0.3.3 单机部署脚本（二进制 + Caddy，无 Docker）
# 支持两种模式：
#   TLS_MODE=domain : PUBLIC_DOMAIN 填域名，Caddy 自动签发 Let's Encrypt 证书（推荐）
#   TLS_MODE=ip     : PUBLIC_DOMAIN 填公网 IP，生成本地 CA + IP SAN 证书，客户端需导入 ca.crt
# 用法：把 bundle/、deploy_openremote.sh、openremote.env 上传到 ECS 的 /root/openremote-bundle/
#   bash /root/openremote-bundle/deploy_openremote.sh
set -euo pipefail

BUNDLE=/root/openremote-bundle
OPT=/opt/openremote
ETC=/etc/openremote

if [ "$(id -u)" -ne 0 ]; then echo "请以 root 执行"; exit 1; fi
[ -d "$BUNDLE/bundle" ] && SRC="$BUNDLE/bundle" || SRC="$BUNDLE"
[ -f "$BUNDLE/openremote.env" ] || { echo "缺少 $BUNDLE/openremote.env（参考 openremote.env.example 填写）"; exit 1; }
# shellcheck disable=SC1091
set -a; . "$BUNDLE/openremote.env"; set +a

PUBLIC_DOMAIN="${PUBLIC_DOMAIN:-}"
TURN_PUBLIC_IP="${TURN_PUBLIC_IP:-}"
TLS_MODE="${TLS_MODE:-domain}"
: "${PUBLIC_DOMAIN:?未设置 PUBLIC_DOMAIN}"
: "${TURN_PUBLIC_IP:?未设置 TURN_PUBLIC_IP}"
: "${OPENREMOTE_SMTP_HOST:?未设置 OPENREMOTE_SMTP_HOST}"
: "${OPENREMOTE_ADMIN_EMAILS:?未设置 OPENREMOTE_ADMIN_EMAILS}"
TURN_DOMAIN="${TURN_DOMAIN:-$TURN_PUBLIC_IP}"   # TURN 可直接用公网 IP

mkdir -p "$OPT/web" "$ETC" /var/lib/openremote/accounts
install -m 755 "$SRC/open-remote" "$OPT/open-remote"
install -m 755 "$SRC/caddy" "$OPT/caddy"
cp -a "$SRC/web/." "$OPT/web/"

# 生成或沿用两个密钥，重建受限配置文件（同时兼容 bash source 与 systemd EnvironmentFile）
old_host_key="$(. "$ETC/config.env" 2>/dev/null || true; printf '%s' "${OPENREMOTE_HOST_KEY:-}")"
old_turn_secret="$(. "$ETC/config.env" 2>/dev/null || true; printf '%s' "${OPENREMOTE_TURN_SECRET:-}")"
HOST_KEY_VALUE="${old_host_key:-$("$OPT/open-remote" generate-secret)}"
TURN_SECRET_VALUE="${old_turn_secret:-$("$OPT/open-remote" generate-secret)}"
env_set() {
    local k="$1" v="$2"
    v="${v//\\/\\\\}"; v="${v//\"/\\\"}"; v="${v//\$/\\\$}"; v="${v//\`/\\\`}"
    printf '%s="%s"\n' "$k" "$v" >> "$ETC/config.env"
}
: > "$ETC/config.env"
env_set OPENREMOTE_HOST_KEY "$HOST_KEY_VALUE"
env_set OPENREMOTE_TURN_SECRET "$TURN_SECRET_VALUE"
for k in PUBLIC_DOMAIN TURN_DOMAIN TURN_PUBLIC_IP TLS_MODE RELAY_VIDEO_KBPS \
         OPENREMOTE_SMTP_HOST OPENREMOTE_SMTP_PORT OPENREMOTE_SMTP_USER \
         OPENREMOTE_SMTP_PASS OPENREMOTE_SMTP_FROM OPENREMOTE_SMTP_TLS \
         OPENREMOTE_ADMIN_EMAILS; do
    env_set "$k" "${!k-}"
done
chmod 600 "$ETC/config.env"

if [ "$TLS_MODE" = "ip" ]; then
    # 自签名 CA + 带 IP SAN 的服务端证书（无需域名；每台客户端需导入 ca.crt）
    mkdir -p "$ETC/tls"
    if [ ! -f "$ETC/tls/ca.crt" ] || [ ! -f "$ETC/tls/server.crt" ]; then
        cat > "$ETC/tls/ca.cnf" <<'EOF'
[req]
distinguished_name=dn
x509_extensions=v3_ca
prompt=no
[dn]
CN=OpenRemote Local CA
[v3_ca]
basicConstraints=critical,CA:TRUE
keyUsage=critical,keyCertSign,cRLSign
EOF
        openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
          -keyout "$ETC/tls/ca.key" -out "$ETC/tls/ca.crt" \
          -config "$ETC/tls/ca.cnf" -subj "/CN=OpenRemote Local CA" >/dev/null 2>&1
        openssl req -newkey rsa:2048 -nodes -keyout "$ETC/tls/server.key" \
          -out "$ETC/tls/server.csr" -subj "/CN=${PUBLIC_DOMAIN}" >/dev/null 2>&1
        cat > "$ETC/tls/server.ext" <<EOF
subjectAltName=IP:${PUBLIC_DOMAIN}
basicConstraints=CA:FALSE
keyUsage=digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
EOF
        openssl x509 -req -in "$ETC/tls/server.csr" -CA "$ETC/tls/ca.crt" \
          -CAkey "$ETC/tls/ca.key" -CAcreateserial -days 3650 \
          -out "$ETC/tls/server.crt" -extfile "$ETC/tls/server.ext" >/dev/null 2>&1
        chmod 600 "$ETC/tls/ca.key" "$ETC/tls/server.key"
    fi
    # IP 访问无 SNI，站点块用 :443 否则 Caddy 按 SNI 匹配不到证书
    cat > "$OPT/Caddyfile" <<EOF
:443 {
    tls ${ETC}/tls/server.crt ${ETC}/tls/server.key
    encode zstd gzip
    reverse_proxy 127.0.0.1:8080 {
        header_up X-Real-IP {remote_host}
    }
}
EOF
else
    cat > "$OPT/Caddyfile" <<EOF
${PUBLIC_DOMAIN} {
    encode zstd gzip
    reverse_proxy 127.0.0.1:8080 {
        header_up X-Real-IP {remote_host}
    }
}
EOF
fi

cat > "$OPT/start-signal.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
set -a; . /etc/openremote/config.env; set +a
exec /opt/openremote/open-remote signal \
  -listen=127.0.0.1:8080 \
  -trusted-proxy-ip=127.0.0.1 \
  -account-dir=/var/lib/openremote/accounts \
  -relay-video-kbps="${RELAY_VIDEO_KBPS:-0}" \
  -stun-url="stun:${TURN_DOMAIN}:3478" \
  -turn-url="turn:${TURN_DOMAIN}:3478?transport=udp" \
  -turn-tcp-url="turn:${TURN_DOMAIN}:3478?transport=tcp" \
  -flutter-web-dir=/opt/openremote/web
EOF

cat > "$OPT/start-relay.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
set -a; . /etc/openremote/config.env; set +a
exec /opt/openremote/open-remote relay \
  -listen=0.0.0.0:3478 \
  -relay-bind=0.0.0.0 \
  -public-ip="${TURN_PUBLIC_IP}" \
  -min-port=49160 -max-port=49259 -tcp
EOF
chmod 755 "$OPT/start-signal.sh" "$OPT/start-relay.sh"

cat > /etc/systemd/system/openremote-signal.service <<'EOF'
[Unit]
Description=OpenRemote Signaling Server
After=network-online.target
Wants=network-online.target
[Service]
Type=simple
Restart=always
RestartSec=3
LimitNOFILE=65536
ExecStart=/opt/openremote/start-signal.sh
[Install]
WantedBy=multi-user.target
EOF

cat > /etc/systemd/system/openremote-relay.service <<'EOF'
[Unit]
Description=OpenRemote TURN/STUN Relay
After=network-online.target
Wants=network-online.target
[Service]
Type=simple
Restart=always
RestartSec=3
LimitNOFILE=65536
ExecStart=/opt/openremote/start-relay.sh
[Install]
WantedBy=multi-user.target
EOF

cat > /etc/systemd/system/openremote-caddy.service <<'EOF'
[Unit]
Description=OpenRemote Caddy HTTPS Reverse Proxy
After=network-online.target openremote-signal.service
Wants=network-online.target
[Service]
Type=simple
Restart=always
RestartSec=3
EnvironmentFile=/etc/openremote/config.env
ExecStart=/opt/openremote/caddy run --config=/opt/openremote/Caddyfile --adapter=caddyfile
[Install]
WantedBy=multi-user.target
EOF

if command -v firewall-cmd >/dev/null 2>&1 && firewall-cmd --state >/dev/null 2>&1; then
  for p in 80/tcp 443/tcp 3478/tcp 3478/udp 49160-49259/udp; do
    firewall-cmd --permanent --add-port="$p" >/dev/null
  done
  firewall-cmd --reload >/dev/null
  echo "firewalld 已放行 80,443,3478 TCP/UDP,49160-49259 UDP"
fi

systemctl daemon-reload
systemctl enable --now openremote-relay openremote-signal openremote-caddy
sleep 2
systemctl --no-pager --lines=5 status openremote-relay openremote-signal openremote-caddy || true
echo "部署完成：https://${PUBLIC_DOMAIN}/  （管理后台 /admin）"
if [ "$TLS_MODE" = "ip" ]; then
  echo "IP 模式：请把 /etc/openremote/tls/ca.crt 导入客户端的受信任根证书后访问"
fi
