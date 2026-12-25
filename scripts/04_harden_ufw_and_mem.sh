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
#
# 可选启用 Hysteria 2 端口跳跃（抗运营商单端口 UDP QoS 限流）：
#   SSH_PORT=30022 HY2_PORT=8443 HY2_HOP_RANGE=20000:50000 VLESS_PORT=443 \
#     PANEL_PORT=2095 SUB_PORT=2096 GOMEMLIMIT=384MiB bash 04_harden_ufw_and_mem.sh
# ==============================================================================
set -euo pipefail

SSH_PORT="${SSH_PORT:?请显式传入 SSH_PORT（如 SSH_PORT=30022），防止误锁 SSH！}"
HY2_PORT="${HY2_PORT:-8443}"
HY2_HOP_RANGE="${HY2_HOP_RANGE:-}"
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

if [[ -n "${HY2_HOP_RANGE}" ]]; then
  if [[ ! "${HY2_HOP_RANGE}" =~ ^[0-9]+:[0-9]+$ ]]; then
    echo "错误：HY2_HOP_RANGE 格式必须为 start:end（例如 20000:50000），当前值：${HY2_HOP_RANGE}" >&2
    exit 1
  fi
  WAN_IF="$(ip route show default 2>/dev/null | awk '/default/ {print $5; exit}')"
  if [[ -z "${WAN_IF}" ]]; then
    echo "错误：无法自动探测默认外网网卡，请检查 ip route 输出。" >&2
    exit 1
  fi
  echo ">>> 启用 HY2 端口跳跃：${WAN_IF} UDP ${HY2_HOP_RANGE} -> :${HY2_PORT}"
  ufw allow "${HY2_HOP_RANGE}/udp" comment 'Hysteria2-PortHopping'

  for rules_file in /etc/ufw/before.rules /etc/ufw/before6.rules; do
    if [[ -f "${rules_file}" ]]; then
      python3 - "${rules_file}" "${WAN_IF}" "${HY2_HOP_RANGE}" "${HY2_PORT}" << 'PYEOF'
import re, sys
path, iface, port_range, dst_port = sys.argv[1:5]
with open(path, "r", encoding="utf-8") as f:
    content = f.read()
marker_block = (
    "# BEGIN HY2-PORT-HOPPING\n"
    "*nat\n"
    ":PREROUTING ACCEPT [0:0]\n"
    f"-A PREROUTING -i {iface} -p udp --dport {port_range} -j DNAT --to-destination :{dst_port}\n"
    "COMMIT\n"
    "# END HY2-PORT-HOPPING\n"
)
content = re.sub(r"# BEGIN HY2-PORT-HOPPING\n.*?# END HY2-PORT-HOPPING\n?", "", content, flags=re.S)
content = marker_block + content
with open(path, "w", encoding="utf-8") as f:
    f.write(content)
PYEOF
    fi
  done
fi

ufw --force enable
ufw reload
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
