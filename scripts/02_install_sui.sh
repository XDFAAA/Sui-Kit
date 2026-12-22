#!/usr/bin/env bash
# ==============================================================================
# 02_install_sui.sh — 安全安装官方 s-ui 面板（支持全新 VPS 或双活热切共存）
#
# 安全保障：
#   - 下载官方 install.sh 后先审查：若检测到 /etc/systemd/system/sing-box.service
#     且处于热切模式（ALLOW_STOP_SINGBOX=0），脚本会中止并提示，防止误断当前代理。
#   - 自动配置面板端口与订阅端口，并生成临时随机管理员凭据（供下一步 API 初始化）。
#
# 用法：
#   PANEL_PORT=2095 SUB_PORT=2096 ALLOW_STOP_SINGBOX=0 bash 02_install_sui.sh
# ==============================================================================
set -euo pipefail

PANEL_PORT="${PANEL_PORT:-2095}"
SUB_PORT="${SUB_PORT:-2096}"
ALLOW_STOP_SINGBOX="${ALLOW_STOP_SINGBOX:-0}"
TMP_INSTALLER="/tmp/s-ui-install.$$.sh"

trap 'rm -f "$TMP_INSTALLER"' EXIT

if [[ "$ALLOW_STOP_SINGBOX" != "1" ]] && [[ -f "/etc/systemd/system/sing-box.service" ]]; then
  echo "[ABORT] 检测到 /etc/systemd/system/sing-box.service，官方安装脚本会执行 systemctl stop sing-box 导致断网！"
  echo "        若确认可停用旧服务，请设置 ALLOW_STOP_SINGBOX=1 后重跑；或先核实代理不会中断。"
  exit 1
fi

echo ">>> 下载官方 s-ui 安装脚本..."
curl -fsSL "https://raw.githubusercontent.com/alireza0/s-ui/master/install.sh" -o "$TMP_INSTALLER"

echo ">>> 非交互安装 s-ui（跳过默认交互，后续通过 CLI 精确配置）..."
printf 'n\n' | bash "$TMP_INSTALLER"

ADMIN_USER="init_$(openssl rand -hex 3)"
ADMIN_PASS="$(openssl rand -base64 18 | tr -dc 'A-Za-z0-9' | head -c 18)A1a"

echo ">>> 配置面板端口 (${PANEL_PORT})、订阅端口 (${SUB_PORT}) 与初始管理员..."
/usr/local/s-ui/sui setting -port "$PANEL_PORT" -subPort "$SUB_PORT"
/usr/local/s-ui/sui admin -username "$ADMIN_USER" -password "$ADMIN_PASS"
systemctl enable s-ui --now
systemctl restart s-ui
sleep 2

echo "=== s-ui 安装校验 ==="
echo "s-ui status: $(systemctl is-active s-ui)"
echo "TEMP_ADMIN_USER=${ADMIN_USER}"
echo "TEMP_ADMIN_PASS=${ADMIN_PASS}"
echo "TEMP_PANEL_PORT=${PANEL_PORT}"
echo "TEMP_SUB_PORT=${SUB_PORT}"
/usr/local/s-ui/sui uri
ss -tulnp | grep -E "sui|${PANEL_PORT}|${SUB_PORT}" || true
