<div align="center">

# vps-sui-deploy-kit

**1–2 分钟落地生产级 `s-ui`（Hysteria 2 + VLESS Reality）双协议代理、多用户 Clash 分流与全套安全加固**

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![OS](https://img.shields.io/badge/OS-Debian%2012%2F13%20%7C%20Ubuntu%2022.04%2B-orange.svg)](#快速开始)
[![Core](https://img.shields.io/badge/Core-s--ui%20%2B%20sing--box-brightgreen.svg)](https://github.com/alireza0/s-ui)
[![Protocols](https://img.shields.io/badge/Protocols-Hysteria%202%20%2B%20VLESS%20Reality-purple.svg)](#为什么选这套方案)
[![Agent Skill](https://img.shields.io/badge/AI%20Ready-Agent%20Skill-0ea5e9.svg)](SKILL.md)

**简体中文** | [English](README_en.md)

[快速开始](#-快速开始) · [为什么选这套方案](#-为什么选这套方案) · [系统架构](#-系统架构) · [网络与协议选择](#-网络与协议选择) · [目录与文档](#-目录结构与分阶段手册) · [常见问题](#-常见问题-faq) · [更新记录](CHANGELOG.md)

</div>

---

在任意 1 GiB+ 内存的 Debian / Ubuntu VPS 上，**1–2 分钟**完成整套高可用代理部署：**Hysteria 2**（抗高丢包主力）+ **VLESS Reality**（TCP 443 兜底）+ **高熵多用户 Clash 分流模板** + **HTTPS 隐蔽面板** + **UFW 防火墙** + **小内存防 OOM 调优**。

提供三种独立入口：无 AI 一行脚本直跑、交给 AI 全自动编排（支持零中断热切换）、或安装为本地可复用 Agent Skill。

---

## ⚡ 快速开始

### 方式一：无 AI 懒人一键脚本（全新 VPS 推荐）

使用 `root` 登录一台全新的 Debian 12/13 或 Ubuntu 22.04+ 服务器，直接运行：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/XDFAAA/vps-sui-deploy-kit/main/deploy.sh)
```

或先克隆后执行：

```bash
git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git
cd vps-sui-deploy-kit && ./deploy.sh
```

> 自动探测公网 IP 与 SSH 端口，一路回车即可完成：BBR + 1 GB Swap + `journald` 限额 + `tmux ops` 会话 + `s-ui` 安装 + 自动签发证书与 Reality 密钥对 + Clash 分流模板 + 多用户隔离 + HTTPS 面板加固 + UFW 防火墙 + `GOMEMLIMIT` + 自动验收。

---

### 方式二：交给 AI 全自动部署（支持旧节点 0 秒断网热切换）

使用 Antigravity、Claude Code 或 Codex 等支持终端的 AI 助手时，直接把本仓库链接与下方提示词发给 AI。即使你当前对话正依赖该 VPS 上的旧代理，AI 也会自动执行**双活热切换**，全程不断网并支持 `tmux` 实时同屏围观。

<details>
<summary><b>📋 点击展开：发给 AI 的一键部署提示词模板</b></summary>

```text
请先完整阅读 https://github.com/XDFAAA/vps-sui-deploy-kit 中的 SKILL.md 与 docs/05-ai-pitfalls-and-gates.md，严格按其中的安全红线与 6 项验收门禁，帮我部署这套 VPS s-ui 双协议代理与多端分流体系。

我的 VPS 参数：
- 公网 IP：<填写 VPS 公网 IP>
- SSH 端口：<如 22 或 30022>
- 部署模式：<全新 VPS 直装 / 已有旧代理需零中断双活热切>
- 节点名称前缀：<如 ISP-US>
- 端口规划：HY2 UDP 8443 / VLESS TCP 443 / 面板 TCP 2095 / 订阅 TCP 2096
- 伪装域名：HY2 SNI = bing.com / Reality = www.apple.com
- VPS 月流量与到期日：<如 1024 GB / 2027-01-21>
- 需创建账号：
  1. 主账号（me）：1024 GB，到期日同 VPS
  2. 子账号：<如 user1 100GB、user2 150GB，到期日同 VPS>
- 是否开启 tmux ops 同屏实时围观：是
```

</details>

---

### 方式三：安装为本地 Agent Skill（一劳永逸）

仓库根目录已内置标准 [`SKILL.md`](SKILL.md)，克隆到全局技能目录一次即可长期复用：

```powershell
# Windows (Antigravity)
git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git "$env:USERPROFILE\.gemini\config\skills\vps-sui-deploy"
```

```bash
# macOS / Linux
git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git ~/.gemini/config/skills/vps-sui-deploy
```

以后换新 VPS 只需对 AI 说一句：**“用 `vps-sui-deploy` 技能帮我部署 `<IP>`”**。

---

## 🎯 为什么选这套方案？

市面上多数脚本只解决“能连上”，本套件把真实长期运维中的高频痛点全部做成了**确定性工程兜底**：

| 核心痛点 | 传统手工 / 通用脚本 | 本套件的工程解法 |
|---|---|---|
| **跨境晚高峰高丢包卡顿** | 单一 TCP 协议遇丢包重传降速，实测网页延迟常飙升至 `800–1800 ms` | **HY2（UDP 8443）为主 + VLESS Reality（TCP 443）兜底**：20% 丢包下 HY2 稳在 `270–350 ms`，UDP 受限时一键切 TCP |
| **订阅路径枚举与账号隔离** | 默认 `/sub/<name>` 易被扫描器探测或路径枚举 | **随机订阅前缀 `/s_<8位>/` + 16 位高熵随机 Token**（`32¹⁶` 搜索空间），可读名称仅保存在后台备注字段 |
| **精细化分流与带宽节约** | 裸节点缺少分流规则，本地/国内流量易误走海外代理，既增延迟又耗额度 | 内置定制 **Clash 订阅模板**（`AI-ISP` 专用分流 + `GEOSITE,cn` / `GEOIP,CN` 直连 + `all` 自动展开），多端导入即生效 |
| **后台明文传输与公网扫描** | 默认 `http://IP:2095/app/` 暴露公网，弱密码易被扫描爆破或嗅探 | 面板自动启用 **HTTPS + 随机路径 `/p_<10位>/` + 20 位强密码 + 120 分钟会话超时**，同时订阅端口保持 HTTP 保证无域名客户端免报错 |
| **1 GiB 小内存长期稳定性** | 无 Swap、系统日志膨胀、Go GC 回收滞后易触发 OOM | **1 GB Swap** + **`journald` 限额（16M/30M）** + 升级不覆盖的 systemd drop-in **`GOMEMLIMIT=384MiB`** |
| **移动端订阅信息误报红字** | `total=0` / `expire=0` 在 Karing 等客户端易被显示为红色 `0 B / 1970/1/1` | 默认为各账号配置**明确配额与 VPS 到期日**，客户端直观呈现剩余额度且无误报 |
| **多端职责混乱与受限网管理断连** | 全局脚本硬编码节点会覆写订阅；受限网络常拦截直连非标 SSH / HTTPS 面板端口 | Windows 全局脚本坚持**纯规则叠加零硬编码**，仅保留订阅端口直连，**SSH 与 HTTPS 面板自动走代理穿墙抗丢包** |
| **远程命令执行不透明** | 后台命令行像黑盒，难以实时核查 | 内置 **`tmux ops` 持久化共享终端**，随时 `tmux attach -t ops` 实时同屏查看并可随时接管 |

---

## 🏗️ 系统架构

```mermaid
flowchart LR
    subgraph Clients["多端客户端（职责分离）"]
        Win["Windows · Clash Verge\n(订阅 + 纯规则叠加脚本)"]
        iOS["iOS · Clash Mi / Karing\n(直接导入 Clash 订阅)"]
        SubAcc["子账号设备\n(独立 Token 与流量配额)"]
    end

    subgraph Routing["客户端分流策略"]
        AI["AI-ISP 组\nClaude / ChatGPT / Gemini"]
        Proxy["Proxy 组\n海外访问 / SSH & 面板穿墙"]
        Direct["DIRECT 直连\n国内网站 / 局域网 / 内网"]
    end

    subgraph VPS["VPS · Debian 12/13 (1 GiB 友好 · UFW 5 端口放行)"]
        HY2["Hysteria 2 · UDP 8443\n主力抗丢包 · 自签证书 + SHA256 指纹"]
        VLESS["VLESS + Reality · TCP 443\n蜂窝兜底 · 伪装 www.apple.com"]
        Panel["s-ui HTTPS 面板 · TCP 2095\n随机路径 / 强密码 / 120m 超时"]
        Sub["s-ui 订阅服务 · TCP 2096\n随机前缀 / 高熵 Token / Clash YAML"]
        Ops["tmux ops + Swap 1GB\njournald 限额 + GOMEMLIMIT=384M"]
    end

    Win --> Routing
    iOS --> Routing
    SubAcc --> Routing
    AI --> HY2
    Proxy --> HY2
    Proxy -.->|UDP 受限时切换| VLESS
    Clients -.->|直连刷新订阅| Sub
```

---

## 📶 网络与协议选择

客户端中 **`Proxy`** 与 **`AI-ISP`** 两个代理组按当前网络按需选择即可：

| 网络环境 | 推荐节点 | 说明 |
|---|---|---|
| **有线网** | **`<前缀>-HY2`** | 宽带通常不限 UDP，高丢包线路下网页实测延迟约 `280–350 ms` |
| **WiFi** | **`<前缀>-HY2`** | 延迟低、流式输出与视频加载更稳 |
| **流量（4G/5G）** | 先用 **`HY2`**，卡顿切 **`VLESS`** | 移动蜂窝晚高峰偶尔对 UDP 限速，TCP 443 Reality 极难被拦截 |

---

## 📁 目录结构与分阶段手册

```text
vps-sui-deploy-kit/
├── deploy.sh                          # 【无 AI 懒人入口】交互式一键部署与自动验收脚本
├── SKILL.md                           # 【AI 技能入口】标准 Agent Skill 定义、安全红线与验收门禁
├── scripts/                           # 模块化脚本（均通过 bash -n / py_compile，强制 LF 换行）
│   ├── 01_vps_init.sh                 #   BBR + fq、1 GB Swap、journald 限额、tmux ops 会话
│   ├── 02_install_sui.sh              #   安全安装 s-ui（热切模式防误杀现有手工 sing-box）
│   ├── 03_configure_sui_api.py        #   s-ui API 全自动编排（证书/Reality/双入站/多用户/HTTPS 加固）
│   └── 04_harden_ufw_and_mem.sh       #   UFW 5 端口最小放行（先放行 SSH 防锁死）+ GOMEMLIMIT drop-in
├── templates/                         # 100% 脱敏模板
│   ├── clash-sub-template.yaml        #   s-ui「设置 -> Clash 订阅」分流模板
│   └── clash-verge-global-script.js   #   Windows Clash Verge 纯规则叠加脚本模板
└── docs/                              # 分阶段深度手册与避坑圣经
    ├── 01-vps-bootstrap-and-sui.md    #   VPS 初始化、tmux 同屏围观、全新安装 vs 零中断热切换
    ├── 02-protocols-and-users.md      #   双协议原理、高熵多用户隔离与 Clash 模板自动展开
    ├── 03-security-and-tuning.md      #   面板 HTTPS/隐蔽路径、UFW 防火墙、1 GiB 内存排障常识
    ├── 04-client-setup-and-ops.md     #   Windows / iOS 多端配置与网页日常运维
    └── 05-ai-pitfalls-and-gates.md    #   实战踩过的 11 个真实坑点与 6 项交付验收门禁
```

---

## ❓ 常见问题 (FAQ)

<details>
<summary><b>1. 首次打开 HTTPS 管理面板时浏览器提示「不安全 / 证书风险」正常吗？</b></summary>

**完全正常。** 面板 `2095` 端口复用了自签 ECDSA 证书加密浏览器到服务器之间的登录密码传输（防止在公共网络被明文嗅探），点 **「高级 → 继续前往」** 即可。订阅端口 `2096` 特意保持 HTTP，确保手机和电脑客户端在无域名环境下直接拉取订阅不报证书错。

</details>

<details>
<summary><b>2. 在 s-ui 网页后台哪里查看/修改 Clash 分流规则？改管理员密码会影响订阅吗？</b></summary>

- **查看/修改客户端分流规则**：点左侧最底部齿轮 **「设置」→ 顶部最右「Clash 订阅」** 标签页（左侧「路由」菜单仅管服务端内部转发，不是客户端规则）。
- **修改管理员密码**：在左侧 **「管理员」** 修改，**完全不影响**已有的用户订阅链接与代理连接。

</details>

<details>
<summary><b>3. 为什么云商面板显示 1 GiB 内存占了 70%+？</b></summary>

宿主机面板通常把 Linux 的**磁盘读缓存（`buff/cache`）**算进“已用内存”。请在 VPS 里看 `free -h` 的 **`available`（立即可用内存）** 与 **`Swap used`**：经本套件调优后，真实进程占用约 `290–320 MiB`，立即可用 `650+ MiB`（`s-ui` 仅占 `65–90 MiB`），且有 `1 GB Swap` + `GOMEMLIMIT=384MiB` 双重保护。

</details>

<details>
<summary><b>4. 多用户订阅如何隔离、分发与轮换？</b></summary>

在左侧 **「用户管理」** 点击该行的 **二维码（QrCode）图标 →「订阅」→ 向下滚动点「Clash 订阅」** 即可一键复制带 `?format=clash` 的专属链接。因为订阅前缀与每个用户名称均为高熵随机字符串，各账号完全隔离且不可枚举；若链接不慎泄露，在后台重新随机生成该用户名称即可令旧链接立即作废。

</details>

---

## 🔒 安全与合规声明

- 本仓库 **100% 脱敏**，不包含任何真实 IP、密钥、证书或订阅 Token，所有凭据均在部署时现场随机生成。
- 请务必妥善离线保存生成的面板凭据与主订阅链接，勿上传至公开仓库。
- 本项目仅用于合法合规的个人网络工程学习、跨区开发工具访问与私有基础设施运维，请遵守当地及服务器所在地法律法规。

## 📄 License

基于 [MIT License](LICENSE) 开源。如果这套方案帮你省下了折腾时间，欢迎点一颗 ⭐ Star！
