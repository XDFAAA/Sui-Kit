#!/usr/bin/env bash
# ==============================================================================
# 04_harden_ufw_and_mem.sh — UFW 最小端口防火墙 + s-ui Go 内存软上限
#
# 安全红线：
#   - 必须先放行 SSH_PORT 再启用 UFW，严防锁死服务器！
#   - 使用 systemd drop-in 设置 GOMEMLIMIT，后续 s-ui update 升级不会覆盖。
#
# 用法：
#   SSH_PORT=30022 HY2_PORT=8443 VLESS_PORT=443 PANEL_PORT=2095 SUB_PORT=2096 \
#     GOMEMLIMIT=384MiB bash 04_harden_ufw_and_mem.sh
# ==============================================================================
set -euo pipefail

SSH_PORT="${SSH_PORT:?请显式传入 SSH_PORT（如 SSH_PORT=30022），防止误锁 SSH！}"
HY2_PORT="${HY2_PORT:-8443}"
VLESS_PORT="${VLESS_PORT:-443}"
PANEL_PORT="${PANEL_PORT:-2095}"
SUB_PORT="${SUB_PORT:-2096}"
GO_MEM_LIMIT="${GOMEMLIMIT:-384MiB}"

export DEBIAN_FRONTEND=noninteractive

echo ">>> [1/3] 安装并配置 UFW 防火墙（最小暴露面）"
apt-get update -qq
apt-get install -y -qq ufw

ufw default deny incoming
ufw default allow outgoing

# 优先放行 SSH，再放行代理、面板与订阅端口
ufw allow "${SSH_PORT}/tcp" comment 'SSH'
ufw allow "${VLESS_PORT}/tcp" comment 'VLESS-Reality'
ufw allow "${HY2_PORT}/udp" comment 'Hysteria2'
ufw allow "${PANEL_PORT}/tcp" comment 's-ui-panel'
ufw allow "${SUB_PORT}/tcp" comment 's-ui-sub'

ufw --force enable
ufw status verbose

echo ">>> [2/3] 为 s-ui 配置 systemd drop-in 内存软上限 (${GO_MEM_LIMIT})"
mkdir -p /etc/systemd/system/s-ui.service.d
cat << EOF > /etc/systemd/system/s-ui.service.d/memlimit.conf
[Service]
Environment="GOMEMLIMIT=${GO_MEM_LIMIT}"
EOF

systemctl daemon-reload
systemctl restart s-ui
sleep 2

echo ">>> [3/3] 运行时核验"
echo "s-ui status: $(systemctl is-active s-ui)"
SUI_PID="$(pgrep -x sui)"
echo "s-ui PID=${SUI_PID}, env=$(tr '\0' '\n' < "/proc/${SUI_PID}/environ" | grep '^GOMEMLIMIT=' || echo 'MISSING')"
free -h
