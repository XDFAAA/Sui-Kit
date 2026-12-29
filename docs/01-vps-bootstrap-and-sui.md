# 01. VPS 基础初始化与 `s-ui` 部署（含零中断双活热切换）

> 所属项目：`Sui-Kit` · 返回 [文档目录](./README.md)

本阶段目标：打通 SSH 免密、完成 1 GiB 小内存 VPS 底层初始化与 `tmux` 可视化运维环境，并安全安装 `s-ui`。

---

## 1. 免密 SSH 接入（不向对话暴露 root 密码）

在 Windows 本机 PowerShell 检查或生成 `ed25519` 公钥后，执行一行命令将公钥推送到新 VPS（只需在本地终端输入一次 root 密码）：

```powershell
# 若尚无密钥，先生成：ssh-keygen -t ed25519 -N '""' -f "$env:USERPROFILE\.ssh\id_ed25519"
(Get-Content "$env:USERPROFILE\.ssh\id_ed25519.pub" -Raw).Trim() | ssh -p <SSH_PORT> root@<VPS_IP> "mkdir -p ~/.ssh && chmod 700 ~/.ssh && tr -d '\r' >> ~/.ssh/authorized_keys && echo '' >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys && echo DONE"
```

> **提示**：若在企业/公司有线网直连公网 SSH 遇到 `Connection timed out during banner exchange`，说明企业防火墙拦截了直连 SSH 出站。先参考 `docs/04-client-setup-and-ops.md` 给 SSH 端口配置走代理穿透，或通过云商网页 VNC 控制台执行。

---

## 2. 基础初始化与 `tmux` 同屏可视化

上传并执行 `scripts/01_vps_init.sh`（默认启用 `BBR + fq`、QUIC/HY2 `16 MiB` UDP 内核收发缓冲、`tcp_mtu_probing=1`、`tcp_fastopen=3`、`1024 MiB Swap`、`journald` 限额及 `tmux ops` 会话）：

```bash
bash 01_vps_init.sh 1024
```

### 实时围观 AI 敲命令
用户在本地任意终端执行以下命令即可接入 `ops` 同屏窗口：

```powershell
ssh -p <SSH_PORT> root@<VPS_IP> -t "tmux attach -t ops"
```

- 鼠标滚轮可直接翻看历史输出（已设 `mouse on` 与 20000 行缓冲）；
- 脱离窗口（不中断后台任务）：先按 `Ctrl + B` 松手，再按 `D`；
- AI 执行命令时通过 `tmux send-keys -t ops "<命令>" C-m` 投屏，用户可随时接管键盘或按 `Ctrl + C` 中断。

---

## 3. 安装 `s-ui` 面板（两种模式）

`s-ui`（`alireza0/s-ui` v1.7+）原生支持简体中文，并将 `sing-box` 内核编译进单个 `/usr/local/s-ui/sui` 二进制，默认监听面板 `TCP 2095` 与订阅 `TCP 2096`。

### 模式 A：全新 VPS 直装（最常见，换新机首选）
直接运行安装脚本：

```bash
PANEL_PORT=2095 SUB_PORT=2096 ALLOW_STOP_SINGBOX=1 bash 02_install_sui.sh
```

安装完成后记录输出的 `TEMP_ADMIN_USER` 与 `TEMP_ADMIN_PASS`，直接进入 `docs/02-protocols-and-users.md` 使用 `--mode fresh --harden` 一步到位。

### 模式 B：已有手工 `sing-box` 且当前对话依赖该代理（零中断双活热切换）
当没有备用机场节点、直接停用旧 `sing-box` 会导致与 AI 失联时，严格按以下 6 步实现 **0 秒断网迁移**：

1. **防误杀检查**：确认旧 `sing-box` 的 systemd unit 不在 `/etc/systemd/system/sing-box.service`（官方 `install.sh` 检测到该路径会执行 `systemctl stop sing-box`），使用 `ALLOW_STOP_SINGBOX=0 bash 02_install_sui.sh` 安装 `s-ui`，与旧 `sing-box` 共存。
2. **建临时过渡入站**：执行 `03_configure_sui_api.py --mode hot-swap-init --tmp-hy2-port 8444`（不碰旧 `8443`/`443` 端口），只建 `HY2-tmp (UDP 8444)` 与主账号。
3. **客户端切流到临时通道**：将 `s-ui` 主账号订阅导入客户端，手动将 `Proxy` 与 `AI-ISP` 均切换至 `HY2-tmp` 并测通。
4. **验流再停旧服务**：通过 `s-ui` `/app/api/load` 核实主账号 `up + down > 0`（实证流量已切入 `s-ui`）后，执行 `systemctl disable --now sing-box` 释放 `8443` 和 `443`（保留 `/etc/sing-box/hy2.crt`、`hy2.key` 与备份配置）。
5. **建正式入站并保留兜底**：在 `s-ui` 中创建正式 `HY2 (UDP 8443)` 与 `VLESS (TCP 443)` 并追加到主账号 `inbounds`（暂不删 `8444`），提醒用户先清除客户端全局脚本中的旧硬编码节点，再刷新订阅切至正式 `8443`。
6. **核实正式入站在线后删除过渡端口**：确认 `onlines` 命中正式 `HY2` 入站后，先将主账号 `inbounds` 移除 `tmp` ID，再按 tag 删除 `HY2-tmp` 入站（`object=inbounds, action=del, data='"<tag>"'`）。
