<div align="center">

# VPS `s-ui` 双协议代理与多端分流一键部署套件

**1–2 分钟从零落地生产级 Hysteria 2 + VLESS Reality 双协议代理、防串号多用户 Clash 分流与全套安全加固**

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![OS](https://img.shields.io/badge/OS-Debian%2012%2F13%20%7C%20Ubuntu%2022.04%2B-orange.svg)](#快速开始三种使用方式)
[![Core](https://img.shields.io/badge/Core-s--ui%20%2B%20sing--box-brightgreen.svg)](https://github.com/alireza0/s-ui)
[![Protocols](https://img.shields.io/badge/Protocols-Hysteria%202%20%2B%20VLESS%20Reality-purple.svg)](#为什么选这套方案)
[![AI Ready](https://img.shields.io/badge/AI%20Ready-Agent%20Skill%20%2F%20MCP-0ea5e9.svg)](SKILL.md)

[快速开始](#-快速开始三种使用方式) · [为什么选这套方案](#-为什么选这套方案) · [系统架构](#-系统架构) · [场景选节点](#-场景选节点速查) · [目录与文档](#-目录结构与分阶段手册) · [常见问题](#-常见问题-faq)

</div>

---

> 买了一台原生 ISP / 干净 IP 的小内存 VPS，想稳定用 Claude、ChatGPT、Gemini，又想安全分享给两三个朋友、按人统计流量、一键停用，还不想被国内 App 绕道偷跑流量？
>
> **本套件把一整套真实生产踩坑后的最佳实践打包成「无 AI 懒人一键脚本 + AI 全自动编排 + 标准 Agent Skill」三种入口**，无论你是纯手动部署还是交给 AI 代劳，都能几分钟稳妥上线。

---

## ⚡ 快速开始：三种使用方式

先按你的习惯对号入座：

| 使用方式 | 适用人群与场景 | 亮点 |
|---|---|---|
| **方式一：无 AI 懒人一键脚本** | 拿到一台全新 Debian/Ubuntu VPS，想直接跑完上线 | 单行命令、自动探测 IP 与 SSH 端口、一路回车 1–2 分钟全配齐 |
| **方式二：直接丢给 AI 全自动部署** | 有 Antigravity / Claude Code / Codex 等 AI 助手 | 支持**全新安装**，也支持**旧节点 0 秒断网双活热切换**与 `tmux` 同屏围观 |
| **方式三：安装为 Agent Skill** | 经常换机、重装或帮朋友搭节点 | 一次安装，以后一句话唤醒 AI 严格按红线与门禁交付 |

---

### 方式一：没有 AI 也能用（全新 VPS 懒人一键部署）

用 `root` 登录一台全新的 Debian 12/13 或 Ubuntu 22.04+ 服务器，直接运行：

```bash
# 单行直跑（自动拉取配套脚本与 Clash 模板，交互式问答一路回车即可）
bash <(curl -fsSL https://raw.githubusercontent.com/XDFAAA/vps-sui-deploy-kit/main/deploy.sh)
```

或者先克隆再运行：

```bash
git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git
cd vps-sui-deploy-kit && ./deploy.sh
```

> **全自动覆盖内容**：开启 `BBR + fq` → 配置 `1 GB Swap` → 限制 `journald` 日志内存 → 安装 `tmux` 建 `ops` 会话 → 安装 `s-ui` → 自动签发自签 HY2 证书与全新 Reality X25519 密钥对 → 写入 Clash 国内直连 + AI 分流模板 → 创建防串号随机 Token 多用户 → 开启 HTTPS 隐蔽路径面板与 20 位强密码 → 配置 UFW 5 端口防火墙与 `GOMEMLIMIT=384MiB` → 自动实测验收并打印交付卡片。

---

### 方式二：直接丢给 AI 全自动部署（支持旧代理零中断热切换）

如果你正在使用 Antigravity、Claude Code 等支持终端操作的 AI 助手，把本仓库链接或目录路径连同下面这段提示词发给 AI 即可。哪怕你**正在通过目标 VPS 的旧代理和 AI 对话**，AI 也会自动走「临时端口双活热切换」流程，**全程不断网**。

<details>
<summary><b>📋 点击展开：复制给 AI 的一键部署提示词模板</b></summary>

```text
请先完整阅读 https://github.com/XDFAAA/vps-sui-deploy-kit（或本地 vps-sui-deploy-kit 目录）中的 SKILL.md 与 docs/05-ai-pitfalls-and-gates.md，严格按其中的安全红线与 6 项验收门禁，帮我部署这套 VPS s-ui 双协议代理与多端分流体系。

我的 VPS 参数：
- 公网 IP：<填写 VPS 公网 IP>
- SSH 端口：<如 22 或 30022>
- 部署模式：<全新 VPS 直装 / 已有旧代理需零中断双活热切>
- 节点名称前缀：<如 ISP-SaltLake>
- 端口规划：HY2 UDP 8443 / VLESS TCP 443 / 面板 TCP 2095 / 订阅 TCP 2096
- 伪装域名：HY2 SNI = bing.com / Reality = www.apple.com
- VPS 月流量与到期日：<如 1024 GB / 2027-01-21>
- 需创建用户：
  1. 主账号（me）：1024 GB，到期日同 VPS
  2. 朋友账号：<如 friend1 100GB、friend2 150GB，到期日同 VPS>
- 是否开启 tmux ops 同屏实时围观：是
```

</details>

---

### 方式三：安装为本地 Agent Skill（一劳永逸）

仓库根目录已内置符合规范的 [`SKILL.md`](SKILL.md)。克隆到本地 Agent 的全局技能目录即可永久启用：

```powershell
# Windows (Antigravity)
git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git "$env:USERPROFILE\.gemini\config\skills\vps-sui-deploy"
```

```bash
# macOS / Linux
git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git ~/.gemini/config/skills/vps-sui-deploy
```

安装完成后，以后换新 VPS 只需对 AI 说一句：**“用 `vps-sui-deploy` 技能帮我部署这台新机器 `<IP>`”**。

---

## 🎯 为什么选这套方案？

市面上常见的一键脚本往往只管“装上能连”，真到日常多端使用和分享朋友时处处是坑。本套件针对每一个高频痛点都做了**确定性工程兜底**：

| 常见痛点 | 传统手工 / 通用脚本现状 | 本套件的工程解法 |
|---|---|---|
| **跨境晚高峰 20% 丢包卡死** | 单协议 VLESS TCP 丢包降速，实测网页延迟飙到 `800–1800 ms` | **HY2（UDP 8443）为主 + VLESS Reality（TCP 443）兜底**：高丢包下 HY2 稳在 `270–350 ms`，蜂窝限 UDP 时秒切 VLESS |
| **朋友猜 URL 白嫖无限流量** | `s-ui` 默认 `/sub/me`、`/sub/friend1`，改个后缀就能串号 | **随机订阅前缀 `/s_<8位>/` + 16 位高熵随机用户 Token**（$32^{16}$ 空间），人类称呼只写备注 |
| **朋友导入后国内流量绕道美国** | 只发裸节点链接，抖音/微信全走 VPS，月流量几天耗光 | 内置定制 **Clash 模板**（`AI-ISP` 分流 + `GEOSITE,cn` / `GEOIP,CN` 直连 + `all` 自动展开），导入即用 |
| **面板明文登录 / 被全网扫爆** | 默认 `http://IP:2095/app/` 暴露公网，弱密码易被嗅探 | 面板自动启用 **HTTPS + 随机路径 `/p_<10位>/` + 20 位强密码 + 120 分钟会话超时**，同时订阅端口保持 HTTP 免证书报错 |
| **1 GiB 小鸡跑久了 OOM 崩掉** | 无 Swap、日志缓存膨胀、Go 内存不及时回收 | 自动配 **1 GB Swap** + **`journald` 限额（16M/30M）** + systemd drop-in **`GOMEMLIMIT=384MiB`**（升级不覆盖） |
| **Karing 等手机端标红报错** | 无限流量/永不过期返回 `0`，客户端误显示红字 `0 B / 1970/1/1` | 默认为主账号与朋友配置**套餐真实流量 + VPS 到期日**，客户端直观显示剩余额度且不标红 |
| **企业网拦截直连 SSH / 改节点冲突** | 全局脚本硬编码旧密码覆写订阅；直连非标 SSH 被公司墙拦截 | Windows 全局脚本**纯规则叠加零硬编码**，并通过 `AND` 规则实现 **SSH 走代理穿墙、面板/订阅直连** |
| **AI 远程操作像黑盒** | 代理在后台敲命令，心里不踏实 | 内置 **`tmux ops` 共享终端**，随时 `tmux attach -t ops` 像看直播一样同屏围观，随时可接管或 `Ctrl+C` |

---

## 🏗️ 系统架构

```mermaid
flowchart LR
    subgraph Clients["多端客户端（职责分离）"]
        Win["Windows · Clash Verge\n(订阅 + 纯规则叠加脚本)"]
        iOS["iOS · Clash Mi / Karing\n(直接导入 Clash 订阅)"]
        Friend["朋友设备 · 独立配额\n(各自随机 Token 订阅)"]
    end

    subgraph Routing["客户端分流策略"]
        AI["AI-ISP 组\nClaude / ChatGPT / Gemini"]
        Proxy["Proxy 组\n海外访问 & VPS SSH 穿墙"]
        Direct["DIRECT 直连\n国内网站 / 局域网 / 公司内网"]
    end

    subgraph VPS["VPS · Debian 12/13 (1 GiB 友好 · UFW 5 端口放行)"]
        HY2["Hysteria 2 · UDP 8443\n主力抗丢包 · 自签证书 + SHA256 指纹"]
        VLESS["VLESS + Reality · TCP 443\n移动蜂窝兜底 · 伪装 www.apple.com"]
        Panel["s-ui HTTPS 面板 · TCP 2095\n随机路径 / 强密码 / 120m 超时"]
        Sub["s-ui 订阅服务 · TCP 2096\n随机前缀 / 高熵 Token / Clash YAML"]
        Ops["tmux ops + Swap 1GB\njournald 限额 + GOMEMLIMIT=384M"]
    end

    Win --> Routing
    iOS --> Routing
    Friend --> Routing
    AI --> HY2
    Proxy --> HY2
    Proxy -.->|蜂窝限 UDP 时切换| VLESS
    Win -.->|管理面板与订阅直连| Panel
    Clients -.->|定期刷新订阅| Sub
```

---

## 📶 场景选节点速查

部署完成后，在客户端将 **`Proxy`** 与 **`AI-ISP`** 两个代理组按当前网络选择即可：

| 网络环境 | 推荐节点 | 原因 |
|---|---|---|
| **公司有线网 / 宿舍 WiFi** | **`<前缀>-HY2`**（主力） | 宽带通常不限 UDP，高丢包线路下网页实测延迟仅 ~280–350 ms |
| **外出移动蜂窝流量（4G/5G）** | 先用 **`HY2`**，卡顿切 **`VLESS`** | 蜂窝网晚高峰偶尔对 UDP 限速，VLESS Reality TCP 443 几乎不被拦截 |

---

## 📁 目录结构与分阶段手册

```text
vps-sui-deploy-kit/
├── deploy.sh                          # 【无 AI 懒人入口】交互式一键部署与验收总控脚本
├── SKILL.md                           # 【AI 技能入口】标准 Agent Skill 定义、安全红线与验收门禁
├── scripts/                           # 可独立复用的模块化脚本（全部通过 bash -n / py_compile）
│   ├── 01_vps_init.sh                 #   BBR + fq、1 GB Swap、journald 限额、tmux ops 会话
│   ├── 02_install_sui.sh              #   安全安装 s-ui（热切模式防误杀现有手工 sing-box）
│   ├── 03_configure_sui_api.py        #   s-ui API 全自动编排（证书/Reality/双入站/防串号用户/HTTPS 加固）
│   └── 04_harden_ufw_and_mem.sh       #   UFW 5 端口最小放行（先放行 SSH 防锁死）+ GOMEMLIMIT drop-in
├── templates/                         # 100% 脱敏模板
│   ├── clash-sub-template.yaml        #   s-ui「设置 -> Clash 订阅」分流模板
│   └── clash-verge-global-script.js   #   Windows Clash Verge 纯规则叠加脚本模板
└── docs/                              # 分阶段深度手册与避坑圣经
    ├── 01-vps-bootstrap-and-sui.md    #   VPS 初始化、tmux 同屏围观、全新安装 vs 零中断热切换
    ├── 02-protocols-and-users.md      #   双协议原理、防串号多用户、Clash 模板自动展开机制
    ├── 03-security-and-tuning.md      #   面板 HTTPS/隐蔽路径、UFW 防火墙、1 GiB 内存排障常识
    ├── 04-client-setup-and-ops.md     #   Windows / iOS 多端配置、网页日常增删朋友与复制订阅
    └── 05-ai-pitfalls-and-gates.md    #   实战踩过的 10 个真实坑点与 6 项交付验收门禁
```

---

## ❓ 常见问题 (FAQ)

<details>
<summary><b>1. 首次打开 HTTPS 管理面板时浏览器提示「不安全 / 证书风险」正常吗？</b></summary>

**完全正常。** 面板 `2095` 端口复用了自签 ECDSA 证书加密浏览器到服务器之间的登录密码传输（防止在公司网或公共 WiFi 被明文抓包），浏览器不信任自签证书就会弹提示，点 **「高级 → 继续前往」** 即可。订阅端口 `2096` 特意保持 HTTP，确保手机和电脑代理客户端无需额外信任证书也能直接拉取订阅。

</details>

<details>
<summary><b>2. 在 s-ui 网页后台哪里查看/修改 Clash 分流规则？改管理员密码会影响订阅吗？</b></summary>

- **查看/修改客户端分流规则**：在 `s-ui` 左侧点最底部齿轮 **「设置」→ 顶部最右边「Clash 订阅」** 标签页（注意不是左侧的「路由」，左侧路由只管服务器内部转发）。
- **修改管理员密码**：在左侧 **「管理员」** 里修改，**完全不影响**任何用户已有的订阅链接和代理连接。

</details>

<details>
<summary><b>3. 为什么云商面板显示 1 GiB 内存占了 70%+？会不会爆内存？</b></summary>

云商宿主机面板通常会把 Linux 的**磁盘读缓存（`buff/cache`）**算进“已用内存”。请在 VPS 里看 `free -h` 的 **`available`（立即可用内存）** 与 **`Swap used`**：经本套件优化后，真实进程占用通常仅 ~290–320 MiB，立即可用 ~650+ MiB，`s-ui` 核心仅占 ~65–90 MiB，且有 `1 GB Swap` + `GOMEMLIMIT=384MiB` 双重兜底。

</details>

<details>
<summary><b>4. 如何给朋友发链接？如何防止朋友乱改 URL 串号？</b></summary>

在 `s-ui` 左侧 **「用户管理」** 点该行操作的 **二维码（QrCode）图标 →「订阅」→ 向下滚动点「Clash 订阅」** 即可一键复制带 `?format=clash` 的专属链接。因为订阅前缀与每个用户的名称都是高熵随机字符串，朋友即使知道自己的链接也完全无法猜出主账号或其他人的链接；若链接不慎外泄，在后台把该用户「名称」重新随机生成即可令旧链接立即作废。

</details>

---

## 🔒 安全与合规声明

- 本仓库 **100% 脱敏**，不包含任何真实 IP、密码、私钥、证书或订阅 Token，所有凭据均在你的目标 VPS 上现场随机生成。
- 请务必妥善离线保存部署输出的面板凭据与主订阅链接，勿上传至公开仓库。
- 本项目仅用于合法合规的个人网络工程学习、跨区开发者工具访问与私有网络运维，请遵守所在地区及服务器所在地的法律法规。

## 📄 License

基于 [MIT License](LICENSE) 开源。如果这套方案帮你省下了几个小时的折腾时间，欢迎点一颗 ⭐ Star！
