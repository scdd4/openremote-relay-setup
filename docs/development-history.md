# 历史开发记录（按真实迭代时间重建）

> 数据来源：本对话完整会话记录（2026-12-24 02:24:50 至 2026-12-29 00:21:07，共 47 条用户消息 / 43 段助手回复）、服务器实测记录与本地产物文件时间戳。
> 本仓库所有提交按真实迭代时间与版本顺序重建，共 **16 次迭代（v0.1.0 → v1.6.0）**，时间跨度 5 天。所有真实凭据、私钥、真实公网 IP、真实域名与邮箱均已脱敏。

## 1. 迭代总览

| 迭代 | 版本 | 真实时间（UTC+8） | 主题 | 关键产物 / 变更 |
|---|---|---|---|---|
| 01 | v0.1.0 | 2026-12-24 02:32:32 | 可行性评估与部署包准备 | 确认 OpenRemote v0.3.3（GPL-3.0-only，Flutter + Go/Pion WebRTC）可用；准备 ECS 单机部署包（open-remote 二进制、Caddy v2.11.9、Web 客户端、domain-only `deploy_openremote.sh`、`.env.example`）；Workbench CLI v1.0.6 改为免管理员的用户目录安装；中继码率预设 2000 kbps |
| 02 | v0.2.0 | 2026-12-24 02:52:30 | 新增 IP 直连模式 | 部署脚本加入 `TLS_MODE=ip`：自签 CA + IP SAN 证书，无需域名即可 `https://<IP>`；QQ 邮箱 SMTP 授权码写入 `openremote.env` |
| 03 | v0.3.0 | 2026-12-24 03:18:38 | ECS 实测部署成功 | 更正 ECS 真实公网 IP（此前截图误读为另一台 Ubuntu 机器）；三个 systemd 服务 `openremote-signal` / `openremote-relay` / `openremote-caddy` 均 active；`/`、`/admin` 200，STUN UDP 3478 与 TURN Allocate 49176 通过，SMTP STARTTLS 握手通过；新增 `systemd/` 单元与启动脚本、单站点 `Caddyfile` |
| 04 | v0.4.0 | 2026-12-24 04:07:16 | 域名模式暂存与切换脚本 | 域名 `your.domain.cn` 购买完成；服务器暂存 `PUBLIC_DOMAIN` / `TURN_DOMAIN` / `TURN_PUBLIC_IP`；新增 `activate_domain.sh`；IP 模式服务保持在线 |
| 05 | v0.5.0 | 2026-12-24 04:11:44 | RAM 最小 DNS 权限 | 创建仅 DNS 权限的 RAM 子账号与 `aliyun-dns-policy.json`（7 项 `alidns:*` 动作）；因浏览器无法键入字符，AccessKey 由用户手动复制 |
| 06 | v0.6.0 | 2026-12-24 04:25:10 | DNS A 记录与备案流程 | 补绑 RAM 策略后 API 添加 `@ → <ECS IP>`（TTL 600）并生效；新增 `docs/dns-and-icp.md`；确认 ICP 备案须本人完成实名与人脸核验，无法代做 |
| 07 | v0.7.0 | 2026-12-24 09:06:57 | Let's Encrypt 双通道并行 | TLS-ALPN-01 签发受信任证书（到期 2027-03-24）；Caddy 改为双站点：域名走正规 LE 证书、`:443` 保留自签 IP 回退；手机/桌面 App 免装根证书；新增 `docs/caddy-and-tls.md` |
| 08 | v0.8.0 | 2026-12-24 22:55:45 | 客户端接入与桌面快捷方式 | 创建 `OpenRemote.lnk` 指向 v0.3.3 桌面端；服务器地址统一填 `https://<DOMAIN>`；明确 IP 回退通道需导入 `ca.crt` |
| 09 | v0.9.0 | 2026-12-24 23:08:09 | 中继码率拉满 3 Mbps | 实测 ECS 出方向约 3.57 Mbps；`/etc/openremote/config.env` 的 `RELAY_VIDEO_KBPS` 由 2000 调至 3000 并重启 `openremote-signal`；给出客户端 H.265 硬编 / 1080p / 关闭音频的配套设置 |
| 10 | v1.0.0 | 2026-12-25 23:45:07 | 强制中转开关核实 | 源码核实 v0.3.3 内置「优先使用中转线路」实际传入 `relayOnly: true`，服务端回传 `RelayOnly=true`，客户端采用 `ICETransportPolicyRelay`，完全排除 P2P 与 LAN 直连；无需改动工具；可选服务端 `-relay-only=true` 全局强制 |
| 11 | v1.1.0 | 2026-12-27 04:11:38 | 自包含后台交接包 | 导出 `OpenRemote_后台配置交接/`（15 个文件）：交接说明、结构化 JSON、`server_config_export/` 线上原样配置、部署脚本与校验文件；明确不得直接运行 `deploy_openremote.sh` / `activate_domain.sh` 覆盖手工维护的双站点 Caddyfile |
| 12 | v1.2.0 | 2026-12-27 15:16:04 | 干净的服务器与域名文档 | 导出 `服务器与域名配置文档/`（5 个文件，不含远控工具内容）；线上 Caddyfile 重构为 `(site_routes)` 片段复用结构，新增 `/userscript/*` 静态路由与 CSP 等安全响应头 |
| 13 | v1.3.0 | 2026-12-28 21:22:39 | 项目归属纠正与文档脱敏 | 纠正此前将「本工具」误判为油猴脚本 `llm-web-chat-exporter` 的错误，确认本对话主线为 OpenRemote 中转配置；整理 `openremote-relay-setup/` 脱敏文档仓库，新增 `README.md`、`.gitignore`，统一 `<YOUR_SERVER_IP>` / `<your.domain.cn>` / `you@example.com` 占位符 |
| 14 | v1.4.0 | 2026-12-28 21:40:17 | 推送 GitHub | 创建并推送 `scdd4/openremote-relay-setup` 的 `main` 分支；HTTPS 因无凭据缓存失败，改用本机 SSH key 推送 |
| 15 | v1.5.0 | 2026-12-28 22:16:06 | 隐私与安全审计 | 全量扫描 15 个跟踪文件与 19 个 Git 对象：无真实密码、授权码、AccessKey、HOST_KEY、TURN_SECRET、私钥、IP、域名、邮箱；修复 `.env.example` 中文占位符为 `YOUR_SMTP_AUTH_CODE`；本地提交邮箱改为 GitHub noreply |
| 16 | v1.6.0 | 2026-12-29 00:21:07 | 清除历史邮箱并保持公开 | 按用户决定保持仓库 public；重写两次历史提交的 author/committer 为 `111485737+scdd4@users.noreply.github.com` 并强推；按真实迭代时间重建全部 16 次提交与版本标签 |

## 2. 关键参数与架构演变

| 维度 | 初始状态（v0.1.0） | 最终状态（v1.6.0） |
|---|---|---|
| TLS 模式 | 仅 `domain`（域名 + Let's Encrypt） | `domain` 与 `ip` 双模式；线上双通道并行 |
| 证书 | 无 | LE 域名证书（2027-03-24 到期，无自动续期）+ 自签 CA/IP SAN 回退 |
| Caddy 结构 | 单站点 `PUBLIC_DOMAIN` | `(site_routes)` 片段复用，`your.domain.cn` 与 `:443` 双站点，含 `/openremote/*`、`/userscript/*`、个人站点及安全响应头 |
| 中继码率 | 2000 kbps | 3000 kbps（约 3 Mbps 带宽上限，`RELAY_VIDEO_KBPS`） |
| 端口 | 80/443/3478/49160-49259 + 8080 本地 | 不变；8080 仅 `127.0.0.1`，`2019` 为 Caddy 管理口 |
| 传输策略 | 直连优先，打洞失败回落中继 | 客户端「优先使用中转线路」可强制 `relayOnly`（ICE Relay 策略） |
| 凭据管理 | 明文写入本地 `openremote.env` | 公开仓库全脱敏，密钥仅存服务器 `/etc/openremote/config.env`（600）与本机 `.env` |

## 3. 完整交互节点核对

- **2026-12-24 02:24–03:07**：可行性评估、Workbench CLI 安装、邮箱与 SMTP 授权码提供、IP 直连模式改造、root 密码重置与浏览器登录。
- **2026-12-24 03:21–04:33**：ECS 部署完成与 IP 更正、域名购买讨论（海外域名不能免备案 / 阿里云 `.top` 3 年 ¥39）、DNS 解析与 RAM 权限、ICP 备案提交。
- **2026-12-24 09:03–09:09**：备案审核期间提前打通 Let's Encrypt 域名 HTTPS，注册登录引导。
- **2026-12-24 22:55–23:08**：桌面快捷方式、3 Mbps 带宽调优与客户端画质设置。
- **2026-12-25 23:43**：强制中转开关源码核实，无需改工具。
- **2026-12-27 04:09 / 15:12**：两次交接文档导出（自包含交接包 / 干净服务器与域名文档）。
- **2026-12-27 19:24–12-28 21:25**：会话中出现的项目交接文档与 GitHub 推送请求，实际对象为旁支的 `llm-web-chat-exporter` 与 `sine-vpn` 仓库；期间因误判「本工具」归属，曾把油猴脚本当成主线，已于 21:26 纠正。这些旁支产物不计入本仓库迭代历史，但在本记录中如实保留。
- **2026-12-28 21:26–12-29 00:21**：确认主线项目为 OpenRemote 配置 → 建仓推送 → 隐私安全审计 → 保持公开并清除历史邮箱 → 按真实时间重建 Git 历史。

## 4. 已知遗留事项（TODO）

- Let's Encrypt 证书 2027-03-24 到期，尚无自动续期（建议 `acme.sh` + `dns_ali`）。
- `deploy_openremote.sh` 仍会覆盖手工维护的 `/opt/openremote/Caddyfile`，执行前须备份。
- ICP 备案审核状态需用户自行在阿里云控制台复核；未备案期间域名通道可能被阻断，可回退 IP 通道。
- 服务器 SSH 密码登录、SMTP 授权码与 RAM AccessKey 建议交接后轮换，并收紧安全组 22 端口。
