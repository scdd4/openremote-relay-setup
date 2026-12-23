# DNS 解析、RAM 权限与 ICP 备案

## 1. 阿里云 RAM 最小 DNS 权限

仅授予 DNS 管理，不授予 ECS、费用或其他产品权限。策略见仓库根目录 `aliyun-dns-policy.json`，包含 7 项 `alidns:*` 动作：`DescribeDomains`、`DescribeDomainInfo`、`DescribeDomainRecords`、`DescribeSubDomainRecords`、`AddDomainRecord`、`UpdateDomainRecord`、`DeleteDomainRecord`。

创建路径：阿里云控制台 → RAM → 用户 → 创建用户（勾选「编程访问」）→ 添加权限 → 自定义策略粘贴 JSON。生成的 AccessKey ID/Secret 仅保存在本机环境变量或密钥管理器中，不得写入仓库。

## 2. 解析记录

| 类型 | 主机记录 | 记录值 | 说明 |
|---|---|---|---|
| A | `@` | `YOUR_SERVER_IP` | 主域名指向 ECS |
| A | `www`（可选） | `YOUR_SERVER_IP` | 按需添加 |

确认生效：`getent hosts your.domain.cn` 或 `dig +short your.domain.cn`，返回服务器公网 IP 后再执行 `activate_domain.sh`。

## 3. ICP 备案顺序

1. 在阿里云购买域名并完成实名认证。
2. ECS 需为包月/包年且实例到期时间满足备案要求（通常 ≥ 3 个月），并完成阿里云备案初审。
3. 提交阿里云 ICP 备案（域名 + 主体 + 网站信息），等待管局审核。
4. 备案审核期间可用 `TLS_MODE=ip` 部署并导入 `ca.crt` 先行使用；备案通过后切换域名模式。

未备案的阿里云域名直接绑定 80/443 会被拦截，因此必须先备案再切换 `TLS_MODE=domain`。
