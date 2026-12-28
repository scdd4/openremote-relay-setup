# 运维验收、备份与回滚

## 1. 日常检查

```bash
systemctl is-active openremote-signal openremote-relay openremote-caddy
systemctl is-enabled openremote-signal openremote-relay openremote-caddy
ss -lntp | grep -E ':(80|443|3478|8080)\b'
journalctl -u openremote-signal -n 50 --no-pager
journalctl -u openremote-relay -n 50 --no-pager
journalctl -u openremote-caddy -n 50 --no-pager
```

## 2. 上线冒烟测试

```bash
# 域名与 IP 回退两条通道
curl -fsS -o /dev/null -w 'domain=%{http_code}\n' --resolve your.domain.cn:443:YOUR_SERVER_IP https://your.domain.cn/openremote/
curl -sk  -o /dev/null -w 'ip=%{http_code}\n' https://YOUR_SERVER_IP/openremote/
# 后端健康检查
curl -fsS -o /dev/null -w 'healthz=%{http_code}\n' https://your.domain.cn/healthz
# 证书有效期
openssl x509 -in /etc/openremote/tls/le.crt -noout -subject -issuer -dates
```

客户端侧需验证：注册/登录邮件可达、信令握手成功、直连与强制中转两条链路均能建立会话、中继视频码率受 `RELAY_VIDEO_KBPS` 限制。

## 3. 备份范围

| 路径 | 内容 | 敏感级别 |
|---|---|---|
| `/etc/openremote/config.env` | 主机密钥、TURN 密钥、SMTP 授权码 | 高，离线加密保存 |
| `/etc/openremote/tls/` | CA 私钥、服务端私钥、LE 私钥 | 高 |
| `/var/lib/openremote/accounts/` | 账号数据 | 高 |
| `/opt/openremote/Caddyfile` | 手工维护的站点路由 | 中 |
| `/opt/openremote/userscripts/`、`/opt/sine-website/` | 静态站点文件 | 低 |

备份命令示例：

```bash
tar czf /root/openremote-backup-$(date +%F).tar.gz \
  /etc/openremote /var/lib/openremote/accounts /opt/openremote/Caddyfile
chmod 600 /root/openremote-backup-*.tar.gz
```

## 4. 升级与回滚

1. 先执行第 3 节备份。
2. 替换 `bundle/` 中的 `open-remote`、`caddy` 与 `web/`。
3. 运行 `bash /root/openremote-bundle/deploy_openremote.sh`；脚本会沿用旧密钥。
4. 手工恢复 `/opt/openremote/Caddyfile`（避免覆盖多站点路由），`systemctl reload openremote-caddy`。
5. 执行第 2 节冒烟测试。
6. 若异常，解包备份还原 `/etc/openremote`、`/var/lib/openremote/accounts` 与 `/opt/openremote/Caddyfile`，随后 `systemctl restart openremote-relay openremote-signal openremote-caddy`。

## 5. 安全清单

- 不要运行仓库中未脱敏的历史配置快照（`server_config_export/`）。
- RAM DNS 子账号仅授予 DNS 权限，AccessKey 不落盘到服务器或仓库。
- `/etc/openremote/config.env` 与私钥文件保持 `600`。
- 管理员邮箱需在客户端启用两步验证。
- 无自动证书续期，须在到期前人工或由 acme.sh 续期。
- 服务器 SSH 密码与 SMTP 授权码仅通过环境变量/本地 `.env` 提供，不写入 Git。
