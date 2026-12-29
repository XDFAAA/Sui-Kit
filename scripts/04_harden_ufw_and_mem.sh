#!/usr/bin/env bash
# ==============================================================================
# 04_harden_ufw_and_mem.sh — Sui-Kit · UFW 最小端口防火墙 + s-ui Go 内存软上限（双向幂等）
#
# 安全红线：
#   - 必须先放行 SSH_PORT 再启用 UFW，严防锁死服务器！
#   - 使用 systemd drop-in 设置 GOMEMLIMIT，后续 s-ui update 升级不会覆盖。
#   - 端口跳跃 DNAT 仅写入 IPv4 /etc/ufw/before.rules（避免无 ip6table_nat 模块导致 ufw reload 失败），
#     且关闭端口跳跃重跑时自动清理历史 DNAT 块与 20000:50000/udp 放行规则。
#
# 用法：
#   SSH_PORT=30022 HY2_PORT=8443 VLESS_PORT=443 PANEL_PORT=2095 SUB_PORT=2096 \
#     GOMEMLIMIT=384MiB [PANEL_LOCAL_ONLY=0] bash 04_harden_ufw_and_mem.sh
# ==============================================================================
set -euo pipefail

SSH_PORT="${SSH_PORT:?请显式传入 SSH_PORT（如 SSH_PORT=30022），防止误锁 SSH！}"
HY2_PORT="${HY2_PORT:-8443}"
HY2_HOP_RANGE="${HY2_HOP_RANGE:-}"
VLESS_PORT="${VLESS_PORT:-443}"
PANEL_PORT="${PANEL_PORT:-2095}"
PANEL_LOCAL_ONLY="${PANEL_LOCAL_ONLY:-0}"
SUB_PORT="${SUB_PORT:-2096}"
GO_MEM_LIMIT="${GOMEMLIMIT:-384MiB}"

export DEBIAN_FRONTEND=noninteractive

strip_hopping_block() {
  local target_file="$1"
  if [[ -f "$target_file" ]] && grep -q "# BEGIN HY2-PORT-HOPPING" "$target_file"; then
    python3 - "$target_file" << 'PYEOF'
import re, sys
path = sys.argv[1]
with open(path, "r", encoding="utf-8") as f:
    content = f.read()
cleaned = re.sub(r"# BEGIN HY2-PORT-HOPPING\n.*?# END HY2-PORT-HOPPING\n?", "", content, flags=re.S)
with open(path, "w", encoding="utf-8") as f:
    f.write(cleaned)
PYEOF
  fi
}

delete_ufw_rules_by_comment() {
  local comment_tag="$1"
  local nums
  nums="$(ufw status numbered 2>/dev/null | grep "# ${comment_tag}" | sed -E 's/^\[\s*([0-9]+)\].*/\1/' | sort -rn || true)"
  if [[ -n "$nums" ]]; then
    while IFS= read -r num; do
      [[ -n "$num" ]] && ufw --force delete "$num" >/dev/null
    done <<< "$nums"
  fi
}

echo ">>> [1/3] 安装并配置 UFW 防火墙（最小暴露面）"
apt-get update -qq
apt-get install -y -qq ufw

ufw default deny incoming
ufw default allow outgoing

# 优先放行 SSH，再放行代理、面板（可选仅本地回环）与订阅端口
ufw allow "${SSH_PORT}/tcp" comment 'SSH'
ufw allow "${VLESS_PORT}/tcp" comment 'VLESS-Reality'
ufw allow "${HY2_PORT}/udp" comment 'Hysteria2'
if [[ "$PANEL_LOCAL_ONLY" == "1" ]]; then
  delete_ufw_rules_by_comment 's-ui-panel'
  echo "    PANEL_LOCAL_ONLY=1：面板端口 ${PANEL_PORT}/tcp 不对公网开放（仅限 SSH 本地隧道访问）"
else
  ufw allow "${PANEL_PORT}/tcp" comment 's-ui-panel'
fi
ufw allow "${SUB_PORT}/tcp" comment 's-ui-sub'

# 始终清理 before6.rules 中可能残留的 IPv6 *nat 块（套件全局 ipv6: false，且精简内核常无 ip6table_nat）
strip_hopping_block "/etc/ufw/before6.rules"

if [[ -n "${HY2_HOP_RANGE}" ]]; then
  if [[ ! "${HY2_HOP_RANGE}" =~ ^[0-9]+:[0-9]+$ ]]; then
    echo "错误：HY2_HOP_RANGE 格式必须为 start:end（例如 20000:50000），当前值：${HY2_HOP_RANGE}" >&2
    exit 1
  fi
  WAN_IF="$(ip -4 route show default 2>/dev/null | awk '/default/ {print $5; exit}')"
  if [[ -z "${WAN_IF}" ]]; then
    echo "错误：无法自动探测默认 IPv4 外网网卡，请检查 ip -4 route 输出。" >&2
    exit 1
  fi
  echo ">>> 启用 IPv4 HY2 端口跳跃：${WAN_IF} UDP ${HY2_HOP_RANGE} -> :${HY2_PORT}"
  delete_ufw_rules_by_comment 'Hysteria2-PortHopping'
  ufw allow proto udp from any to 0.0.0.0/0 port "${HY2_HOP_RANGE}" comment 'Hysteria2-PortHopping'

  if [[ -f "/etc/ufw/before.rules" ]]; then
    python3 - "/etc/ufw/before.rules" "${WAN_IF}" "${HY2_HOP_RANGE}" "${HY2_PORT}" << 'PYEOF'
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
else
  # 未开启端口跳跃时，自动清理历史残留的 DNAT 块与 20000:50000/udp 放行规则
  strip_hopping_block "/etc/ufw/before.rules"
  delete_ufw_rules_by_comment 'Hysteria2-PortHopping'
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

echo ">>> [3/3] 运行时核验"
SUI_PID=""
for _ in {1..10}; do
  SUI_PID="$(pgrep -xo sui 2>/dev/null || pgrep -x sui 2>/dev/null | head -n 1 || true)"
  if [[ -n "$SUI_PID" && -r "/proc/${SUI_PID}/environ" ]]; then
    break
  fi
  sleep 1
done

echo "s-ui status: $(systemctl is-active s-ui)"
if [[ -n "$SUI_PID" && -r "/proc/${SUI_PID}/environ" ]]; then
  echo "s-ui PID=${SUI_PID}, env=$(tr '\0' '\n' < "/proc/${SUI_PID}/environ" | grep '^GOMEMLIMIT=' || echo 'MISSING')"
else
  echo "[WARN] 未能在 10 秒内读取 sui 进程环境变量，请检查 journalctl -u s-ui" >&2
fi
free -h
