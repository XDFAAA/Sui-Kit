#!/usr/bin/env python3
"""
03_configure_sui_api.py — Sui-Kit · 通过 s-ui 官方 HTTP API 幂等自动化完成：
  1. 准备自签 HY2 证书（强制收敛私钥 0600 权限）、独立面板自签证书（切断 2095/8443 指纹关联）与 VLESS Reality X25519 密钥对
  2. 写入定制 Clash 订阅模板（subClashExt）及推荐订阅开关
  3. 幂等创建/更新 HY2 + VLESS Reality 双入站（或 hot-swap-init 模式的临时 HY2 过渡入站）
  4. 幂等批量创建/更新高熵防串号随机 Token 用户（支持指定流量上限 GB、可配置时区与到期日期）
  5. 执行面板全套安全加固：随机 webPath/subPath、独立证书 HTTPS 面板、20 位强密码、120 分钟会话超时

用法示例（全新 VPS 一次性全配 + 加固，推荐通过环境变量 SUI_ADMIN_PASS 传密）：
  SUI_ADMIN_PASS='xxxx' python3 03_configure_sui_api.py \
    --vps-ip 1.2.3.4 \
    --admin-user init_xxxx \
    --node-prefix 'ISP-SaltLake' \
    --hy2-port 8443 --vless-port 443 \
    --hy2-sni bing.com --reality-domain www.apple.com \
    --expiry 2027-01-21 \
    --users 'me:1024:owner,friend1:100:friends,friend2:100:friends' \
    --template ../templates/clash-sub-template.yaml \
    --harden
"""

import argparse
import base64
import datetime
import http.cookiejar
import json
import os
import secrets
import socket
import subprocess
import time
import urllib.parse
import urllib.request
import uuid

try:
    from zoneinfo import ZoneInfo
except ImportError:
    ZoneInfo = None  # type: ignore

SAFE_ALPHABET = "abcdefghjkmnpqrstuvwxyz23456789"
X25519_PKCS8_PREFIX = bytes.fromhex("302e020100300506032b656e04220420")
X25519_SPKI_PREFIX = bytes.fromhex("302a300506032b656e032100")


def rand_str(length: int, alphabet: str = SAFE_ALPHABET) -> str:
    return "".join(secrets.choice(alphabet) for _ in range(length))


def strong_password(length: int = 20) -> str:
    pools = [
        "ABCDEFGHJKLMNPQRSTUVWXYZ",
        "abcdefghjkmnpqrstuvwxyz",
        "23456789",
        "!@#%",
    ]
    chars = (
        [secrets.choice(pools[0]) for _ in range(6)]
        + [secrets.choice(pools[1]) for _ in range(6)]
        + [secrets.choice(pools[2]) for _ in range(6)]
        + [secrets.choice(pools[3]) for _ in range(max(2, length - 18))]
    )
    secrets.SystemRandom().shuffle(chars)
    return "".join(chars[:length])


def ensure_ecdsa_cert(cert_path: str, key_path: str, cn: str, label: str = "CERT") -> None:
    if os.path.exists(cert_path) and os.path.exists(key_path):
        os.chmod(key_path, 0o600)
        print(f"[{label}] 复用现有证书（已收敛私钥权限 0600）: {cert_path}")
        return
    os.makedirs(os.path.dirname(cert_path), exist_ok=True)
    subprocess.run(
        [
            "openssl", "req", "-x509", "-nodes", "-newkey", "ec",
            "-pkeyopt", "ec_paramgen_curve:prime256v1",
            "-keyout", key_path, "-out", cert_path,
            "-days", "3650", "-subj", f"/CN={cn}",
        ],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    os.chmod(key_path, 0o600)
    print(f"[{label}] 已生成 10 年期自签 ECDSA 证书 (CN={cn}): {cert_path}")


def generate_reality_keypair() -> tuple[str, str, str]:
    """生成标准 X25519 Reality 密钥对（严格校验 ASN.1 DER 结构与长度）及 8 字节十六进制 ShortID。"""
    priv_pem = subprocess.check_output(
        ["openssl", "genpkey", "-algorithm", "X25519"], stderr=subprocess.DEVNULL
    )
    priv_der = subprocess.check_output(
        ["openssl", "pkey", "-outform", "DER"], input=priv_pem, stderr=subprocess.DEVNULL
    )
    pub_der = subprocess.check_output(
        ["openssl", "pkey", "-pubout", "-outform", "DER"], input=priv_pem, stderr=subprocess.DEVNULL
    )
    if len(priv_der) != 48 or not priv_der.startswith(X25519_PKCS8_PREFIX):
        raise RuntimeError(f"Unexpected OpenSSL X25519 PKCS#8 DER format (len={len(priv_der)})")
    if len(pub_der) != 44 or not pub_der.startswith(X25519_SPKI_PREFIX):
        raise RuntimeError(f"Unexpected OpenSSL X25519 SPKI DER format (len={len(pub_der)})")

    priv_raw = priv_der[len(X25519_PKCS8_PREFIX):]
    pub_raw = pub_der[len(X25519_SPKI_PREFIX):]
    b64u = lambda b: base64.urlsafe_b64encode(b).decode("ascii").rstrip("=")
    short_id = secrets.token_hex(8)
    return b64u(priv_raw), b64u(pub_raw), short_id


def parse_expiry_unix(expiry_str: str, tz_name: str = "Asia/Shanghai") -> int:
    if not expiry_str or expiry_str == "0":
        return 0
    tz: datetime.tzinfo = datetime.timezone(datetime.timedelta(hours=8))
    if ZoneInfo is not None:
        try:
            tz = ZoneInfo(tz_name)
        except Exception:
            pass
    dt = datetime.datetime.strptime(expiry_str, "%Y-%m-%d").replace(
        hour=23, minute=59, second=59, tzinfo=tz
    )
    return int(dt.timestamp())


def wait_port_ready(host: str, port: int, timeout_sec: float = 10.0) -> bool:
    deadline = time.time() + timeout_sec
    while time.time() < deadline:
        try:
            with socket.create_connection((host, port), timeout=1.0):
                return True
        except OSError:
            time.sleep(0.5)
    return False


class SuiClient:
    def __init__(self, vps_ip: str, panel_port: int, web_path: str = "/app/"):
        self.vps_ip = vps_ip
        self.panel_port = panel_port
        self.web_path = web_path if web_path.endswith("/") else web_path + "/"
        self.origin = f"http://{vps_ip}:{panel_port}"
        self.base = f"{self.origin}{self.web_path}api"

        class LocalRouteHandler(urllib.request.HTTPHandler):
            def http_open(inner_self, req):
                orig_host = req.host
                req.host = f"127.0.0.1:{panel_port}"
                if not req.has_header("Host"):
                    req.add_unredirected_header("Host", orig_host)
                return super().http_open(req)

        self.cj = http.cookiejar.CookieJar()
        self.opener = urllib.request.build_opener(
            urllib.request.HTTPCookieProcessor(self.cj), LocalRouteHandler()
        )

    def post_form(self, endpoint: str, fields: dict) -> dict:
        data = urllib.parse.urlencode(fields).encode("utf-8")
        req = urllib.request.Request(
            f"{self.base}/{endpoint}",
            data=data,
            headers={
                "Origin": self.origin,
                "Referer": f"{self.origin}{self.web_path}",
                "Content-Type": "application/x-www-form-urlencoded",
            },
            method="POST",
        )
        with self.opener.open(req, timeout=15) as resp:
            res = json.loads(resp.read().decode("utf-8"))
            if not res.get("success"):
                raise RuntimeError(f"s-ui API '{endpoint}' failed: {res}")
            return res

    def get_json(self, endpoint: str) -> dict:
        with self.opener.open(f"{self.base}/{endpoint}", timeout=15) as resp:
            res = json.loads(resp.read().decode("utf-8"))
            if not res.get("success"):
                raise RuntimeError(f"s-ui GET '{endpoint}' failed: {res}")
            return res


def main() -> None:
    parser = argparse.ArgumentParser(description="Idempotently automate s-ui setup & security hardening via API")
    parser.add_argument("--vps-ip", required=True, help="VPS 公网 IPv4")
    parser.add_argument("--panel-port", type=int, default=2095)
    parser.add_argument("--sub-port", type=int, default=2096)
    parser.add_argument("--web-path", default="/app/")
    parser.add_argument("--admin-user", required=True)
    parser.add_argument(
        "--admin-pass",
        default=os.environ.get("SUI_ADMIN_PASS", ""),
        help="初始管理员密码（推荐通过环境变量 SUI_ADMIN_PASS 传入，避免进程命令行暴露）",
    )
    parser.add_argument("--node-prefix", default="ISP-Node")
    parser.add_argument("--hy2-port", type=int, default=8443)
    parser.add_argument("--hy2-hop-range", default="", help="可选 HY2 端口跳跃范围（如 20000:50000），需配合 UFW DNAT")
    parser.add_argument("--hy2-hop-interval", default="30s", help="HY2 端口跳跃间隔（默认 30s）")
    parser.add_argument("--no-hy2-obfs", action="store_true", help="禁用 HY2 Salamander UDP 混淆（默认开启抗移动 5G DPI）")
    parser.add_argument("--hy2-server-up", type=int, default=0, help="可选 Brutal 服务端上行上限 Mbps（默认 0 = 自适应 BBR）")
    parser.add_argument("--hy2-server-down", type=int, default=0, help="可选 Brutal 服务端下行上限 Mbps（默认 0 = 自适应 BBR）")
    parser.add_argument("--hy2-client-up", type=int, default=0, help="可选 Brutal 客户端上行上限 Mbps（默认 0 = 自适应 BBR）")
    parser.add_argument("--hy2-client-down", type=int, default=0, help="可选 Brutal 客户端下行上限 Mbps（默认 0 = 自适应 BBR）")
    parser.add_argument("--vless-port", type=int, default=443)
    parser.add_argument("--tmp-hy2-port", type=int, default=8444)
    parser.add_argument("--hy2-sni", default="bing.com")
    parser.add_argument("--reality-domain", default="www.apple.com")
    parser.add_argument("--cert-path", default="/etc/sing-box/hy2.crt")
    parser.add_argument("--key-path", default="/etc/sing-box/hy2.key")
    parser.add_argument("--panel-cert-path", default="/etc/sing-box/panel.crt", help="HTTPS 面板独立证书（与 8443 HY2 指纹解耦）")
    parser.add_argument("--panel-key-path", default="/etc/sing-box/panel.key", help="HTTPS 面板独立私钥（强制 0600）")
    parser.add_argument("--panel-listen", default="", help="可选面板绑定地址（如 127.0.0.1 仅允许 SSH 隧道本地访问）")
    parser.add_argument("--tz", default="Asia/Shanghai", help="面板与订阅到期时间计算时区（默认 Asia/Shanghai）")
    parser.add_argument("--expiry", default="0", help="到期日 YYYY-MM-DD（建议填 VPS 到期日防客户端标红）或 0")
    parser.add_argument("--users", default="me:1024:owner", help="逗号分隔 label:GB:group")
    parser.add_argument("--template", required=True, help="Clash 订阅扩展模板 YAML 文件路径")
    parser.add_argument("--mode", choices=["fresh", "hot-swap-init"], default="fresh")
    parser.add_argument("--harden", action="store_true", help="同时执行随机路径、独立证书 HTTPS 面板、强密码与会话超时加固")
    parser.add_argument("--no-restart", action="store_true", help="跳过末尾 restartApp（供外层脚本统一由 systemd 重启生效）")
    args = parser.parse_args()

    if not args.admin_pass:
        raise SystemExit("[ERROR] 必须提供管理员密码（推荐设置环境变量 SUI_ADMIN_PASS 或传入 --admin-pass）")

    with open(args.template, "r", encoding="utf-8") as f:
        clash_template = f.read()

    ensure_ecdsa_cert(args.cert_path, args.key_path, args.hy2_sni, label="HY2-CERT")
    if args.harden:
        ensure_ecdsa_cert(
            args.panel_cert_path,
            args.panel_key_path,
            f"panel-{rand_str(6)}.internal",
            label="PANEL-CERT",
        )

    client = SuiClient(args.vps_ip, args.panel_port, args.web_path)
    client.post_form("login", {"user": args.admin_user, "pass": args.admin_pass})
    print("[API] 登录成功")

    loaded = client.get_json("load").get("obj", {})
    existing_settings = loaded.get("settings") or {}
    existing_tls_by_name = {t.get("name"): t for t in (loaded.get("tls") or []) if t.get("name")}
    existing_inb_by_tag = {i.get("tag"): i for i in (loaded.get("inbounds") or []) if i.get("tag")}
    existing_clients = loaded.get("clients") or []

    # 1. 保存订阅模板与基础开关（若已是随机 /s_ 或 /p_ 路径则幂等保留，防止重跑破坏已分发链接）
    cur_sub_path = str(existing_settings.get("subPath") or "")
    cur_web_path = str(existing_settings.get("webPath") or "")
    if args.harden:
        sub_path = cur_sub_path if (cur_sub_path.startswith("/s_") and len(cur_sub_path) >= 10) else f"/s_{rand_str(8)}/"
        web_path = cur_web_path if (cur_web_path.startswith("/p_") and len(cur_web_path) >= 12) else f"/p_{rand_str(10)}/"
    else:
        sub_path = cur_sub_path or "/sub/"
        web_path = args.web_path

    base_settings = {
        "subURI": f"http://{args.vps_ip}:{args.sub_port}{sub_path}",
        "subShowInfo": "true",
        "subClashUdp": "true",
        "subClashNoDefGrp": "true",
        "subClashSprtAll": "true",
        "subRemarkPrefix": "false",
        "subUpdates": "12",
        "timeLocation": args.tz,
        "subClashExt": clash_template,
    }
    client.post_form("save", {"object": "settings", "action": "set", "data": json.dumps(base_settings)})
    print("[API] Clash 订阅模板与基础设置已保存")

    # 2. 幂等创建/更新双协议 TLS 模板
    def upsert_tls(name: str, payload: dict) -> int:
        if name in existing_tls_by_name:
            tid = int(existing_tls_by_name[name]["id"])
            payload_with_id = dict(payload, id=tid)
            client.post_form("save", {"object": "tls", "action": "edit", "data": json.dumps(payload_with_id)})
            return tid
        res = client.post_form("save", {"object": "tls", "action": "new", "data": json.dumps(payload)})
        return int([t["id"] for t in res["obj"]["tls"] if t["name"] == name][-1])

    tls_hy2 = {
        "name": "HY2-SelfSigned",
        "server": {
            "enabled": True,
            "server_name": args.hy2_sni,
            "certificate_path": args.cert_path,
            "key_path": args.key_path,
        },
        "client": {"enabled": True, "server_name": args.hy2_sni, "insecure": True},
    }
    hy2_tls_id = upsert_tls("HY2-SelfSigned", tls_hy2)

    # 若已有 VLESS-Reality 模板且含有效密钥对，则优先复用，防止幂等重跑重置客户端公钥
    prev_vless_tls = existing_tls_by_name.get("VLESS-Reality") or {}
    prev_srv_reality = ((prev_vless_tls.get("server") or {}).get("reality") or {})
    prev_cli_reality = ((prev_vless_tls.get("client") or {}).get("reality") or {})
    if (
        prev_srv_reality.get("private_key")
        and prev_cli_reality.get("public_key")
        and prev_cli_reality.get("short_id")
    ):
        priv_key = prev_srv_reality["private_key"]
        pub_key = prev_cli_reality["public_key"]
        short_id = prev_cli_reality["short_id"]
    else:
        priv_key, pub_key, short_id = generate_reality_keypair()

    tls_vless = {
        "name": "VLESS-Reality",
        "server": {
            "enabled": True,
            "server_name": args.reality_domain,
            "reality": {
                "enabled": True,
                "handshake": {"server": args.reality_domain, "server_port": 443},
                "private_key": priv_key,
                "short_id": [short_id],
            },
        },
        "client": {
            "enabled": True,
            "server_name": args.reality_domain,
            "utls": {"enabled": True, "fingerprint": "chrome"},
            "reality": {"enabled": True, "public_key": pub_key, "short_id": short_id},
        },
    }
    vless_tls_id = upsert_tls("VLESS-Reality", tls_vless)
    print(f"[API] TLS 就绪: HY2(id={hy2_tls_id}), VLESS-Reality(id={vless_tls_id})")

    # 3. 幂等创建/更新入站（addrs[].remark 必须为空字符串，防止节点名重复拼接）
    hy2_obfs_pwd = ""
    hy2_obfs_cfg = None
    if not args.no_hy2_obfs:
        hy2_obfs_pwd = rand_str(24, "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789")
        hy2_obfs_cfg = {"type": "salamander", "password": hy2_obfs_pwd}

    def upsert_inbound(payload: dict) -> int:
        tag = payload["tag"]
        if tag in existing_inb_by_tag:
            iid = int(existing_inb_by_tag[tag]["id"])
            payload_with_id = dict(payload, id=iid)
            client.post_form("save", {"object": "inbounds", "action": "edit", "data": json.dumps(payload_with_id)})
            return iid
        r = client.post_form("save", {"object": "inbounds", "action": "new", "data": json.dumps(payload)})
        return int([i["id"] for i in r["obj"]["inbounds"] if i["tag"] == tag][-1])

    def build_hy2_inbound(tag: str, port: int) -> dict:
        nonlocal hy2_obfs_pwd, hy2_obfs_cfg
        prev_inb = existing_inb_by_tag.get(tag) or {}
        prev_obfs = prev_inb.get("obfs") if isinstance(prev_inb.get("obfs"), dict) else None
        if hy2_obfs_cfg and prev_obfs and prev_obfs.get("type") == "salamander" and prev_obfs.get("password"):
            hy2_obfs_pwd = str(prev_obfs["password"])
            hy2_obfs_cfg = {"type": "salamander", "password": hy2_obfs_pwd}

        use_brutal = args.hy2_server_up > 0 or args.hy2_server_down > 0
        out_json = {
            "type": "hysteria2",
            "tag": tag,
            "server": args.vps_ip,
            "server_port": port,
        }
        if use_brutal:
            if args.hy2_client_up > 0:
                out_json["up_mbps"] = args.hy2_client_up
            if args.hy2_client_down > 0:
                out_json["down_mbps"] = args.hy2_client_down
        if hy2_obfs_cfg:
            out_json["obfs"] = hy2_obfs_cfg
        if args.hy2_hop_range:
            out_json["server_ports"] = [args.hy2_hop_range]
            out_json["hop_interval"] = args.hy2_hop_interval
        payload = {
            "type": "hysteria2",
            "tag": tag,
            "enable": True,
            "listen": "::",
            "listen_port": port,
            "ignore_client_bandwidth": not use_brutal,
            "tls_id": hy2_tls_id,
            "addrs": [{"server": args.vps_ip, "server_port": port, "remark": ""}],
            "out_json": out_json,
        }
        if use_brutal:
            if args.hy2_server_up > 0:
                payload["up_mbps"] = args.hy2_server_up
            if args.hy2_server_down > 0:
                payload["down_mbps"] = args.hy2_server_down
        if hy2_obfs_cfg:
            payload["obfs"] = hy2_obfs_cfg
        return payload

    inbound_ids = []
    if args.mode == "hot-swap-init":
        in_tmp = build_hy2_inbound(f"{args.node_prefix}-HY2-tmp", args.tmp_hy2_port)
        inbound_ids.append(upsert_inbound(in_tmp))
        print(f"[API] 热切临时入站已就绪: {in_tmp['tag']} (UDP {args.tmp_hy2_port})")
    else:
        in_hy2 = build_hy2_inbound(f"{args.node_prefix}-HY2", args.hy2_port)
        inbound_ids.append(upsert_inbound(in_hy2))

        in_vless = {
            "type": "vless",
            "tag": f"{args.node_prefix}-VLESS",
            "enable": True,
            "listen": "::",
            "listen_port": args.vless_port,
            "tls_id": vless_tls_id,
            "addrs": [{"server": args.vps_ip, "server_port": args.vless_port, "remark": ""}],
        }
        inbound_ids.append(upsert_inbound(in_vless))
        print(f"[API] 正式双入站已就绪: HY2(UDP {args.hy2_port}, obfs={'salamander' if hy2_obfs_cfg else 'none'}) & VLESS(TCP {args.vless_port})")

    # 4. 幂等批量创建/更新高熵随机 Token 用户（防串号）
    expiry_ts = parse_expiry_unix(args.expiry, args.tz)
    created_users = []
    for spec in [s.strip() for s in args.users.split(",") if s.strip()]:
        parts = spec.split(":")
        label = parts[0]
        gb = int(parts[1]) if len(parts) > 1 else 0
        grp = parts[2] if len(parts) > 2 else "friends"
        desc = f"{label} - {'unlimited' if gb == 0 else f'{gb}GB'}"

        matched = next(
            (c for c in existing_clients if str(c.get("desc") or "").startswith(f"{label} - ")),
            None,
        )
        if matched and matched.get("name"):
            token = str(matched["name"])
            prev_cfg = matched.get("config") if isinstance(matched.get("config"), dict) else {}
            hy2_pwd = ((prev_cfg.get("hysteria2") or {}).get("password")) or secrets.token_hex(12)
            vless_uuid = ((prev_cfg.get("vless") or {}).get("uuid")) or str(uuid.uuid4())
            action = "edit"
        else:
            token = f"{label[0].lower() if label[0].isalpha() else 'u'}{rand_str(15)}"
            hy2_pwd = secrets.token_hex(12)
            vless_uuid = str(uuid.uuid4())
            action = "new"

        payload = {
            "enable": True,
            "name": token,
            "desc": desc,
            "group": grp,
            "volume": gb * 1024 * 1024 * 1024,
            "expiry": expiry_ts,
            "inbounds": inbound_ids,
            "links": matched.get("links") if (matched and isinstance(matched.get("links"), list)) else [],
            "config": {
                "hysteria2": {"name": token, "password": hy2_pwd},
                "vless": {"name": token, "uuid": vless_uuid, "flow": "xtls-rprx-vision"},
            },
        }
        if action == "edit" and matched:
            payload["id"] = int(matched["id"])
        client.post_form("save", {"object": "clients", "action": action, "data": json.dumps(payload)})
        created_users.append({
            "label": label,
            "token": token,
            "gb": gb,
            "sub_url": f"http://{args.vps_ip}:{args.sub_port}{sub_path}{token}?format=clash",
        })
    print(f"[API] 已就绪 {len(created_users)} 个高熵随机订阅用户")

    # 5. 可选全套面板安全加固（使用独立面板证书解耦 2095 与 8443 指纹）
    final_admin_user = args.admin_user
    final_admin_pass = args.admin_pass
    final_panel_scheme = "http"
    if args.harden:
        final_admin_user = f"ops_{rand_str(6)}"
        final_admin_pass = strong_password(20)
        client.post_form(
            "changePass",
            {"oldPass": args.admin_pass, "newUsername": final_admin_user, "newPass": final_admin_pass},
        )
        hardened_settings = dict(base_settings)
        hardened_settings.update({
            "webPath": web_path,
            "subPath": sub_path,
            "webCertFile": args.panel_cert_path,
            "webKeyFile": args.panel_key_path,
            "sessionMaxAge": "120",
        })
        if args.panel_listen:
            hardened_settings["webListen"] = args.panel_listen
        client.post_form("save", {"object": "settings", "action": "set", "data": json.dumps(hardened_settings)})
        final_panel_scheme = "https"
        if args.no_restart:
            print("[API] 面板安全加固已提交（将由后续 systemd 重启统一生效）")
        else:
            client.post_form("restartApp", {})
            print("[API] 面板安全加固已提交并触发平滑重启，等待端口就绪...")
            time.sleep(1.5)
            wait_port_ready("127.0.0.1", args.panel_port, timeout_sec=10.0)

    panel_host = args.panel_listen if args.panel_listen == "127.0.0.1" else args.vps_ip
    print("\n================ 部署交付清单（请妥善离线保存） ================")
    print(f"PANEL_URL  = {final_panel_scheme}://{panel_host}:{args.panel_port}{web_path}")
    print(f"ADMIN_USER = {final_admin_user}")
    print(f"ADMIN_PASS = {final_admin_pass}")
    print(f"REALITY_PUB= {pub_key}")
    print(f"SHORT_ID   = {short_id}")
    if hy2_obfs_pwd:
        print(f"HY2_OBFS   = salamander ({hy2_obfs_pwd})")
    if args.hy2_hop_range:
        print(f"HY2_HOP    = {args.hy2_hop_range} ({args.hy2_hop_interval})")
    print("SUBSCRIPTIONS:")
    for u in created_users:
        print(f"  - {u['label']} ({'无限' if u['gb'] == 0 else str(u['gb']) + 'GB'}): {u['sub_url']}")
    print("===============================================================")


if __name__ == "__main__":
    main()
