# Sui-Kit 文档目录

本目录收录 `Sui-Kit` 从零部署、协议调优、DNS 防泄露到一键体检与 AI 防封的完整手册，按「部署流程」与「专题指南」分为两组。

## 部署与运维手册

| 序号 | 文档 | 适用场景 |
| --- | --- | --- |
| 01 | [VPS 初始化与 s-ui 安装](./01-vps-bootstrap-and-sui.md) | BBR、UDP 缓冲、1 GB Swap、`tmux` 同屏围观、全新安装与零中断双活热切 |
| 02 | [双协议原理与多用户隔离](./02-protocols-and-users.md) | Hysteria 2（Salamander + 自适应 BBR）、VLESS Reality 与高熵随机 Token 规范 |
| 03 | [面板加固、UFW 与内存排障](./03-security-and-tuning.md) | 独立证书 HTTPS 面板、随机路径、最小端口防火墙与 1 GB 内存监控常识 |
| 04 | [多端客户端配置与运维](./04-client-setup-and-ops.md) | Clash Verge、Clash Mi、Stash、Karing 导入与日常维护 |
| 05 | [实战避坑与 6 项交付门禁](./05-ai-pitfalls-and-gates.md) | 长期运维沉淀的 15 个真实暗坑与 AI 自动交付硬验收标准 |

## DNS 防护与安全体检专题

| 文档 | 适用场景 |
| --- | --- |
| [DNS 防泄露实操配置清单](./dns-checklist.md) | 4 步快速自查、单/双网卡 Windows 配置（含 `mixed`/`MTU 1280`、关浏览器安全 DNS、海外 QUIC 拦截） |
| [DNS 防泄露原理与模板解析](./dns-principles.md) | 零基础大白话讲透 DNS/DoH/泄露机制、4 个配置角色配合与订阅模板 5 区块解析 |
| [配置体检脚本与 AI 防封指南](./audit-and-ai-safety.md) | 两个 Windows 检测/守护脚本完整用法（20+ 项体检、安全启动、NRPT 防裸连锁）与换机防封规范 |

返回 [项目主页](../README.md) · 查看 [更新记录](../CHANGELOG.md)
