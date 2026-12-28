#!/usr/bin/env bash
# ==============================================================================
# deploy.sh — 无 AI 懒人一键交互式部署总控脚本（全新 Debian 12/13 & Ubuntu 22.04+）
#
# 支持两种运行方式：
#   方式 1（克隆仓库后运行）：
#     git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git
#     cd vps-sui-deploy-kit && bash deploy.sh
#
#   方式 2（在新 VPS 上直接一行命令运行，自动拉取配套脚本与模板）：
#     bash <(curl -fsSL https://raw.githubusercontent.com/XDFAAA/vps-sui-deploy-kit/main/deploy.sh)
#
# 全流程自动完成：
#   1. BBR + fq、1 GB Swap、journald 日志限额、tmux ops 同屏运维会话
#   2. 安装官方 s-ui 面板（sing-box 内核）
#   3. 自动签发自签 HY2 证书与全新 VLESS Reality X25519 密钥对
#   4. 写入 Clash 防 DNS 泄露与分流模板（AI 分流 + 国内直连 + 嗅探）、建双入站、建高熵防串号多用户
#   5. 面板全套安全加固（随机路径、HTTPS 面板、20 位强密码、120 分钟超时）
#   6. UFW 5 端口最小放行（先放行 SSH 防锁死）+ s-ui GOMEMLIMIT=384MiB 内存软上限
# ==============================================================================
set -euo pipefail

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "[ERROR] 请使用 root 权限运行本脚本（如 sudo bash deploy.sh）。"
  exit 1
fi

REPO_RAW_BASE="${REPO_RAW_BASE:-https://raw.githubusercontent.com/XDFAAA/vps-sui-deploy-kit/main}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || true)"
WORK_DIR=""

cleanup() {
  if [[ -n "$WORK_DIR" && -d "$WORK_DIR" ]]; then
    rm -rf "$WORK_DIR"
  fi
}
trap cleanup EXIT

# 若通过 curl 管道单文件运行，自动拉取配套脚本和模板到临时目录
if [[ -z "$SCRIPT_DIR" || ! -f "$SCRIPT_DIR/scripts/03_configure_sui_api.py" ]]; then
  WORK_DIR="$(mktemp -d /tmp/vps-sui-kit.XXXXXX)"
  mkdir -p "$WORK_DIR/scripts" "$WORK_DIR/templates"
  echo ">>> 正在拉取配套脚本与模板..."
  for rel in \
    scripts/01_vps_init.sh \
    scripts/02_install_sui.sh \
    scripts/03_configure_sui_api.py \
    scripts/04_harden_ufw_and_mem.sh \
    templates/clash-sub-template.yaml
  do
    curl -fsSL "${REPO_RAW_BASE}/${rel}" -o "${WORK_DIR}/${rel}"
  done
  chmod +x "$WORK_DIR"/scripts/*.sh
  KIT_DIR="$WORK_DIR"
else
  KIT_DIR="$SCRIPT_DIR"
fi

# 自动探测公网 IPv4 与当前 SSH 端口
DETECTED_IP="$(curl -4 -fsSL --max-time 5 https://api.ipify.org 2>/dev/null || curl -4 -fsSL --max-time 5 https://ifconfig.me 2>/dev/null || true)"
DETECTED_SSH_PORT="$(sshd -T 2>/dev/null | awk '$1=="port"{print $2; exit}' || true)"
DETECTED_SSH_PORT="${DETECTED_SSH_PORT:-22}"
DEFAULT_EXPIRY="$(date -d '+1 year' +%Y-%m-%d 2>/dev/null || echo '2027-12-31')"

echo ""
echo "================================================================="
echo "  VPS s-ui 双协议代理（HY2 + VLESS Reality）一键懒人部署向导"
echo "  （直接按回车即可采用括号中的推荐默认值）"
echo "================================================================="

read -r -p "1. VPS 公网 IPv4 [${DETECTED_IP}]: " VPS_IP
VPS_IP="${VPS_IP:-$DETECTED_IP}"
if [[ -z "$VPS_IP" ]]; then
  echo "[ERROR] 必须提供 VPS 公网 IPv4。"
  exit 1
fi

read -r -p "2. 当前 SSH 端口（用于 UFW 放行防锁死）[${DETECTED_SSH_PORT}]: " SSH_PORT
SSH_PORT="${SSH_PORT:-$DETECTED_SSH_PORT}"

read -r -p "3. 节点名称前缀 [ISP-Node]: " NODE_PREFIX
NODE_PREFIX="${NODE_PREFIX:-ISP-Node}"

read -r -p "4. Hysteria 2 端口 (UDP) [8443]: " HY2_PORT
HY2_PORT="${HY2_PORT:-8443}"

read -r -p "5. VLESS+Reality 端口 (TCP) [443]: " VLESS_PORT
VLESS_PORT="${VLESS_PORT:-443}"

read -r -p "6. s-ui 面板端口 (TCP) [2095]: " PANEL_PORT
PANEL_PORT="${PANEL_PORT:-2095}"

read -r -p "7. s-ui 订阅端口 (TCP) [2096]: " SUB_PORT
SUB_PORT="${SUB_PORT:-2096}"

read -r -p "8. HY2 自签伪装域名 [bing.com]: " HY2_SNI
HY2_SNI="${HY2_SNI:-bing.com}"

read -r -p "9. VLESS Reality 伪装域名 [www.apple.com]: " REALITY_DOMAIN
REALITY_DOMAIN="${REALITY_DOMAIN:-www.apple.com}"

read -r -p "10. 订阅到期日 YYYY-MM-DD（建议填 VPS 到期日防手机端标红）[${DEFAULT_EXPIRY}]: " EXPIRY_DATE
EXPIRY_DATE="${EXPIRY_DATE:-$DEFAULT_EXPIRY}"

read -r -p "11. 用户清单 (格式 备注:GB:分组，逗号分隔) [me:1024:owner,friend1:100:friends]: " USERS_SPEC
USERS_SPEC="${USERS_SPEC:-me:1024:owner,friend1:100:friends}"

read -r -p "12. 是否自动开启 UFW 防火墙 + GOMEMLIMIT=384MiB 内存保护？(Y/n) [Y]: " ENABLE_HARDEN_OS
ENABLE_HARDEN_OS="${ENABLE_HARDEN_OS:-Y}"

echo ""
echo ">>> 开始全自动部署（约 1-2 分钟）..."

# Step 1: VPS 基础初始化（BBR / 1GB Swap / journald 限额 / tmux ops）
bash "${KIT_DIR}/scripts/01_vps_init.sh" 1024

# Step 2: 安装 s-ui 并捕获初始临时凭据
INSTALL_OUT="$(PANEL_PORT="$PANEL_PORT" SUB_PORT="$SUB_PORT" ALLOW_STOP_SINGBOX=1 bash "${KIT_DIR}/scripts/02_install_sui.sh")"
echo "$INSTALL_OUT"
TEMP_USER="$(echo "$INSTALL_OUT" | awk -F= '/^TEMP_ADMIN_USER=/{print $2; exit}')"
TEMP_PASS="$(echo "$INSTALL_OUT" | awk -F= '/^TEMP_ADMIN_PASS=/{print $2; exit}')"

if [[ -z "$TEMP_USER" || -z "$TEMP_PASS" ]]; then
  echo "[ERROR] 未能获取 s-ui 初始管理员凭据，请检查安装日志。"
  exit 1
fi

# Step 3: API 自动配置双协议、Clash 模板、高熵防串号多用户与面板安全加固
CONFIG_OUT="$(python3 "${KIT_DIR}/scripts/03_configure_sui_api.py" \
  --vps-ip "$VPS_IP" \
  --panel-port "$PANEL_PORT" \
  --sub-port "$SUB_PORT" \
  --admin-user "$TEMP_USER" \
  --admin-pass "$TEMP_PASS" \
  --node-prefix "$NODE_PREFIX" \
  --hy2-port "$HY2_PORT" \
  --vless-port "$VLESS_PORT" \
  --hy2-sni "$HY2_SNI" \
  --reality-domain "$REALITY_DOMAIN" \
  --expiry "$EXPIRY_DATE" \
  --users "$USERS_SPEC" \
  --template "${KIT_DIR}/templates/clash-sub-template.yaml" \
  --mode fresh \
  --harden)"
echo "$CONFIG_OUT"

# Step 4: UFW 5 端口防火墙与 s-ui GOMEMLIMIT
if [[ "$ENABLE_HARDEN_OS" =~ ^[Yy]$ ]]; then
  SSH_PORT="$SSH_PORT" \
  HY2_PORT="$HY2_PORT" \
  VLESS_PORT="$VLESS_PORT" \
  PANEL_PORT="$PANEL_PORT" \
  SUB_PORT="$SUB_PORT" \
  GOMEMLIMIT="384MiB" \
  bash "${KIT_DIR}/scripts/04_harden_ufw_and_mem.sh"
fi

# Step 5: 自动端到端自检（验证旧路径封死、新订阅 200 OK）
echo ""
echo ">>> 正在执行交付自检..."
FIRST_SUB="$(echo "$CONFIG_OUT" | grep -Eo 'http://[^ ]+\?format=clash' | head -n 1 || true)"
OLD_PANEL_CODE="$(curl -k -s -o /dev/null -w '%{http_code}' "https://127.0.0.1:${PANEL_PORT}/app/" || echo 'ERR')"
echo "    旧默认面板路径 /app/ 返回: HTTP ${OLD_PANEL_CODE} (期望 404)"
if [[ -n "$FIRST_SUB" ]]; then
  LOCAL_SUB="${FIRST_SUB/$VPS_IP/127.0.0.1}"
  SUB_BODY_FILE="$(mktemp /tmp/vps-sui-sub-check.XXXXXX)"
  SUB_CODE="$(curl -s -o "$SUB_BODY_FILE" -w '%{http_code}' -A 'clash-verge/v2.0' "$LOCAL_SUB" || echo 'ERR')"
  echo "    新 Clash 订阅拉取测试: HTTP ${SUB_CODE} (期望 200)"
  if grep -q 'respect-rules: true' "$SUB_BODY_FILE" && grep -q '^sniffer:' "$SUB_BODY_FILE"; then
    echo "    防 DNS 泄露与域名嗅探校验: PASS (respect-rules=true, sniffer 已注入)"
  else
    echo "    [WARN] 新订阅未检测到 respect-rules 或 sniffer，请检查模板配置"
  fi
  rm -f "$SUB_BODY_FILE"
fi

echo ""
echo "================================================================="
echo "  全部部署与自检完成！"
echo "  - 请妥善保存上方打印的 HTTPS 面板地址、管理员密码与各订阅链接"
echo "  - 面板首次打开有自签证书提示，点「高级 -> 继续前往」即可"
echo "  - 订阅已内置防 DNS 泄露与域名嗅探（客户端设置与一键自检见 docs/06-dns-leak-protection.md）"
echo "  - 查看/修改全局分流规则：面板左侧「设置」-> 顶部「Clash 订阅」"
echo "  - 随时可执行 tmux attach -t ops 进入持久化运维终端"
echo "================================================================="
