# 运维验收

## 服务状态
```bash
systemctl is-active openremote-signal openremote-relay openremote-caddy
journalctl -u openremote-signal -n 50 --no-pager
```

## 健康检查
```bash
curl -fsS -o /dev/null -w '%{http_code}\n' https://YOUR_SERVER_IP/
curl -fsS -o /dev/null -w '%{http_code}\n' https://YOUR_SERVER_IP/admin
```

## 备份范围
`/etc/openremote/config.env`、`/etc/openremote/tls/`、`/var/lib/openremote/accounts/`、`/opt/openremote/Caddyfile`。
