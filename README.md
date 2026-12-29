<p align="center">
  <img src="assets/logo.svg" width="88" alt="Sui-Kit">
</p>

<h1 align="center">Sui-Kit</h1>

<p align="center">
  <a href="./LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue.svg" alt="License: MIT"></a>
  <a href="#快速开始"><img src="https://img.shields.io/badge/OS-Debian%2012%2F13%20%7C%20Ubuntu%2022.04%2B-orange.svg" alt="OS"></a>
  <a href="https://github.com/alireza0/s-ui"><img src="https://img.shields.io/badge/Core-s--ui%20%2B%20sing--box-brightgreen.svg" alt="Core"></a>
  <a href="#核心特性"><img src="https://img.shields.io/badge/Protocols-Hysteria%202%20%2B%20VLESS%20Reality-purple.svg" alt="Protocols"></a>
  <a href="./SKILL.md"><img src="https://img.shields.io/badge/AI%20Ready-Agent%20Skill-0ea5e9.svg" alt="Agent Skill"></a>
</p>

<p align="center">
  简体中文 · <a href="./README.en.md">English</a>
</p>

Sui-Kit 是一套面向个人海外 VPS 的 `s-ui` 自动化部署与分流套件。只需一台基础的 **1 GB 内存服务器**（免域名），1–2 分钟即可部署 Hysteria 2 与 VLESS Reality 双协议专属节点，支持扫码即用与多用户子账号限额管理。

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/arch-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/arch-light.svg">
    <img src="assets/arch-light.svg" alt="Sui-Kit 系统架构">
  </picture>
</p>

***

## 项目缘起

**搭建一套稳定的专属代理，不该耗费一整天去折腾服务器和手写规则。**

无论是跨区开发，还是日常使用 Claude、ChatGPT、Gemini 等 AI 工具，常见方案各有明显短板：

- **第三方共享机场：** 晚高峰拥挤卡顿，且大量用户共用出口 IP，极易触发 AI 账号降智或封号风控。
- **传统一键脚本：** 通常只解决“能连上”，缺少抗 5G 限速、防 DNS 泄露、内存保护与面板安全加固，长期运行隐患较多。
- **纯手工配置：** 证书、防火墙、Clash 分流与多端同步步骤繁琐，换一台服务器又要从头再来。

于是有了 **Sui-Kit**。它把真实运维中踩过的 15 个暗坑沉淀为可复现的自动化脚本与 AI 技能：免域名、1 GB 内存稳跑、默认防 DNS 泄露，既支持一行命令快速部署，也能交给 AI 完成零中断迁移。

*Deploy once, stay fast and private.*

***

## 快速开始

> **前期准备**：一台装有 **Debian 12/13** 或 **Ubuntu 22.04+** 的海外 VPS（1 GB 内存即可，无需域名），备好公网 IP 与 `root` 登录权限。

### 方式一：一行脚本部署

SSH 登录服务器后直接运行，全程回车采用默认值即可在 1–2 分钟内完成部署与自检：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/XDFAAA/Sui-Kit/main/deploy.sh)
```

### 方式二：交给 AI 全自动部署

在 **Antigravity、Claude Code、Codex** 等支持终端的 AI 工具中，直接发送本仓库链接并填入你的 VPS 参数。即使当前对话正依赖该服务器的旧代理，AI 也会按 [SKILL.md](./SKILL.md) 执行**双活热切换**，全程不断网。

<details>
<summary>展开 AI 一键部署提示词模板</summary>

```text
请先完整阅读 https://github.com/XDFAAA/Sui-Kit 中的 SKILL.md 与 docs/05-ai-pitfalls-and-gates.md，严格按安全红线与 6 项验收门禁帮我部署 Sui-Kit：

- 公网 IP：<填写 VPS 公网 IP>
- SSH 端口：<如 22>
- 部署模式：<全新直装 / 旧代理零中断热切>
- 节点前缀：<如 MyVPS-US>
- VPS 月流量与到期日：<如 1024 GB / 2027-01-21>
- 账号清单：主账号 me（1024 GB）；子账号 <按需填写>
- 开启 tmux ops 同屏围观：是
```

</details>

### 方式三：安装为本地 AI 技能

克隆到本地技能目录后，以后换新服务器只需对 AI 说一句“用 `sui-kit` 技能部署 `<IP>`”：

```powershell
# Windows (Antigravity)
git clone https://github.com/XDFAAA/Sui-Kit.git "$env:USERPROFILE\.gemini\config\skills\sui-kit"
```

```bash
# macOS / Linux
git clone https://github.com/XDFAAA/Sui-Kit.git ~/.gemini/config/skills/sui-kit
```

***

## 核心特性

- **双协议与自动容灾：** 主通道采用 Hysteria 2（`UDP 8443` + Salamander 混淆 + 16 MiB 缓冲 + 自适应 BBR），遇网络波动超时 3 秒自动切换至 VLESS Reality（`TCP 443`）兜底，恢复后自动切回。
- **免域名与小内存友好：** 自签指纹与 Reality 方案无需购买域名；内置 1 GB Swap、`journald` 日志限额与 `GOMEMLIMIT=384MiB`，1 GB 内存 VPS 可长期平稳运行。
- **多用户子账号隔离：** 随机订阅前缀加 16 位高熵随机 Token，各账号互不可猜解；中文面板可按人设置流量限额与到期日，直接扫码导入。
- **开箱即用的防 DNS 泄露：** 订阅模板默认启用 `respect-rules`、海外加密 DoH、域名嗅探与国内免假 IP（`geosite:cn`），国内软件不卡顿，显著降低 AI 风控风险。
- **安全加固与无损换机：** 自动启用独立证书 HTTPS 面板、随机路径、20 位强密码与 UFW 最小端口放行；配套加密热备脚本，换新服务器时现有子账号无需更换订阅链接。

***

## 客户端使用

导入部署完成后输出的 `?format=clash` 订阅链接即可使用：

- **推荐客户端：** 桌面端推荐 **Clash Verge**，iOS 推荐 **Clash Mi** / **Stash**，全平台亦可使用 **Karing**。
- **日常选路：** 将 `Proxy` 与 `AI-ISP` 策略组保持在 **`Auto-Fallback`** 即可自动选路，无需手动切换节点。

***

## DNS 防护与配置体检

服务端一键部署已自动注入防 DNS 泄露模板（`respect-rules`、海外加密 DoH、`sniffer` 与 `geosite:cn` 国内免假 IP），配合全局扩展脚本拦截海外 `UDP:443`（QUIC）防止网页卡顿。Windows 客户端只需完成一次 TUN 设置（`any:53,tcp://any:53`）并关闭浏览器安全 DNS（双网卡另关闭 SMHNR），即可彻底堵死旁路泄露。

项目内置两套 Windows 一键验收与防风控脚本，部署完成后可直接运行验证配置是否全部到位：

```powershell
# 1. DNS 防泄露一键体检（双网卡办公电脑可加 -DisableSMHNR 一键关闭 SMHNR）
powershell -ExecutionPolicy Bypass -File .\scripts\win_dns_leak_guard.ps1 -Check

# 2. 7 大维度 20+ 项代理全量配置体检（兼容自建节点与第三方共享机场）
powershell -ExecutionPolicy Bypass -File .\scripts\win_claude_proxy_guard.ps1 -Check

# 3. 2 秒预检安全启动 Claude（防忘开代理 / 防误踩禁区；-EnableKillSwitch 可开系统级防裸连物理锁）
powershell -ExecutionPolicy Bypass -File .\scripts\win_claude_proxy_guard.ps1 -LaunchClaude -AllowSharedAirport
```

详细操作说明已拆分为 3 篇独立手册：[实操配置清单](./docs/dns-checklist.md) · [原理与模板解析](./docs/dns-principles.md) · [体检脚本与 AI 防封指南](./docs/audit-and-ai-safety.md)。

***

## 进阶文档

完整的部署细节、DNS 防泄露指南与 15 条实战避坑记录均整理至 [`docs/`](./docs/README.md)：

| 文档 | 内容摘要 |
| --- | --- |
| [01 · 初始化与安装](./docs/01-vps-bootstrap-and-sui.md) | 系统内核调优、`tmux` 同屏围观、全新安装与零中断双活热切换 |
| [02 · 协议与多用户](./docs/02-protocols-and-users.md) | HY2 / Reality 参数原理、Salamander 混淆与高熵防串号设计 |
| [03 · 加固与排障](./docs/03-security-and-tuning.md) | 独立证书 HTTPS 面板、UFW 防火墙、1 GB 内存监控与常见排障 |
| [04 · 客户端与运维](./docs/04-client-setup-and-ops.md) | Clash Verge / Clash Mi / Karing 导入配置与日常运维 |
| [05 · 避坑与门禁](./docs/05-ai-pitfalls-and-gates.md) | 实战踩过的 15 个高频暗坑与 6 项自动化交付验收门禁 |
| [DNS 防泄露实操清单](./docs/dns-checklist.md) | 4 步快速自查、单/双网卡 Windows 配置、浏览器设置与 QUIC 防卡顿 |
| [DNS 原理与模板解析](./docs/dns-principles.md) | 零基础大白话讲透 DNS / DoH / 泄露机制与订阅模板逐块拆解 |
| [体检脚本与 AI 防封](./docs/audit-and-ai-safety.md) | 两个 Windows 检测/守护脚本完整用法、NRPT 防裸连锁与换机搬家 |

其他入口：[脚本说明 (scripts)](./scripts/README.md) · [模板说明 (templates)](./templates/README.md) · [AI 技能规范 (SKILL.md)](./SKILL.md) · [版本更新记录 (CHANGELOG.md)](./CHANGELOG.md)

<details>
<summary>展开查看项目文件与脚本说明</summary>

| 文件 | 用途 |
| --- | --- |
| `deploy.sh` | 一键交互式部署与自检入口 |
| `SKILL.md` | AI 自动部署技能定义与验收门禁 |
| `scripts/01_vps_init.sh` | VPS 初始化（BBR / UDP 缓冲 / Swap / tmux） |
| `scripts/02_install_sui.sh` | 安装 `s-ui` 面板（支持热切共存与锁版本） |
| `scripts/03_configure_sui_api.py` | API 自动建证书、双协议、子账号与 HTTPS 加固 |
| `scripts/04_harden_ufw_and_mem.sh` | UFW 最小端口放行与内存保护 |
| `scripts/05_backup_restore.sh` | 加密备份与换机免换订阅搬家 |
| `scripts/win_dns_leak_guard.ps1` | Windows DNS 泄露体检与 SMHNR 开关 |
| `scripts/win_claude_proxy_guard.ps1` | 全量配置体检、Claude 安全启动与防裸连锁 |
| `templates/clash-sub-template.yaml` | `s-ui` 服务端 Clash 分流与防泄露模板 |
| `templates/clash-verge-global-script.js` | Clash Verge 纯规则叠加与海外 QUIC 拦截脚本 |

</details>

***

## 开源许可与声明

本仓库 **100% 脱敏**，不包含任何真实 IP、密钥、证书或订阅 Token，所有凭据均在部署时现场随机生成，请妥善离线保管。

本项目基于 [MIT License](./LICENSE) 开源，仅用于合法合规的个人网络工程学习与私有基础设施运维，请遵守当地及服务器所在地法律法规。
