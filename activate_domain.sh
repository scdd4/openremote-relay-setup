#!/usr/bin/env bash
# 备案通过且 your.domain.cn 的 A 记录指向 YOUR_SERVER_IP 后执行，切换为域名 + Let's Encrypt 证书
set -euo pipefail
DOMAIN="$(grep '^PUBLIC_DOMAIN=' /root/openremote-bundle/openremote.env | cut -d= -f2)"
IP="$(grep '^TURN_PUBLIC_IP=' /root/openremote-bundle/openremote.env | cut -d= -f2)"
echo "等待 ${DOMAIN} 解析到 ${IP} ..."
for i in $(seq 1 30); do
    resolved="$(getent hosts "$DOMAIN" | awk '{print $1}' | head -1 || true)"
    if [ "$resolved" = "$IP" ]; then echo "DNS OK: $resolved"; break; fi
    sleep 10
done
resolved="$(getent hosts "$DOMAIN" | awk '{print $1}' | head -1 || true)"
[ "$resolved" = "$IP" ] || { echo "DNS 尚未指向 $IP（当前 $resolved），中止"; exit 1; }

bash /root/openremote-bundle/deploy_openremote.sh
echo "等待 Caddy 签发 Let's Encrypt 证书 ..."
for i in $(seq 1 24); do
    if curl -fsS -o /dev/null --max-time 5 "https://${DOMAIN}/"; then
        echo "切换成功：https://${DOMAIN}/  （管理后台 https://${DOMAIN}/admin）"
        exit 0
    fi
    sleep 5
done
echo "证书签发未完成，请检查 journalctl -u openremote-caddy -n 30"
exit 1
