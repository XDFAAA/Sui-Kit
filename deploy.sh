#!/usr/bin/env bash
# ==============================================================================
# deploy.sh — 无 AI 懒人一键交互式部署总控脚本（全新 Debian 12/13 & Ubuntu 22.04+）
#
# 支持三种运行方式：
#   方式 1（克隆仓库后运行）：
#     git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git
#     cd vps-sui-deploy-kit && bash deploy.sh
#
#   方式 2（在新 VPS 上直接一行命令运行，兼容进程替换与 curl | bash 管道）：
#     bash <(curl -fsSL https://raw.githubusercontent.com/XDFAAA/vps-sui-deploy-kit/main/deploy.sh)
#     # 或：curl -fsSL https://raw.githubusercontent.com/XDFAAA/vps-sui-deploy-kit/main/deploy.sh | bash
#
#   方式 3（全自动免交互运行）：
#     NONINTERACTIVE=1 bash deploy.sh
#
# 全流程自动完成：
#   1. BBR + fq、16 MiB UDP 缓冲、1 GB Swap、journald 日志限额、tmux ops 同屏运维会话
#   2. 安装官方 s-ui 面板（sing-box 内核）
#   3. 自动签发自签 HY2 证书、独立面板自签证书（解耦指纹）与全新 VLESS Reality X25519 密钥对
#   4. 写入 Clash 防 DNS 泄露与分流模板（AI 分流 + 国内免假 IP + 嗅探）、建双入站、建高熵防串号多用户
#   5. 面板全套安全加固（随机路径、独立证书 HTTPS 面板、20 位强密码、120 分钟超时）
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
SUB_BODY_FILE=""
NONINTERACTIVE="${NONINTERACTIVE:-0}"

cleanup() {
  if [[ -n "$SUB_BODY_FILE" && -f "$SUB_BODY_FILE" ]]; then
    rm -f "$SUB_BODY_FILE"
  fi
  if [[ -n "$WORK_DIR" && -d "$WORK_DIR" ]]; then
    rm -rf "$WORK_DIR"
  fi
}
trap cleanup EXIT

prompt_read() {
  local prompt_text="$1"
  local default_val="$2"
  local __out_var="$3"
  local input_val=""

  if [[ "$NONINTERACTIVE" == "1" ]]; then
    printf -v "$__out_var" '%s' "$default_val"
    return 0
  fi

  if [[ -t 0 ]]; then
    read -r -p "$prompt_text" input_val || true
  elif [[ -r /dev/tty ]]; then
    read -r -p "$prompt_text" input_val < /dev/tty || true
  fi
  printf -v "$__out_var" '%s' "${input_val:-$default_val}"
}

# 若通过 curl 单文件远程运行，自动拉取配套脚本和模板到临时目录
if [[ -z "$SCRIPT_DIR" || ! -f "$SCRIPT_DIR/scripts/03_configure_sui_api.py" ]]; then
  WORK_DIR="$(mktemp -d /tmp/vps-sui-kit.XXXXXX)"
  chmod 700 "$WORK_DIR"
  mkdir -p "$WORK_DIR/scripts" "$WORK_DIR/templates"
  echo ">>> 正在拉取配套脚本与模板..."
  for rel in \
    scripts/01_vps_init.sh \
    scripts/02_install_sui.sh \
    scripts/03_configure_sui_api.py \
    scripts/04_harden_ufw_and_mem.sh \
    scripts/05_backup_restore.sh \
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

prompt_read "1. VPS 公网 IPv4 [${VPS_IP:-$DETECTED_IP}]: " "${VPS_IP:-$DETECTED_IP}" VPS_IP
if [[ -z "$VPS_IP" ]]; then
  echo "[ERROR] 必须提供 VPS 公网 IPv4。"
  exit 1
fi

prompt_read "2. 当前 SSH 端口（用于 UFW 放行防锁死）[${SSH_PORT:-$DETECTED_SSH_PORT}]: " "${SSH_PORT:-$DETECTED_SSH_PORT}" SSH_PORT
prompt_read "3. 节点名称前缀 [${NODE_PREFIX:-ISP-Node}]: " "${NODE_PREFIX:-ISP-Node}" NODE_PREFIX
prompt_read "4. Hysteria 2 端口 (UDP) [${HY2_PORT:-8443}]: " "${HY2_PORT:-8443}" HY2_PORT
prompt_read "5. VLESS+Reality 端口 (TCP) [${VLESS_PORT:-443}]: " "${VLESS_PORT:-443}" VLESS_PORT
prompt_read "6. s-ui 面板端口 (TCP) [${PANEL_PORT:-2095}]: " "${PANEL_PORT:-2095}" PANEL_PORT
prompt_read "7. s-ui 订阅端口 (TCP) [${SUB_PORT:-2096}]: " "${SUB_PORT:-2096}" SUB_PORT
prompt_read "8. HY2 自签伪装域名 [${HY2_SNI:-bing.com}]: " "${HY2_SNI:-bing.com}" HY2_SNI
prompt_read "9. VLESS Reality 伪装域名 [${REALITY_DOMAIN:-www.apple.com}]: " "${REALITY_DOMAIN:-www.apple.com}" REALITY_DOMAIN
prompt_read "10. 订阅到期日 YYYY-MM-DD（建议填 VPS 到期日防手机端标红）[${EXPIRY_DATE:-$DEFAULT_EXPIRY}]: " "${EXPIRY_DATE:-$DEFAULT_EXPIRY}" EXPIRY_DATE
prompt_read "11. 用户清单 (格式 备注:GB:分组，逗号分隔) [${USERS_SPEC:-me:1024:owner,friend1:100:friends}]: " "${USERS_SPEC:-me:1024:owner,friend1:100:friends}" USERS_SPEC
prompt_read "12. 是否自动开启 UFW 防火墙 + GOMEMLIMIT=384MiB 内存保护？(Y/n) [${ENABLE_HARDEN_OS:-Y}]: " "${ENABLE_HARDEN_OS:-Y}" ENABLE_HARDEN_OS

echo ""
echo ">>> 开始全自动部署（约 1-2 分钟）..."

# Step 1: VPS 基础初始化（BBR / 16MiB UDP 缓冲 / 1GB Swap / journald 限额 / tmux ops）
bash "${KIT_DIR}/scripts/01_vps_init.sh" 1024

# Step 2: 安装 s-ui 并捕获初始临时凭据
INSTALL_OUT="$(PANEL_PORT="$PANEL_PORT" SUB_PORT="$SUB_PORT" ALLOW_STOP_SINGBOX=1 bash "${KIT_DIR}/scripts/02_install_sui.sh")"
echo "$INSTALL_OUT" | grep -v '^TEMP_ADMIN_PASS='
TEMP_USER="$(echo "$INSTALL_OUT" | awk -F= '/^TEMP_ADMIN_USER=/{print $2; exit}')"
TEMP_PASS="$(echo "$INSTALL_OUT" | awk -F= '/^TEMP_ADMIN_PASS=/{print $2; exit}')"

if [[ -z "$TEMP_USER" || -z "$TEMP_PASS" ]]; then
  echo "[ERROR] 未能获取 s-ui 初始管理员凭据，请检查安装日志。"
  exit 1
fi

# Step 3: API 自动配置双协议、Clash 模板、高熵防串号多用户与面板安全加固（密码走环境变量防进程命令行暴露）
PY_EXTRA_ARGS=()
if [[ "$ENABLE_HARDEN_OS" =~ ^[Yy]$ ]]; then
  PY_EXTRA_ARGS+=(--no-restart)
fi

CONFIG_OUT="$(SUI_ADMIN_PASS="$TEMP_PASS" python3 "${KIT_DIR}/scripts/03_configure_sui_api.py" \
  --vps-ip "$VPS_IP" \
  --panel-port "$PANEL_PORT" \
  --sub-port "$SUB_PORT" \
  --admin-user "$TEMP_USER" \
  --node-prefix "$NODE_PREFIX" \
  --hy2-port "$HY2_PORT" \
  --vless-port "$VLESS_PORT" \
  --hy2-sni "$HY2_SNI" \
  --reality-domain "$REALITY_DOMAIN" \
  --expiry "$EXPIRY_DATE" \
  --users "$USERS_SPEC" \
  --template "${KIT_DIR}/templates/clash-sub-template.yaml" \
  --mode fresh \
  --harden "${PY_EXTRA_ARGS[@]}")"
unset TEMP_PASS
echo "$CONFIG_OUT"

# Step 4: UFW 5 端口防火墙与 s-ui GOMEMLIMIT（一次性平滑重启生效）
if [[ "$ENABLE_HARDEN_OS" =~ ^[Yy]$ ]]; then
  SSH_PORT="$SSH_PORT" \
  HY2_PORT="$HY2_PORT" \
  VLESS_PORT="$VLESS_PORT" \
  PANEL_PORT="$PANEL_PORT" \
  SUB_PORT="$SUB_PORT" \
  GOMEMLIMIT="384MiB" \
  bash "${KIT_DIR}/scripts/04_harden_ufw_and_mem.sh"
fi

# Step 5: 自动端到端自检（带重试防重启瞬时竞态，验证旧路径封死、新订阅 200 OK）
echo ""
echo ">>> 正在执行交付自检..."
FIRST_SUB="$(echo "$CONFIG_OUT" | grep -Eo 'http://[^ ]+\?format=clash' | head -n 1 || true)"
OLD_PANEL_CODE="ERR"
for _ in {1..5}; do
  OLD_PANEL_CODE="$(curl -k -s -o /dev/null -w '%{http_code}' "https://127.0.0.1:${PANEL_PORT}/app/" || echo 'ERR')"
  [[ "$OLD_PANEL_CODE" == "404" ]] && break
  sleep 1
done
echo "    旧默认面板路径 /app/ 返回: HTTP ${OLD_PANEL_CODE} (期望 404)"

if [[ -n "$FIRST_SUB" ]]; then
  LOCAL_SUB="${FIRST_SUB/$VPS_IP/127.0.0.1}"
  SUB_BODY_FILE="$(mktemp /tmp/vps-sui-sub-check.XXXXXX)"
  SUB_CODE="ERR"
  for _ in {1..5}; do
    SUB_CODE="$(curl -s -o "$SUB_BODY_FILE" -w '%{http_code}' -A 'clash-verge/v2.0' "$LOCAL_SUB" || echo 'ERR')"
    [[ "$SUB_CODE" == "200" ]] && break
    sleep 1
  done
  echo "    新 Clash 订阅拉取测试: HTTP ${SUB_CODE} (期望 200)"
  if grep -q 'respect-rules: true' "$SUB_BODY_FILE" && grep -q '^sniffer:' "$SUB_BODY_FILE"; then
    echo "    防 DNS 泄露与域名嗅探校验: PASS (respect-rules=true, sniffer 已注入)"
  else
    echo "    [WARN] 新订阅未检测到 respect-rules 或 sniffer，请检查模板配置"
  fi
  rm -f "$SUB_BODY_FILE"
  SUB_BODY_FILE=""
fi

echo ""
echo "================================================================="
echo "  全部部署与自检完成！"
echo "  - 请妥善保存上方打印的 HTTPS 面板地址、管理员密码与各订阅链接"
echo "  - 面板已签发独立自签证书（与代理端口指纹解耦），首次打开点「高级 -> 继续前往」即可"
echo "  - 订阅已内置防 DNS 泄露与域名嗅探（客户端设置与一键自检见 docs/06-dns-leak-protection.md）"
echo "  - 日常加密备份与换机无缝搬家可使用 scripts/05_backup_restore.sh"
echo "  - 查看/修改全局分流规则：面板左侧「设置」-> 顶部「Clash 订阅」"
echo "  - 随时可执行 tmux attach -t ops 进入持久化运维终端"
echo "================================================================="
