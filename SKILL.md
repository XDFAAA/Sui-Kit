---
name: sui-kit
description: 从零部署或零中断迁移基于 s-ui（sing-box 内核）的 Hysteria 2 + VLESS Reality 双协议代理、高熵防串号多用户 Clash 订阅模板、HTTPS 面板加固、UFW 防火墙、Swap/内存优化及多端分流体系。当用户换新 VPS、重装节点、从手工 sing-box 迁移到 s-ui 或部署带独立流量统计的多人代理时激活。
---

# Sui-Kit · VPS `s-ui` 双协议代理与多端分流一键部署 Skill

本 Skill 封装了一套经实战验证、可零中断执行的 `s-ui` 服务端 + 多端分流部署标准作业程序（SOP）。所有命令、脚本模板与坑点规避均位于本 Skill 同级目录的 `docs/`、`scripts/` 与 `templates/` 中。

## 0. 绝对硬红线（违背即中止）

1. **绝不盲断用户当前代理**：如果用户当前对话依赖目标 VPS 上的现有代理且无备用节点，**严禁直接停用旧 `sing-box` 或盲跑可能停服务的安装脚本**；必须走「双活热切换」模式（详见 `docs/01-vps-bootstrap-and-sui.md`）。
2. **绝不猜盲跑第三方安装脚本**：运行官方 `install.sh` 前，必须核对目标机不存在会被脚本停掉的 `/etc/systemd/system/sing-box.service`（或提前确认当前代理不经此机）。
3. **绝不锁死 SSH**：启用 `UFW` 前，**必须先放行当前实际 SSH 端口**并打印核对，再执行 `ufw --force enable`。
4. **绝不暴露可预测订阅路径**：严禁使用 `/sub/me`、`/sub/friend1` 等可猜测路径；必须使用随机 `subPath` + 16 位以上高熵随机用户 `name`，人类备注只写进 `desc`。
5. **绝不破坏客户端职责分离**：Windows 端 Clash Verge 全局扩展脚本只做规则与内网 DNS 叠加，**严禁在脚本里硬编码节点 IP、UUID 或密码**。
6. **绝不提交真实敏感凭据到 Git**：所有新生成的密码、私钥、订阅链接仅输出给用户保存（或写入用户指定的本机私有文件），绝不写入本 Skill 模板或公开仓库。

---

## 1. 启动前必问清单（缺失项先向用户确认，绝不臆造）

在连接 VPS 前，确认以下参数（已有默认值可快速确认）：

| 参数 | 说明 | 推荐默认值 |
|---|---|---|
| `VPS_IP` / `SSH_PORT` | 服务器公网 IPv4 与 SSH 端口 | 必填（如 `22` 或 `30022`） |
| `DEPLOY_MODE` | `fresh`（全新 VPS 直装）或 `hot-swap`（旧代理零中断双活热切） | 依现场情况确认 |
| `NODE_PREFIX` | 订阅节点名称前缀 | 如 `ISP-SaltLake` |
| `PORTS` | HY2 UDP / VLESS TCP / 面板 TCP / 订阅 TCP | `8443` / `443` / `2095` / `2096` |
| `SNI_DOMAINS` | HY2 自签伪装域名 / Reality 偷取目标域名 | `bing.com` / `www.apple.com` |
| `VPS_QUOTA` / `VPS_EXPIRY` | 套餐总流量（GB）与 VPS 到期日（用于避免客户端把 `0` 标红） | 如 `1024` GB / `YYYY-MM-DD` |
| `USERS` | 需创建的账号列表（备注、流量上限 GB、到期日） | 主账号 1 个 + 按需朋友账号 |
| `USE_TMUX` | 是否开启 `tmux ops` 会话供用户实时同屏围观 | 推荐 `true` |

---

## 2. 标准执行阶段（严格按序推进）

### 阶段 1：SSH 免密连通与基础探查
1. 测试 `ssh -p <SSH_PORT> -o BatchMode=yes -o ConnectTimeout=10 root@<VPS_IP> "uname -a; free -h; df -h /; ss -tulnp"`。
2. 若返回 `Permission denied`，检查本机 `$env:USERPROFILE\.ssh\id_ed25519.pub`（无则指导生成），给用户一行 PowerShell 命令自行输一次 root 密码推送公钥（不向对话暴露 root 密码）：
   ```powershell
   (Get-Content "$env:USERPROFILE\.ssh\id_ed25519.pub" -Raw).Trim() | ssh -p <SSH_PORT> root@<VPS_IP> "mkdir -p ~/.ssh && chmod 700 ~/.ssh && tr -d '\r' >> ~/.ssh/authorized_keys && echo '' >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys && echo DONE"
   ```
3. 若在企业/公司有线网直连 SSH 超时（`banner exchange` 超时），先在客户端全局扩展脚本中放行该 IP 的 SSH 端口走代理（见 `templates/clash-verge-global-script.js`）。

### 阶段 2：VPS 基础初始化（`scripts/01_vps_init.sh`）
- 检查并启用 `BBR + fq` 拥塞控制；
- 若 Swap 为 0 且内存 ≤ 2 GiB，创建 `1 GB Swap`（`/swapfile`，`vm.swappiness=10`）并写入 `/etc/fstab`；
- 配置 `/etc/systemd/journald.conf.d/size-limit.conf`（`SystemMaxUse=30M`、`RuntimeMaxUse=16M`、`MaxRetentionSec=14day`）；
- 安装 `tmux`、写入 `/root/.tmux.conf`（开启鼠标滚轮 + 20000 行历史）并创建共享会话 `ops`；若用户选择实时围观，提示其接入：
  `ssh -p <SSH_PORT> root@<VPS_IP> -t "tmux attach -t ops"`。

### 阶段 3：安装 `s-ui` 面板（`scripts/02_install_sui.sh`）
- 若为 `hot-swap` 模式：确认旧 `sing-box` unit 不在 `/etc/systemd/system/sing-box.service`（防止官方脚本误停），全程保持旧 `sing-box` 在线；
- 下载官方最新 `alireza0/s-ui` 安装脚本，非交互安装后显式设置初始面板端口 `2095`、订阅端口 `2096` 与临时强随机管理员账号；
- 验证 `systemctl is-active s-ui` 且 `2095`/`2096` 已监听。

### 阶段 4：证书准备、双协议入站、模板与多用户（`scripts/03_configure_sui_api.py`）
- **HY2 证书**：若 `/etc/sing-box/hy2.crt` 与 `hy2.key` 已存在则直接复用；否则自动生成 10 年期 ECDSA 自签证书（CN=`<SNI_HY2>`）保存至 `/etc/sing-box/hy2.crt` & `hy2.key`。
- **VLESS Reality 密钥对**：通过 `s-ui` 或 `sing-box` 生成全新的 X25519 PrivateKey/PublicKey 与 8 字节十六进制 ShortID。
- **双模式处理**：
  - `fresh` 模式：直接通过 `scripts/03_configure_sui_api.py` 一次性写入 `templates/clash-sub-template.yaml`、创建正式 `HY2 (8443)` 与 `VLESS (443)` 入站、创建高熵随机 Token 用户并立即完成阶段 5 面板加固。
  - `hot-swap` 模式：
    1. 先建临时入站 `HY2-tmp`（如 `UDP 8444`）与主账号，验证订阅 `200 OK`；
    2. 请用户在客户端切换至 `HY2-tmp` 测通；
    3. 通过 `/app/api/load` 核实主账号 `up + down > 0` 后，执行 `systemctl disable --now sing-box` 释放 `8443`/`443`；
    4. 创建正式 `8443`/`443` 入站并挂载给主账号（暂保留 `8444` 兜底）；
    5. 请用户更新纯规则扩展脚本、刷新订阅切到正式 `8443` 并核实 `onlines` 命中正式 `HY2` 后，解绑并按 tag 删除临时 `8444` 入站；
    6. 创建其余朋友账号并执行面板加固。

### 阶段 5：面板与系统安全加固（`03_configure_sui_api.py` + `scripts/04_harden_ufw_and_mem.sh`）
1. **防串号 & 隐蔽路径**：
   - 随机化 `webPath`（`/p_<10位>/`）与 `subPath`（`/s_<8位>/`），同步更新 `subURI`；
   - 所有用户 `name` 使用 16 位高熵随机字符串，人类称呼写入 `desc`；
   - 主账号与朋友账号均设置具体合理 `volume`（如套餐总量或朋友限额）与 `expiry`（如 VPS 到期日时间戳），避免 Karing 等客户端把 `0` 显示成红色 `0 B / 1970/1/1`。
2. **面板 HTTPS（独立证书解耦指纹）与强凭据**：
   - 仅给面板开启 HTTPS（使用独立签发的 `webCertFile=/etc/sing-box/panel.crt`、`webKeyFile=/etc/sing-box/panel.key`，与 `8443` HY2 证书解耦指纹，且所有 `.key` 私钥强制 `0600` 权限），**订阅端口保持 HTTP** 保证无域名客户端开箱即用；
   - 管理员改为随机用户名 + 20 位大小写/数字/符号混合强密码；`sessionMaxAge=120`（2 小时）。
3. **防火墙与 Go 内存保护（`scripts/04_harden_ufw_and_mem.sh`）**：
   - 安装 `ufw`，设置 `default deny incoming`、`default allow outgoing`，先精确放行 `<SSH_PORT>/tcp`、`443/tcp`、`8443/udp`、`2095/tcp`、`2096/tcp`，再 `ufw --force enable`；
   - 创建 `/etc/systemd/system/s-ui.service.d/memlimit.conf` 写入 `Environment="GOMEMLIMIT=384MiB"` 并平滑重启 `s-ui`。

### 阶段 6：客户端同步与交付
- 按 `templates/clash-verge-global-script.js` 为用户生成不含任何硬编码节点的纯规则叠加脚本（使用 `AND` 规则仅让 `<VPS_IP>:<SUB_PORT>` 走 `DIRECT`，SSH 与 HTTPS 面板自动走 `Proxy` 穿墙抗丢包）；
- 输出最终交付汇总表（HTTPS 面板地址、管理员凭据、各用户独立 Clash 订阅链接、后续收尾提醒）。

---

## 3. 强制验收门禁（全部实测通过方可宣布完成）

1. **旧默认路径已封死**：`https://<VPS_IP>:<PANEL_PORT>/app/` 返回 `404`；`http://<VPS_IP>:<SUB_PORT>/sub/me` 返回 `404`；随机前缀拼猜测名 `/s_xxxx/me` 返回 `400`。
2. **新面板 HTTPS 登录成功**：`curl -k -X POST https://<VPS_IP>:<PANEL_PORT>/<webPath>api/login` 带 `Origin`/`Referer` 返回 `{"success":true}`。
3. **所有新订阅返回 `200 OK` 且注入防 DNS 泄露**：带 `User-Agent: clash-verge/v2.0`（或 `?format=clash`）拉取每个用户链接，核查 `Subscription-Userinfo` 流量/到期值正确，`proxies` 节点名无重复拼接、`proxy-groups` 均含双节点，且包含 `respect-rules: true` 与 `sniffer:`。
4. **防火墙规则核验**：`ufw status verbose` 为 `Status: active` 且仅包含规划的 5 个放行端口。
5. **运行时内存与环境变量核验**：`tr '\0' '\n' < /proc/$(pgrep -x sui)/environ | grep GOMEMLIMIT` 输出 `GOMEMLIMIT=384MiB`；`swapon --show` 显示 `1G` Swap 生效；`journald` drop-in 已加载。
6. **连通性与防 DNS 泄露核验**：客户端导入主订阅，HY2 与 VLESS 双节点均有延迟回显，AI 流量命中 `AI-ISP`，国内流量命中 `DIRECT`；Windows 端可运行 `scripts/win_dns_leak_guard.ps1 -Check` 与 `scripts/win_claude_proxy_guard.ps1 -Check` 确认零国内 DNS 泄露与配置全绿（详见 `docs/dns-checklist.md` 与 `docs/audit-and-ai-safety.md`）。

---

## 4. 关键参考文件导航

- 完整步骤与双活热切细则：`docs/01-vps-bootstrap-and-sui.md`
- 协议参数、API 字段与防串号规范：`docs/02-protocols-and-users.md`
- 面板加固、UFW 与内存排障：`docs/03-security-and-tuning.md`
- 多端客户端配置与场景选节点：`docs/04-client-setup-and-ops.md`
- 历史实战踩坑清单（执行前必读）：`docs/05-ai-pitfalls-and-gates.md`
- DNS 防泄露实操配置清单：`docs/dns-checklist.md`
- DNS 防泄露原理与模板解析：`docs/dns-principles.md`
- 配置体检脚本与 AI 防封指南：`docs/audit-and-ai-safety.md`
- 状态加密备份与换机免换订阅搬家脚本：`scripts/05_backup_restore.sh`
