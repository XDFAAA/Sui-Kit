# VPS 原生 ISP 代理与 `s-ui` 多端分流一键部署套件

一套**面向人类参考、面向 AI 直接执行、且原生兼容 Agent Skill** 的全脱敏标准化部署套件。换新 VPS 或从零重建时，可将本目录直接交给 AI 执行，或安装为本地 Skill 一键触发。

## 架构目标

- **双协议高可用入站（`s-ui` 统一托管）**：
  - **主力协议 Hysteria 2（UDP）**：抗高丢包跨境线路，搭配自签证书 + SHA256 指纹锁定；
  - **备用协议 VLESS + Reality（TCP 443）**：高伪装、抗运营商 UDP QoS（服务质量限速），移动蜂窝网络兜底。
- **防串号多用户订阅体系**：
  - 随机订阅前缀 + 16 位高熵随机用户 Token，杜绝猜测 URL 串号或白嫖主账号无限流量；
  - 内置定制 Clash 订阅模板（国内直连 + AI 分流 + `all` 节点自动展开 + 剩余流量与到期时间展示），客户端开箱即用。
- **安全与资源加固**：
  - 面板随机隐蔽路径 + 自签 HTTPS 加密（仅面板 HTTPS，订阅保持 HTTP 保证无域名客户端开箱即用）+ 20 位强密码 + 120 分钟会话超时；
  - `UFW` 最小端口放行、`1 GB Swap`、`systemd-journald` 日志限额、`s-ui` `GOMEMLIMIT=384MiB` 内存软上限、`tmux` 同屏可视化运维。
- **多端职责分离**：
  - 服务端订阅负责节点、AI 通用分流与国内直连；
  - Windows 端 Clash Verge 全局扩展脚本仅做纯规则叠加（公司内网、办公进程直连、AI 开发域名补齐、SSH 走代理穿公司防火墙），绝不硬编码节点与密码。

---

## 目录结构

```text
vps-sui-deploy-kit/
├── deploy.sh                          # 【无 AI 懒人一键部署】交互式总控脚本（全新 VPS 一路回车落地）
├── README.md                          # 本文件：总览、无 AI 懒人用法、AI 提示词与 Skill 安装方法
├── SKILL.md                           # 标准 Agent Skill 定义（AI 编排入口与验收门禁）
├── LICENSE                            # MIT 协议
├── .gitignore                         # 防止本地证书/密钥/日志误提交
├── docs/
│   ├── 01-vps-bootstrap-and-sui.md    # 阶段 1–3：VPS 初始化（含 tmux ops）、s-ui 安装、零中断热切换
│   ├── 02-protocols-and-users.md      # 阶段 4–5：双协议入站、防串号多用户、Clash 订阅模板
│   ├── 03-security-and-tuning.md      # 阶段 6：面板 HTTPS/隐藏路径、UFW 防火墙、内存与日志优化
│   ├── 04-client-setup-and-ops.md     # 多端配置指南（Windows / iOS）、场景选节点与日常运维
│   └── 05-ai-pitfalls-and-gates.md    # 实战踩坑记录与 AI 强制验收门禁
├── scripts/
│   ├── 01_vps_init.sh                 # VPS 基础初始化（BBR、Swap、journald 限额、tmux ops）
│   ├── 02_install_sui.sh              # 安全安装 s-ui（不误杀现有手工 sing-box）
│   ├── 03_configure_sui_api.py        # 通过 s-ui API 自动化配置双入站、多用户、模板与面板加固
│   └── 04_harden_ufw_and_mem.sh       # UFW 5 端口最小放行 + s-ui GOMEMLIMIT drop-in
└── templates/
    ├── clash-sub-template.yaml        # s-ui Clash 订阅扩展模板（设置 -> Clash 订阅）
    └── clash-verge-global-script.js   # Windows Clash Verge 纯规则叠加全局扩展脚本模板
```

---

## 方式一：没有 AI 也能用（全新 VPS 懒人一键部署）

登录一台全新的 Debian 12/13 或 Ubuntu 22.04+ VPS 后，直接运行一行命令（内置自动探测公网 IP 与 SSH 端口，一路回车或按提示微调即可在 1–2 分钟内完成全部部署、防串号多用户、HTTPS 面板加固、UFW 防火墙、`GOMEMLIMIT` 与 `tmux ops` 会话）：

```bash
# 方式 A：单行直跑（公开仓库可直接拉取）
bash <(curl -fsSL https://raw.githubusercontent.com/XDFAAA/vps-sui-deploy-kit/main/deploy.sh)

# 方式 B：克隆仓库后运行（私有仓库或离线环境推荐）
git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git
cd vps-sui-deploy-kit && bash deploy.sh
```

> **可视化运维**：初始化脚本已内置安装 `tmux`（支持鼠标滚轮与 20000 行历史），随时可执行 `ssh -p <SSH_PORT> root@<VPS_IP> -t "tmux attach -t ops"` 进入持久化运维终端或实时围观 AI 操作。

---

## 方式二：直接丢给 AI 一键部署（支持全新 VPS 或旧代理零中断热切换）

复制以下提示词发给 Antigravity 或其他带终端能力的 AI 助手，按实际情况填好参数即可：

```text
请先阅读 vps-sui-deploy-kit/SKILL.md，严格按其中流程、安全红线和验收门禁，为我从零部署这套 VPS s-ui 代理与多端分流体系。

我的新 VPS 参数：
- 公网 IP：<填写新 VPS IP>
- SSH 端口：<默认 22 或服务商端口，如 30022>
- 部署模式：<全新 VPS 直装 / 已有代理需零中断双活热切>
- 节点名称前缀：<例如 iPraft-盐湖城>
- 端口规划：HY2 UDP 8443 / VLESS TCP 443 / 面板 TCP 2095 / 订阅 TCP 2096
- 伪装域名：HY2 SNI = bing.com / Reality = www.apple.com
- VPS 月流量与到期日：<例如 1024 GB / 2027-01-21>
- 需创建用户清单：
  1. 主账号（me）：限额 1024 GB（或按 VPS 套餐），到期日同 VPS
  2. 朋友账号：<例如 friend1 100GB、friend2 150GB，到期日同 VPS>
- 是否需要开启 tmux ops 同屏实时围观：<是 / 否>
```

---

## 方式三：安装为 Antigravity 本地 Skill

本目录已经包含符合 Antigravity 规范的 `SKILL.md`。只需将整个 `vps-sui-deploy-kit` 文件夹复制（或软链接）到全局技能目录：

```powershell
# 示例：复制到 Antigravity 全局 skills 目录
Copy-Item -Recurse -Force ".\vps-sui-deploy-kit" "$env:USERPROFILE\.gemini\config\skills\vps-sui-deploy"
```

重启或新开对话后，只需直接说：“使用 `vps-sui-deploy` 技能帮我部署新 VPS `<IP>`”，AI 就会自动加载 `SKILL.md` 与配套脚本完成全流程部署。

---

## 安全声明

本套件**不含任何真实 IP、密钥、证书、订阅 Token 或公司内网隐私**，所有敏感参数均在部署时现场随机生成或由用户当轮提供。部署完成后，请务必将生成的面板凭据与主订阅链接妥善保存到本地密码管理器，勿提交至公开 Git 仓库。
