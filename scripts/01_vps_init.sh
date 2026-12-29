#!/usr/bin/env bash
# ==============================================================================
# 01_vps_init.sh — Sui-Kit · VPS 基础环境初始化（Debian 12 / 13 & Ubuntu 22.04+ 通用）
# 功能：
#   1. 开启 BBR + fq 拥塞控制，并调优 QUIC/HY2 16 MiB UDP 内核缓冲与 5G TCP MTU 探测
#   2. 为小内存 VPS 创建并持久化 1 GB Swap（vm.swappiness=10）
#   3. 限制 systemd-journald 内存与磁盘占用（避免长期运行膨胀）
#   4. 安装基础工具与 tmux，创建 ops 同屏可视化运维会话
#
# 用法：
#   bash 01_vps_init.sh [SWAP_SIZE_MB]   # 默认 1024（设为 0 跳过 Swap）
# ==============================================================================
set -euo pipefail

SWAP_MB="${1:-1024}"
export DEBIAN_FRONTEND=noninteractive

echo ">>> [1/4] 配置 BBR + fq 与 QUIC/HY2 内核网络调优"
cat << 'EOF' > /etc/sysctl.d/99-proxy-tuning.conf
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
net.core.rmem_max = 16777216
net.core.wmem_max = 16777216
net.core.rmem_default = 262144
net.core.wmem_default = 262144
net.ipv4.tcp_mtu_probing = 1
net.ipv4.tcp_fastopen = 3
EOF
sysctl -p /etc/sysctl.d/99-proxy-tuning.conf >/dev/null
echo "    tcp_congestion_control=$(sysctl -n net.ipv4.tcp_congestion_control)"
echo "    default_qdisc=$(sysctl -n net.core.default_qdisc)"
echo "    rmem_max=$(sysctl -n net.core.rmem_max) wmem_max=$(sysctl -n net.core.wmem_max) tcp_mtu_probing=$(sysctl -n net.ipv4.tcp_mtu_probing)"

echo ">>> [2/4] 检查并配置 Swap (${SWAP_MB} MiB)"
if [[ "$SWAP_MB" -gt 0 ]] && [[ ! -f /swapfile ]] && [[ -z "$(swapon --show --noheadings)" ]]; then
  fallocate -l "${SWAP_MB}M" /swapfile || dd if=/dev/zero of=/swapfile bs=1M count="$SWAP_MB" status=none
  chmod 600 /swapfile
  mkswap /swapfile >/dev/null
  swapon /swapfile
  grep -q '^/swapfile ' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
  cat << 'EOF' > /etc/sysctl.d/99-swappiness.conf
vm.swappiness = 10
EOF
  sysctl -p /etc/sysctl.d/99-swappiness.conf >/dev/null
  echo "    已启用 ${SWAP_MB} MiB Swap"
else
  echo "    已存在 Swap 或显式跳过"
fi

echo ">>> [3/4] 限制 systemd-journald 日志内存与磁盘上限"
mkdir -p /etc/systemd/journald.conf.d
cat << 'EOF' > /etc/systemd/journald.conf.d/size-limit.conf
[Journal]
SystemMaxUse=30M
RuntimeMaxUse=16M
MaxRetentionSec=14day
EOF
systemctl restart systemd-journald
journalctl --vacuum-size=20M >/dev/null 2>&1 || true

echo ">>> [4/4] 安装基础工具与 tmux，初始化 ops 共享会话"
apt-get update -qq
apt-get install -y -qq curl wget tar openssl python3 tmux

cat << 'EOF' > /root/.tmux.conf
set -g mouse on
set -g history-limit 20000
set -g status-bg colour235
set -g status-fg colour136
set -g status-right " %H:%M | VPS Ops "
EOF

tmux has-session -t ops 2>/dev/null || tmux new-session -d -s ops
tmux source-file /root/.tmux.conf
tmux send-keys -t ops "clear && echo '=== tmux ops 共享会话已就绪 ==='" C-m

echo "=== 初始化完成 ==="
free -h
swapon --show
tmux ls
