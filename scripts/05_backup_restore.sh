#!/usr/bin/env bash
# ==============================================================================
# 05_backup_restore.sh — Sui-Kit · s-ui 状态加密备份与换机无缝搬家脚本（子账号免换订阅链接）
#
# 功能：
#   1. backup : 一致性快照打包 /usr/local/s-ui/db/s-ui.db 与 /etc/sing-box/*.{crt,key}，
#               支持 --encrypt（AES-256-CBC + PBKDF2 100,000 次迭代，密码走环境变量 BACKUP_PASSPHRASE）。
#   2. restore: 自动备份当前库，解包恢复 DB 与证书（强制私钥 0600 权限），
#               支持 --new-ip <NEW_VPS_IP> 自动替换 subURI、入站 addrs 与 out_json 中的服务器 IP，
#               月付 VPS 到期换新机时，所有子账号随机订阅路径、Token、流量配额与节点密码 100% 保留！
#
# 用法：
#   # 加密备份
#   BACKUP_PASSPHRASE='强密码' bash 05_backup_restore.sh backup --encrypt
#
#   # 在新 VPS 上恢复并自动切换为新机公网 IP
#   BACKUP_PASSPHRASE='强密码' bash 05_backup_restore.sh restore \
#     --in /root/sui-backup-20261228-120000.tar.gz.enc --new-ip 203.0.113.10
# ==============================================================================
set -euo pipefail

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "[ERROR] 请使用 root 权限运行本脚本。" >&2
  exit 1
fi

ACTION="${1:-}"
shift || true

DB_PATH="/usr/local/s-ui/db/s-ui.db"
CERT_DIR="/etc/sing-box"
OUT_FILE=""
IN_FILE=""
NEW_IP=""
ENCRYPT=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --out) OUT_FILE="$2"; shift 2 ;;
    --in) IN_FILE="$2"; shift 2 ;;
    --new-ip) NEW_IP="$2"; shift 2 ;;
    --encrypt) ENCRYPT=1; shift ;;
    *) echo "[ERROR] 未知参数: $1" >&2; exit 1 ;;
  esac
done

STAGE_DIR="$(mktemp -d /tmp/sui-mig.XXXXXX)"
chmod 700 "$STAGE_DIR"
trap 'rm -rf "$STAGE_DIR"' EXIT

case "$ACTION" in
  backup)
    if [[ ! -f "$DB_PATH" ]]; then
      echo "[ERROR] 未找到 s-ui 数据库: $DB_PATH" >&2
      exit 1
    fi
    TS="$(date +%Y%m%d-%H%M%S)"
    if [[ -z "$OUT_FILE" ]]; then
      OUT_FILE="/root/sui-backup-${TS}.tar.gz"
      [[ "$ENCRYPT" == "1" ]] && OUT_FILE="${OUT_FILE}.enc"
    fi

    mkdir -p "$STAGE_DIR/db" "$STAGE_DIR/certs"
    # 使用 Python sqlite3 Online Backup API 获取热库一致性快照，无需停服
    python3 - "$DB_PATH" "$STAGE_DIR/db/s-ui.db" << 'PYEOF'
import sqlite3, sys
src, dst = sys.argv[1], sys.argv[2]
with sqlite3.connect(src) as s_conn, sqlite3.connect(dst) as d_conn:
    s_conn.backup(d_conn)
PYEOF
    chmod 600 "$STAGE_DIR/db/s-ui.db"

    if [[ -d "$CERT_DIR" ]]; then
      for f in "$CERT_DIR"/*.crt "$CERT_DIR"/*.key; do
        [[ -f "$f" ]] && cp -p "$f" "$STAGE_DIR/certs/"
      done
    fi

    RAW_TAR="$STAGE_DIR/payload.tar.gz"
    tar -C "$STAGE_DIR" -czf "$RAW_TAR" db certs
    umask 077
    if [[ "$ENCRYPT" == "1" ]]; then
      if [[ -z "${BACKUP_PASSPHRASE:-}" ]]; then
        echo "[ERROR] 启用 --encrypt 时必须设置环境变量 BACKUP_PASSPHRASE。" >&2
        exit 1
      fi
      openssl enc -aes-256-cbc -pbkdf2 -iter 100000 -salt \
        -pass env:BACKUP_PASSPHRASE -in "$RAW_TAR" -out "$OUT_FILE"
    else
      cp "$RAW_TAR" "$OUT_FILE"
    fi
    chmod 600 "$OUT_FILE"
    echo "[OK] 备份已生成 (权限 0600): $OUT_FILE"
    ;;

  restore)
    if [[ -z "$IN_FILE" || ! -f "$IN_FILE" ]]; then
      echo "[ERROR] 请通过 --in 指定有效的备份文件路径。" >&2
      exit 1
    fi

    RAW_TAR="$STAGE_DIR/payload.tar.gz"
    if [[ "$IN_FILE" == *.enc ]]; then
      if [[ -z "${BACKUP_PASSPHRASE:-}" ]]; then
        echo "[ERROR] 解密 .enc 备份需要设置环境变量 BACKUP_PASSPHRASE。" >&2
        exit 1
      fi
      openssl enc -d -aes-256-cbc -pbkdf2 -iter 100000 \
        -pass env:BACKUP_PASSPHRASE -in "$IN_FILE" -out "$RAW_TAR"
    else
      cp "$IN_FILE" "$RAW_TAR"
    fi

    tar -C "$STAGE_DIR" -xzf "$RAW_TAR"
    if [[ ! -f "$STAGE_DIR/db/s-ui.db" ]]; then
      echo "[ERROR] 备份包结构无效：缺少 db/s-ui.db" >&2
      exit 1
    fi

    if [[ -n "$NEW_IP" ]]; then
      echo ">>> 正在将数据库中的入站与订阅公网 IP 迁移为: ${NEW_IP}"
      python3 - "$STAGE_DIR/db/s-ui.db" "$NEW_IP" << 'PYEOF'
import json, re, sqlite3, sys
db_file, new_ip = sys.argv[1], sys.argv[2]
conn = sqlite3.connect(db_file)
cur = conn.cursor()

row = cur.execute("SELECT value FROM settings WHERE key='subURI'").fetchone()
if row and row[0]:
    updated_uri = re.sub(r"://([^:/]+)", f"://{new_ip}", row[0], count=1)
    cur.execute("UPDATE settings SET value=? WHERE key='subURI'", (updated_uri,))

for iid, addrs_raw, out_raw in cur.execute("SELECT id, addrs, out_json FROM inbounds").fetchall():
    new_addrs, new_out = addrs_raw, out_raw
    if addrs_raw:
        try:
            arr = json.loads(addrs_raw)
            if isinstance(arr, list):
                for item in arr:
                    if isinstance(item, dict) and "server" in item:
                        item["server"] = new_ip
                new_addrs = json.dumps(arr, ensure_ascii=False)
        except Exception:
            pass
    if out_raw:
        try:
            obj = json.loads(out_raw)
            if isinstance(obj, dict) and "server" in obj:
                obj["server"] = new_ip
                new_out = json.dumps(obj, ensure_ascii=False)
        except Exception:
            pass
    cur.execute("UPDATE inbounds SET addrs=?, out_json=? WHERE id=?", (new_addrs, new_out, iid))

conn.commit()
conn.close()
PYEOF
    fi

    TS="$(date +%Y%m%d-%H%M%S)"
    # 忽略 SIGHUP：即使当前 SSH 连接正走本机代理穿墙，stop s-ui 瞬断也不会中断后续恢复与重启
    trap '' HUP
    systemctl stop s-ui 2>/dev/null || true
    if [[ -f "$DB_PATH" ]]; then
      cp -p "$DB_PATH" "/root/s-ui.db.pre-restore.${TS}"
      chmod 600 "/root/s-ui.db.pre-restore.${TS}"
      echo ">>> 已备份当前旧库至: /root/s-ui.db.pre-restore.${TS}"
    fi

    mkdir -p "$(dirname "$DB_PATH")" "$CERT_DIR"
    cp "$STAGE_DIR/db/s-ui.db" "$DB_PATH"
    chmod 600 "$DB_PATH"
    rm -f "${DB_PATH}-wal" "${DB_PATH}-shm"

    if [[ -d "$STAGE_DIR/certs" ]]; then
      for f in "$STAGE_DIR/certs"/*; do
        [[ -f "$f" ]] || continue
        base="$(basename "$f")"
        cp "$f" "$CERT_DIR/$base"
        if [[ "$base" == *.key ]]; then
          chmod 600 "$CERT_DIR/$base"
        else
          chmod 644 "$CERT_DIR/$base"
        fi
      done
    fi

    systemctl start s-ui
    sleep 2
    echo "[OK] 恢复完成，s-ui 状态: $(systemctl is-active s-ui)"
    ;;

  *)
    echo "用法:"
    echo "  bash 05_backup_restore.sh backup [--out /root/sui-backup.tar.gz] [--encrypt]"
    echo "  bash 05_backup_restore.sh restore --in <备份文件> [--new-ip <新服务器IP>]"
    exit 1
    ;;
esac
