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

## 中继码率
`RELAY_VIDEO_KBPS=3000`（Kbps），修改后重启 `openremote-signal`；3 Mbps 带宽下约 85% 分配给编码器图像，其余用于 RTP/SRTP/重传与音频。
