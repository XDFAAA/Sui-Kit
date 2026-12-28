<div align="center">

# vps-sui-deploy-kit

**买一台海外 VPS / 云服务器，1–2 分钟自建专属高速代理节点——告别机场订阅、告别晚高峰卡顿与共享 IP 封号**

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![OS](https://img.shields.io/badge/OS-Debian%2012%2F13%20%7C%20Ubuntu%2022.04%2B-orange.svg)](#-3-种零门槛上手方式)
[![Core](https://img.shields.io/badge/Core-s--ui%20%2B%20sing--box-brightgreen.svg)](https://github.com/alireza0/s-ui)
[![Protocols](https://img.shields.io/badge/Protocols-Hysteria%202%20%2B%20VLESS%20Reality-purple.svg)](#-底层硬核设计给进阶用户看)
[![Agent Skill](https://img.shields.io/badge/AI%20Ready-Agent%20Skill-0ea5e9.svg)](SKILL.md)

**简体中文** | [English](README_en.md)

[核心亮点](#-核心亮点) · [零门槛上手](#-3-种零门槛上手方式) · [手机与电脑怎么选](#-手机与电脑日常怎么选) · [底层硬核设计](#-底层硬核设计给进阶用户看) · [系统架构](#-系统架构) · [目录与文档](#-目录结构与分阶段手册) · [常见问题](#-常见问题-faq) · [更新记录](CHANGELOG.md)

</div>

---

购买一台海外 VPS 或云服务器（**1 GB 内存即够用，无需域名、无需 Linux 运维经验**），运行一行命令或交给 AI，**1–2 分钟**即可部署专属高速代理节点，告别第三方机场订阅。

---

## ✨ 核心亮点

| 亮点 | 一句话说明 |
|---|---|
| 🚀 **告别机场，独享干净 IP** | 服务器只归你和亲友独享，不挤晚高峰，大幅降低 Claude / ChatGPT / Gemini 账号风控 |
| 💸 **省钱免域名，零门槛** | 最便宜的 1 GB 海外 VPS 即可长期稳跑，无需买域名、无需手动折腾证书 |
| 📱 **扫码即用，自动分流** | 自动生成 Clash 订阅与二维码，手机电脑直接导入，国内直连、海外与 AI 自动代理 |
| 🔄 **双通道自动防断流** | 内置抗 5G 限速伪装，主通道超时自动切备用通道，恢复后自动切回 |
| 👥 **中文后台，方便分享亲友** | 网页端一键创建子账号，按人限制流量与到期日，独立统计、互不串号 |
| 🤖 **小白也能轻松搞定** | 支持一行懒人脚本或交给 AI 全自动部署，自带防火墙、HTTPS 加密与防宕机优化 |

---

## ⚡ 3 种零门槛上手方式

> **前期准备**：只需购买任意一台装有 **Debian 12/13** 或 **Ubuntu 22.04+** 的海外 VPS / 云服务器，记下它的 **公网 IP** 和 **root 密码** 即可开始。

### 方式一：一键懒人脚本（不会用 AI 也能 1 分钟搞定）

用终端（Windows PowerShell / Mac 终端）`ssh root@你的服务器IP` 登录后，直接复制运行下面这一行：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/XDFAAA/vps-sui-deploy-kit/main/deploy.sh)
```

或先克隆后执行：

```bash
git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git
cd vps-sui-deploy-kit && ./deploy.sh
```

> **全程一路回车即可**：脚本会自动探测服务器 IP 与 SSH 端口，自动完成系统提速、安装中文管理面板、生成双协议高速节点、配置自动切换分流、生成你和朋友的专属订阅链接、开启防火墙与安全加固，并在最后自动做完连通性自检。

---

### 方式二：交给 AI 全自动部署（小白最省心，支持旧节点 0 秒断网迁移）

如果你在用 **Antigravity、Claude Code、Codex** 等支持执行命令的 AI 工具，直接把本仓库链接和下方模板发给 AI 即可。即使你正在用这台服务器上的旧代理与 AI 对话，AI 也会自动采用**双活热切换**，全程不断网，还支持 `tmux` 实时同屏围观。

<details>
<summary><b>📋 点击展开：发给 AI 的一键部署提示词模板（填空即用）</b></summary>

```text
请先完整阅读 https://github.com/XDFAAA/vps-sui-deploy-kit 中的 SKILL.md 与 docs/05-ai-pitfalls-and-gates.md，严格按其中的安全红线与 6 项验收门禁，帮我部署这套 VPS s-ui 双协议代理与多端分流体系。

我的 VPS 参数：
- 公网 IP：<填写 VPS 公网 IP>
- SSH 端口：<如 22 或 30022>
- 部署模式：<全新 VPS 直装 / 已有旧代理需零中断双活热切>
- 节点名称前缀：<如 MyVPS-US>
- 端口规划：HY2 UDP 8443 / VLESS TCP 443 / 面板 TCP 2095 / 订阅 TCP 2096
- 伪装域名：HY2 SNI = bing.com / Reality = www.apple.com
- VPS 月流量与到期日：<如 1024 GB / 2027-01-21>
- 需创建账号：
  1. 主账号（me）：1024 GB，到期日同 VPS
  2. 子账号：<如 friend1 100GB、friend2 150GB，到期日同 VPS>
- 是否开启 tmux ops 同屏实时围观：是
```

</details>

---

### 方式三：安装为本地 AI 技能（以后换新服务器一句话搞定）

仓库根目录已内置标准 [`SKILL.md`](SKILL.md)，克隆到本地技能目录一次即可永久复用：

```powershell
# Windows (Antigravity)
git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git "$env:USERPROFILE\.gemini\config\skills\vps-sui-deploy"
```

```bash
# macOS / Linux
git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git ~/.gemini/config/skills/vps-sui-deploy
```

以后每次换新服务器，只需要对 AI 说一句：**“用 `vps-sui-deploy` 技能帮我部署 `<服务器IP>`”**。

---

## 📱 手机与电脑日常怎么选？

导入生成的 `?format=clash` 订阅链接后（电脑推荐 **Clash Verge**，iPhone 推荐免费的 **Clash Mi** 或付费 **Stash**，也可使用 **Karing**），把 `Proxy` 和 `AI-ISP` 两个组直接选成 **`Auto-Fallback`** 即可无脑使用：

| 使用场景 | 推荐选择 | 实际体验 |
|---|---|---|
| **日常无脑推荐（所有网络）** | **`Auto-Fallback`**（自动容灾） | 默认走最快的 HY2，遇到极端网络波动超时 3 秒自动切 VLESS 不断网，恢复后自动切回 |
| **宽带 / Wi-Fi（手动）** | **`<前缀>-HY2`** | 抗丢包能力极强，延迟最低，刷网页与 AI 流式回复最丝滑 |
| **手机 4G/5G（手动兜底）** | 默认 **`HY2`**（已带混淆），极端卡顿切 **`VLESS`** | 默认内置 Salamander 流量混淆抗移动 5G 限速；VLESS TCP 443 伪装正规站点做终极兜底 |

---

## 🎯 底层硬核设计（给进阶用户看）

市面上多数一键脚本只解决“能连上”，本套件把真实长期运维中的 **15 个高频痛点与暗坑** 全部做成了确定性工程兜底：

| 常见运维痛点 | 传统手工 / 通用脚本 | 本套件的工程级解法 |
|---|---|---|
| **跨境晚高峰高丢包 & 移动 5G 限速** | 单一 TCP 丢包延迟飙到 `800–1800 ms`；裸 HY2 易被移动 5G 拦截；Brutal 虚标带宽反致丢包降速 | **HY2（UDP 8443 + `obfs: salamander` 混淆 + `16 MiB` 内核缓冲 + 自适应 BBR）为主 + VLESS Reality（TCP 443）兜底 + `Auto-Fallback` 自动容灾** |
| **订阅路径易被扫描枚举** | 默认 `/sub/<name>` 极易被猜解或撞库 | **随机订阅前缀 `/s_<8位>/` + 16 位高熵随机 Token**（`32¹⁶` 搜索空间），可读名称仅保存在后台备注字段 |
| **分流缺失导致流量偷跑、AI 串 IP 与 DNS 泄露** | 裸节点缺少规则，国内流量误走海外；或本地全用国内 DNS 触发海外域名 DNS 泄露 | 内置定制 **Clash 订阅模板**（`Auto-Fallback` + `AI-ISP` 锁死 AI + **`respect-rules` 防 DNS 泄露与 `sniffer` 嗅探** + 国内直连 + 单/双网卡 Windows 防漏指引） |
| **管理后台明文暴露公网** | 默认 `http://IP:2095/app/` 暴露公网、弱密码易被爆破 | 面板自动启用 **HTTPS + 随机路径 `/p_<10位>/` + 20 位强密码 + 120 分钟会话超时**；订阅端口保持 HTTP 保证无域名客户端免证书报错 |
| **1 GiB 小内存 VPS 长期运行易 OOM** | 无 Swap、日志膨胀、Go GC 滞后易杀进程 | **1 GB Swap** + **`journald` 限额（16M/30M）** + 升级不覆盖的 systemd drop-in **`GOMEMLIMIT=384MiB`** |
| **移动端订阅信息误报红字** | `total=0` / `expire=0` 在 Karing 等客户端显示红色 `0 B / 1970/1/1` | 默认为各账号写入**明确流量配额与 VPS 到期日**，客户端准确展示剩余流量 |
| **企业/公司双网卡与受限网断连** | 全局脚本硬编码节点会覆写订阅；公司防火墙常拦非标 SSH/面板端口 | Windows 全局脚本坚持**纯规则叠加零硬编码**，仅保留订阅端口直连，**SSH 与 HTTPS 面板自动走代理穿墙**，并附双网卡 NRPT 与 Fake-IP 排障方案 |
| **远程 AI 操作像黑盒** | 后台命令不可见，出了错不敢接手 | 内置 **`tmux ops` 共享终端**，随时 `tmux attach -t ops` 实时同屏围观并随时接管 |

---

## 🏗️ 系统架构

```mermaid
flowchart LR
    subgraph Clients["多端客户端（扫码导入 · 职责分离）"]
        Win["Windows / Mac · Clash Verge\n(订阅 + 纯规则叠加脚本)"]
        iOS["iOS / Android · Clash Mi / Stash / Karing\n(直接导入 ?format=clash 订阅)"]
        SubAcc["家人 / 朋友设备\n(独立 Token、独立配额与到期日)"]
    end

    subgraph Routing["客户端自动分流与容灾"]
        AF["Auto-Fallback 故障转移\n默认 HY2 · 超时自动切 VLESS"]
        AI["AI-ISP 组\nClaude / ChatGPT / Gemini"]
        Proxy["Proxy 组\n海外访问 / SSH & 面板穿墙"]
        Direct["DIRECT 直连\n国内网站 / 局域网 / 公司内网"]
    end

    subgraph VPS["个人 VPS · Debian 12/13 (1 GiB 友好 · UFW 最小端口放行)"]
        HY2["Hysteria 2 · UDP 8443\nSalamander 混淆 · 16MiB 缓冲 · 自签指纹"]
        VLESS["VLESS + Reality · TCP 443\n终极兜底 · 伪装 www.apple.com"]
        Panel["s-ui 中文 HTTPS 面板 · TCP 2095\n随机路径 / 20位强密码 / 120m 超时"]
        Sub["s-ui 订阅服务 · TCP 2096\n随机前缀 / 高熵 Token / Clash YAML"]
        Ops["tmux ops + Swap 1GB + BBR\njournald 限额 + GOMEMLIMIT=384M"]
    end

    Win --> Routing
    iOS --> Routing
    SubAcc --> Routing
    AI --> AF
    Proxy --> AF
    AF --> HY2
    AF -.->|超时自动容灾| VLESS
    Clients -.->|直连刷新订阅| Sub
```

---

## 📁 目录结构与分阶段手册

```text
vps-sui-deploy-kit/
├── deploy.sh                          # 【无 AI 懒人入口】交互式一键部署与自动验收脚本
├── SKILL.md                           # 【AI 技能入口】标准 Agent Skill 定义、安全红线与验收门禁
├── CHANGELOG.md                       # 完整版本更新记录
├── scripts/                           # 模块化脚本（均通过语法校验，强制 LF 换行）
│   ├── 01_vps_init.sh                 #   BBR + fq、16 MiB QUIC UDP 缓冲、MTU 探测、1 GB Swap、tmux ops
│   ├── 02_install_sui.sh              #   安全安装 s-ui（热切模式防误杀现有手工 sing-box，支持版本锁定）
│   ├── 03_configure_sui_api.py        #   s-ui API 幂等编排（Salamander/Reality/双入站/多用户/独立面板证书加固）
│   ├── 04_harden_ufw_and_mem.sh       #   UFW 最小端口放行（先放行 SSH，双向幂等端口跳跃清理）+ GOMEMLIMIT
│   ├── 05_backup_restore.sh           #   s-ui 状态加密备份与换新 VPS 一键免换订阅无缝搬家脚本
│   ├── win_claude_proxy_guard.ps1     #   Windows 全量代理配置体检 + Claude 防忘开/防串禁区安全启动守护脚本
│   └── win_dns_leak_guard.ps1         #   Windows 一键 DNS 泄露体检与双网卡 SMHNR 关闭/回滚脚本
├── templates/                         # 100% 脱敏模板
│   ├── clash-sub-template.yaml        #   s-ui「设置 -> Clash 订阅」防 DNS 泄露、嗅探与 Auto-Fallback 模板
│   └── clash-verge-global-script.js   #   Windows Clash Verge 纯规则叠加与防 DNS 泄露脚本模板
└── docs/                              # 分阶段深度手册与避坑圣经
    ├── 01-vps-bootstrap-and-sui.md    #   VPS 初始化、tmux 同屏围观、全新安装 vs 零中断热切换
    ├── 02-protocols-and-users.md      #   双协议原理、Salamander 与带宽调优、高熵多用户隔离
    ├── 03-security-and-tuning.md      #   面板 HTTPS/隐蔽路径、UFW 防火墙、1 GiB 内存排障常识
    ├── 04-client-setup-and-ops.md     #   Windows / iOS（Clash Mi / Karing）多端配置与日常运维
    ├── 05-ai-pitfalls-and-gates.md    #   实战踩过的 15 个真实坑点与 6 项交付验收门禁
    └── 06-dns-leak-protection.md      #   DNS 防泄露大白话原理、单/双网卡清单、新 VPS 一键复现与 Claude 防封指南
```

---

## ❓ 常见问题 (FAQ)

<details>
<summary><b>1. 我是纯小白，需要买域名或懂 Linux 吗？买什么配置的服务器？</b></summary>

**都不需要。** 买任意一家海外云商最基础的 **1 核 1 GB 内存**、装 **Debian 12** 或 **Ubuntu 22.04/24.04** 的 VPS 即可，不需要买域名（自签指纹 + Reality 偷取证书方案免域名），直接跑方式一的一键脚本或交给方式二的 AI 即可完成。

</details>

<details>
<summary><b>2. 首次打开 HTTPS 管理面板时浏览器提示「不安全 / 证书风险」正常吗？</b></summary>

**完全正常。** 面板 `2095` 端口使用独立签发的自签 ECDSA 证书加密浏览器到服务器之间的登录密码传输（防止在公共网络被明文嗅探，同时与 `8443` 代理端口证书解耦指纹防全网测绘关联），点 **「高级 → 继续前往」** 即可。订阅端口 `2096` 特意保持 HTTP，确保手机和电脑客户端在无域名环境下直接拉取订阅不报证书错。

</details>

<details>
<summary><b>3. 在 s-ui 网页后台哪里查看/修改 Clash 分流规则？改管理员密码会影响订阅吗？</b></summary>

- **查看/修改客户端分流规则**：点左侧最底部齿轮 **「设置」→ 顶部最右「Clash 订阅」** 标签页（左侧「路由」菜单仅管服务端内部转发，不是客户端规则）。
- **修改管理员密码**：在左侧 **「管理员」** 修改，**完全不影响**已有的用户订阅链接与代理连接。

</details>

<details>
<summary><b>4. 为什么云商面板显示 1 GiB 内存占了 70%+？</b></summary>

宿主机面板通常把 Linux 的**磁盘读缓存（`buff/cache`）**算进“已用内存”。请在 VPS 里看 `free -h` 的 **`available`（立即可用内存）** 与 **`Swap used`**：经本套件调优后，真实进程占用约 `290–320 MiB`，立即可用 `650+ MiB`（`s-ui` 仅占 `65–90 MiB`），且有 `1 GB Swap` + `GOMEMLIMIT=384MiB` 双重保护。

</details>

<details>
<summary><b>5. 多用户订阅如何隔离、分发与作废？</b></summary>

在左侧 **「用户管理」** 点击该行的 **二维码（QrCode）图标 →「订阅」→ 向下滚动点「Clash 订阅」** 即可一键复制带 `?format=clash` 的专属链接。因为订阅前缀与每个用户名称均为高熵随机字符串，各账号完全隔离且不可枚举；若链接不慎泄露，在后台重新随机生成该用户名称即可令旧链接立即作废。

</details>

<details>
<summary><b>6. 用 Claude / AI 如何彻底防止 DNS 泄露？买新 VPS 要重配吗？</b></summary>

- **买新 VPS 时 100% 自动配置服务端**：运行 `deploy.sh` 或交给 AI 部署时，已自动写入带 `respect-rules: true`、海外 DoH（`1.1.1.1`/`8.8.8.8`）与 `sniffer` 的防 DNS 泄露订阅模板。
- **客户端一次配好永久有效**：单网卡 Windows 在 Clash Verge 虚拟网卡设置中开启「严格路由」并填 `any:53,tcp://any:53`；双网卡办公电脑保持关闭「严格路由」并运行 `scripts/win_dns_leak_guard.ps1 -DisableSMHNR` 关闭 SMHNR；日常多订阅/第三方共享机场混用时，可用 `scripts/win_claude_proxy_guard.ps1` 一键全量配置体检、用 `-LaunchClaude` 作为防忘开代理/防误踩香港禁区的安全启动门禁（亦支持 `-EnableKillSwitch` 开启系统级防裸连锁）。完整原理、逐项配置与 Claude 防封指南见 [docs/06-dns-leak-protection.md](docs/06-dns-leak-protection.md)。

</details>

---

## 🔒 安全与合规声明

- 本仓库 **100% 脱敏**，不包含任何真实 IP、密钥、证书或订阅 Token，所有凭据均在部署时现场随机生成。
- 请务必妥善离线保存生成的面板凭据与主订阅链接，勿上传至公开仓库。
- 本项目仅用于合法合规的个人网络工程学习、跨区开发工具访问与私有基础设施运维，请遵守当地及服务器所在地法律法规。

## 📄 License

基于 [MIT License](LICENSE) 开源。如果这套方案帮你省下了折腾时间、摆脱了机场烦恼，欢迎点一颗 ⭐ Star！
