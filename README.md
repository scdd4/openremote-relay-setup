# OpenRemote 自建中转服务器部署配置

> 面向 [pepedd864/open-remote](https://github.com/pepedd864/open-remote) 的阿里云 ECS 单机部署与运维配置集：信令服务 + TURN/STUN 中继 + Caddy HTTPS 反向代理 + 域名/证书/备案流程。所有凭据、私钥、真实 IP 与域名均已脱敏，可直接作为公开仓库使用。

## 1. 项目内容

| 文件 | 用途 |
|---|---|
| `deploy_openremote.sh` | 主部署脚本：安装二进制与 Web 静态资源、生成/沿用主机密钥与 TURN 密钥、按 `TLS_MODE` 生成 Caddyfile、写入 systemd 单元与启动脚本、放行防火墙端口并启动服务 |
| `activate_domain.sh` | 备案通过且 DNS A 记录生效后，从 IP 模式切换到域名 + Let's Encrypt 证书 |
| `.env.example` | 部署环境变量模板（`openremote.env` 的来源） |
| `Caddyfile.example` | 线上现行 Caddy v2 配置参考：双站点 `(site_routes)` 片段、子路径反代、静态站点与安全响应头 |
| `systemd/` | 三个 systemd 单元及 signal/relay 启动脚本 |
| `aliyun-dns-policy.json` | 阿里云 RAM 仅 DNS 管理的最小权限策略 |
| `docs/` | DNS 与备案、HTTPS 证书、运维验收与升级回滚细则 |

## 2. 目标环境与端口

- 系统：CentOS 7 / 兼容 systemd 的 Linux，x86_64
- 规格：2 vCPU / 2 GB 内存 / 3 Mbps 公网带宽；无 GPU 需求
- 组件：单文件 `open-remote` 二进制、`caddy` 二进制、Flutter Web 静态目录（无 Docker）

| 端口 | 协议 | 用途 | 安全组 |
|---|---|---|---|
| 80 | TCP | HTTP / Let's Encrypt HTTP-01 挑战 | 放行 |
| 443 | TCP | Caddy HTTPS（域名站点 + IP 回退站点） | 放行 |
| 3478 | TCP/UDP | TURN / STUN 中继 | 放行 |
| 49160-49259 | UDP | TURN 媒体端口池 | 放行 |
| 8080 | TCP | 信令服务，仅监听 `127.0.0.1` | 不放行 |
| 2019 | TCP | Caddy 管理端口（按实际占用情况） | 不放行 |

`RELAY_VIDEO_KBPS` 用于限制中继视频码率，3 Mbps 带宽建议设为 `3000` 或更低，避免单连接占满上行。

## 3. 首次部署

### 3.1 准备凭据

复制 `.env.example` 为 `openremote.env`，填写以下必填项：

- `PUBLIC_DOMAIN`：IP 模式填公网 IP；域名模式填已备案域名
- `TURN_PUBLIC_IP`：服务器公网 IP
- `TLS_MODE`：`ip`（自签 CA）或 `domain`（Let's Encrypt，推荐）
- `OPENREMOTE_SMTP_HOST` / `PORT` / `USER` / `PASS` / `FROM`：账号注册验证邮件用，必填
- `OPENREMOTE_ADMIN_EMAILS`：管理员邮箱（需先在客户端开启两步验证）
- `RELAY_VIDEO_KBPS`：中继视频码率上限（Kbps）

`OPENREMOTE_HOST_KEY` 与 `OPENREMOTE_TURN_SECRET` 由部署脚本自动生成并写入 `/etc/openremote/config.env`（权限 `600`），重跑脚本会沿用旧值，无需手工填写。**不要把这些密钥提交到仓库。**

### 3.2 上传并执行

```bash
# 本地：把 open-remote 二进制、caddy 二进制、web/ 目录放入 bundle/，连同脚本与 openremote.env 上传
scp -r bundle deploy_openremote.sh openremote.env root@YOUR_SERVER_IP:/root/openremote-bundle/

# 服务器
bash /root/openremote-bundle/deploy_openremote.sh
```

部署完成后访问 `https://<PUBLIC_DOMAIN>/`，管理后台在 `/admin`。
若使用 `TLS_MODE=ip`，需先把 `/etc/openremote/tls/ca.crt` 导入客户端受信任根证书，否则浏览器与客户端会报证书不受信任。

### 3.3 域名切换

阿里云控制台完成 ICP 备案、添加 `A` 记录指向服务器公网 IP 后执行：

```bash
bash /root/openremote-bundle/activate_domain.sh
```

脚本会等待 DNS 解析生效、重跑部署脚本切换到 `TLS_MODE=domain`，并轮询 `https://<DOMAIN>/` 直到 Let's Encrypt 证书签发成功。

## 4. 域名、DNS 与备案

- DNS 授权：在阿里云 RAM 创建仅含 `aliyun-dns-policy.json` 中 7 项 `alidns:*` 只读/读写权限的子账号，AccessKey 仅用于 DNS 自动化，不写进仓库或脚本。
- 备案：阿里云域名需完成 ICP 备案后才可使用 80/443 对外提供 Web 服务；备案期间可用 `TLS_MODE=ip` 先跑通中转。
- 证书：现行线上使用人工签发的 Let's Encrypt 证书，路径 `/etc/openremote/tls/le.crt` 与 `le.key`，有效期 90 天，**未配置自动续期**。建议部署 `acme.sh` + `dns_ali` 定时续期并重载 Caddy。

## 5. Caddy 站点与子路径

`Caddyfile.example` 为线上现行结构的脱敏版，要点：

- 用 `(site_routes)` 片段统一两个站点块：`your.domain.cn`（LE 证书）与 `:443`（IP 回退自签证书）。
- `/openremote/*` 经 `handle_path` 剥离前缀后反代 `127.0.0.1:8080`；`/api/*`、`/admin/*`、`/authorize*`、`/healthz`、`/updates/*` 等后端路径直接反代。
- `/userscript/*` 为静态文件服务，带 `Cache-Control: no-cache, must-revalidate` 与 `Access-Control-Allow-Origin: *`。
- 其余路径提供个人站点静态文件，并配置 CSP、`X-Content-Type-Options`、`Referrer-Policy`、`Permissions-Policy`、`Cross-Origin-Opener-Policy` 安全响应头。

**重要**：`deploy_openremote.sh` 会重写 `/opt/openremote/Caddyfile` 为单站点版本。若服务器上已手工维护多站点 Caddyfile，执行前务必先备份，部署后把 `Caddyfile.example` 按实际域名/IP 恢复，避免覆盖 `/userscript/*` 或个人站点路由。

## 6. 运维与验收

```bash
# 服务状态
systemctl is-active openremote-signal openremote-relay openremote-caddy
systemctl is-enabled openremote-signal openremote-relay openremote-caddy

# 日志
journalctl -u openremote-signal -n 50 --no-pager
journalctl -u openremote-relay -n 50 --no-pager
journalctl -u openremote-caddy -n 50 --no-pager

# 健康检查
curl -fsS -o /dev/null -w '%{http_code}\n' https://YOUR_DOMAIN/openremote/
curl -fsS -o /dev/null -w '%{http_code}\n' https://YOUR_DOMAIN/healthz

# 证书到期时间
openssl x509 -in /etc/openremote/tls/le.crt -noout -dates
```

升级流程：备份 `/etc/openremote/config.env`、`/opt/openremote/Caddyfile`、`/var/lib/openremote/accounts` 与 `/etc/openremote/tls/` → 替换 `bundle/` 中的二进制与 Web 文件 → 重跑 `deploy_openremote.sh` → 恢复手工维护的 Caddyfile → 执行上述验收命令。回滚时还原备份文件并重启三个服务。

## 7. 已知限制与 TODO

- TODO：Let's Encrypt 证书自动续期（当前需人工续期，2027-03-24 到期）。
- TODO：`deploy_openremote.sh` 未做 Caddyfile 覆盖前自动备份，也未做上传文件原子替换。
- TODO：无自动化端到端测试，客户端连通性与中继质量需人工冒烟验证。
- `server_config_export/` 中的历史配置为 IP 模式快照，与现行域名 + 子路径架构不同，仅作参考，不建议直接套用。
