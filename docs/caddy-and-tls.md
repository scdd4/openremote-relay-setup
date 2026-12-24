# Caddy 站点结构与 HTTPS 证书

## 1. 双站点结构

线上 Caddyfile 使用 `(site_routes)` 片段被两个站点块复用：

- `your.domain.cn`：`tls /etc/openremote/tls/le.crt /etc/openremote/tls/le.key`，Let's Encrypt 域名证书
- `:443`：`tls /etc/openremote/tls/server.crt /etc/openremote/tls/server.key`，自签 IP 回退证书（无 SNI 时匹配，供公网 IP 直连）

路由优先级：

1. `/openremote` → 308 重定向到 `/openremote/`
2. `/openremote/*` → `handle_path` 去除前缀，反代 `127.0.0.1:8080`
3. `@openremote_backend`（`/api/*`、`/admin`、`/admin/*`、`/authorize*`、`/healthz`、`/icon-*.png`、`/updates/*`）→ 反代 `127.0.0.1:8080`
4. `/userscript/*` → 静态目录 `/opt/openremote/userscripts`，`Cache-Control: no-cache, must-revalidate`、`Access-Control-Allow-Origin: *`
5. `/welcome`、`/welcome/*` → 302 重定向到 `/`
6. 其余路径 → 静态个人站点 `/opt/sine-website`，附 CSP 与安全响应头

## 2. 证书来源与续期

- 自签 CA：`/etc/openremote/tls/ca.crt`（10 年），服务端证书 `server.crt` 含 IP SAN；客户端需导入 `ca.crt` 到本地受信任根证书。
- Let's Encrypt：`le.crt` / `le.key`，90 天有效期，当前为人工签发，**无自动续期**。

推荐自动续期方案（DNS-01，不占用 80/443）：

```bash
# 安装 acme.sh 并配置阿里云 DNS API（凭据仅存本机 ~/.acme.sh）
export Ali_Key="<RAM AccessKey ID>"
export Ali_Secret="<RAM AccessKey Secret>"
acme.sh --issue --dns dns_ali -d your.domain.cn
acme.sh --install-cert -d your.domain.cn \
  --cert-file /etc/openremote/tls/le.crt \
  --key-file  /etc/openremote/tls/le.key \
  --reloadcmd "systemctl reload openremote-caddy"
```

acme.sh 自带 cron 会每日检查并在到期前自动续期并触发 `--reloadcmd`。

## 3. 注意事项

- 修改 Caddyfile 后先 `caddy validate --config /opt/openremote/Caddyfile --adapter caddyfile`，再 `systemctl reload openremote-caddy`。
- 手工维护的 Caddyfile 在执行 `deploy_openremote.sh` 前须备份，脚本会覆盖该文件。
