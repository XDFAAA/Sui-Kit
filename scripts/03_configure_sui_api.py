#!/usr/bin/env python3
"""
03_configure_sui_api.py — 通过 s-ui 官方 HTTP API 自动化完成：
  1. 准备自签 HY2 证书（若已存在则复用）与全新的 VLESS Reality X25519 密钥对
  2. 写入定制 Clash 订阅模板（subClashExt）及推荐订阅开关
  3. 创建 HY2 + VLESS Reality 双入站（或 hot-swap-init 模式的临时 HY2 过渡入站）
  4. 批量创建高熵防串号随机 Token 用户（支持指定流量上限 GB 与到期日期）
  5. 执行面板全套安全加固：随机 webPath/subPath、面板 HTTPS、20 位强密码、120 分钟会话超时、重启生效

用法示例（全新 VPS 一次性全配 + 加固）：
  python3 03_configure_sui_api.py \
    --vps-ip 1.2.3.4 \
    --admin-user init_xxxx --admin-pass 'xxxx' \
    --node-prefix 'ISP-SaltLake' \
    --hy2-port 8443 --vless-port 443 \
    --hy2-sni bing.com --reality-domain www.apple.com \
    --expiry 2027-01-21 \
    --users 'me:1024:owner,friend1:100:friends,friend2:100:friends' \
    --template ../templates/clash-sub-template.yaml \
    --harden

用法示例（热切第 1 步：仅建临时 HY2 8444 入站与主账号，暂不改面板路径/密码）：
  python3 03_configure_sui_api.py \
    --vps-ip 1.2.3.4 \
    --admin-user init_xxxx --admin-pass 'xxxx' \
    --node-prefix 'ISP-SaltLake' \
    --mode hot-swap-init --tmp-hy2-port 8444 \
    --expiry 2027-01-21 \
    --users 'me:1024:owner' \
    --template ../templates/clash-sub-template.yaml
"""

import argparse
import base64
import datetime
import http.cookiejar
import json
import os
import secrets
import string
import subprocess
import time
import urllib.parse
import urllib.request
import uuid

SAFE_ALPHABET = "abcdefghjkmnpqrstuvwxyz23456789"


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


def ensure_hy2_cert(cert_path: str, key_path: str, sni: str) -> None:
    if os.path.exists(cert_path) and os.path.exists(key_path):
        print(f"[CERT] 复用现有证书: {cert_path}")
        return
    os.makedirs(os.path.dirname(cert_path), exist_ok=True)
    subprocess.run(
        [
            "openssl", "req", "-x509", "-nodes", "-newkey", "ec",
            "-pkeyopt", "ec_paramgen_curve:prime256v1",
            "-keyout", key_path, "-out", cert_path,
            "-days", "3650", "-subj", f"/CN={sni}",
        ],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    os.chmod(key_path, 0o600)
    print(f"[CERT] 已生成 10 年期自签 ECDSA 证书 (CN={sni}): {cert_path}")


def generate_reality_keypair() -> tuple[str, str, str]:
    """生成标准 X25519 Reality 密钥对（Base64URL 无填充）及 8 字节十六进制 ShortID。"""
    # 优先用 openssl 生成标准 X25519 密钥对，不依赖外部 sing-box 命令
    priv_pem = subprocess.check_output(
        ["openssl", "genpkey", "-algorithm", "X25519"], stderr=subprocess.DEVNULL
    )
    priv_der = subprocess.check_output(
        ["openssl", "pkey", "-outform", "DER"], input=priv_pem, stderr=subprocess.DEVNULL
    )
    pub_der = subprocess.check_output(
        ["openssl", "pkey", "-pubout", "-outform", "DER"], input=priv_pem, stderr=subprocess.DEVNULL
    )
    priv_raw = priv_der[-32:]
    pub_raw = pub_der[-32:]
    b64u = lambda b: base64.urlsafe_b64encode(b).decode("ascii").rstrip("=")
    short_id = secrets.token_hex(8)
    return b64u(priv_raw), b64u(pub_raw), short_id


def parse_expiry_unix(expiry_str: str) -> int:
    if not expiry_str or expiry_str == "0":
        return 0
    dt = datetime.datetime.strptime(expiry_str, "%Y-%m-%d").replace(
        hour=23, minute=59, second=59, tzinfo=datetime.timezone(datetime.timedelta(hours=8))
    )
    return int(dt.timestamp())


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
    parser = argparse.ArgumentParser(description="Automate s-ui setup & security hardening via API")
    parser.add_argument("--vps-ip", required=True, help="VPS 公网 IPv4")
    parser.add_argument("--panel-port", type=int, default=2095)
    parser.add_argument("--sub-port", type=int, default=2096)
    parser.add_argument("--web-path", default="/app/")
    parser.add_argument("--admin-user", required=True)
    parser.add_argument("--admin-pass", required=True)
    parser.add_argument("--node-prefix", default="ISP-Node")
    parser.add_argument("--hy2-port", type=int, default=8443)
    parser.add_argument("--hy2-hop-range", default="", help="可选 HY2 端口跳跃范围（如 20000:50000），需配合 UFW DNAT")
    parser.add_argument("--hy2-hop-interval", default="30s", help="HY2 端口跳跃间隔（默认 30s）")
    parser.add_argument("--no-hy2-obfs", action="store_true", help="禁用 HY2 Salamander UDP 混淆（默认开启抗移动 5G DPI）")
    parser.add_argument("--hy2-server-up", type=int, default=0, help="可选 Brutal 服务端上行上限 Mbps（默认 0 = 自适应 BBR，实测更快且防超发丢包）")
    parser.add_argument("--hy2-server-down", type=int, default=0, help="可选 Brutal 服务端下行上限 Mbps（默认 0 = 自适应 BBR）")
    parser.add_argument("--hy2-client-up", type=int, default=0, help="可选 Brutal 客户端上行上限 Mbps（默认 0 = 自适应 BBR）")
    parser.add_argument("--hy2-client-down", type=int, default=0, help="可选 Brutal 客户端下行上限 Mbps（默认 0 = 自适应 BBR）")
    parser.add_argument("--vless-port", type=int, default=443)
    parser.add_argument("--tmp-hy2-port", type=int, default=8444)
    parser.add_argument("--hy2-sni", default="bing.com")
    parser.add_argument("--reality-domain", default="www.apple.com")
    parser.add_argument("--cert-path", default="/etc/sing-box/hy2.crt")
    parser.add_argument("--key-path", default="/etc/sing-box/hy2.key")
    parser.add_argument("--expiry", default="0", help="到期日 YYYY-MM-DD（建议填 VPS 到期日防客户端标红）或 0")
    parser.add_argument("--users", default="me:1024:owner", help="逗号分隔 label:GB:group，如 me:1024:owner,friend1:100:friends")
    parser.add_argument("--template", required=True, help="Clash 订阅扩展模板 YAML 文件路径")
    parser.add_argument("--mode", choices=["fresh", "hot-swap-init"], default="fresh")
    parser.add_argument("--harden", action="store_true", help="同时执行随机路径、HTTPS 面板、强密码与会话超时加固")
    args = parser.parse_args()

    with open(args.template, "r", encoding="utf-8") as f:
        clash_template = f.read()

    ensure_hy2_cert(args.cert_path, args.key_path, args.hy2_sni)
    priv_key, pub_key, short_id = generate_reality_keypair()

    client = SuiClient(args.vps_ip, args.panel_port, args.web_path)
    client.post_form("login", {"user": args.admin_user, "pass": args.admin_pass})
    print("[API] 登录成功")

    # 1. 保存订阅模板与基础开关
    sub_path = f"/s_{rand_str(8)}/" if args.harden else "/sub/"
    web_path = f"/p_{rand_str(10)}/" if args.harden else args.web_path

    base_settings = {
        "subURI": f"http://{args.vps_ip}:{args.sub_port}{sub_path}",
        "subShowInfo": "true",
        "subClashUdp": "true",
        "subClashNoDefGrp": "true",
        "subClashSprtAll": "true",
        "subRemarkPrefix": "false",
        "subUpdates": "12",
        "timeLocation": "Asia/Shanghai",
        "subClashExt": clash_template,
    }
    client.post_form("save", {"object": "settings", "action": "set", "data": json.dumps(base_settings)})
    print("[API] Clash 订阅模板与基础设置已保存")

    # 2. 创建双协议 TLS 模板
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
    res_t1 = client.post_form("save", {"object": "tls", "action": "new", "data": json.dumps(tls_hy2)})
    hy2_tls_id = [t["id"] for t in res_t1["obj"]["tls"] if t["name"] == "HY2-SelfSigned"][-1]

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
    res_t2 = client.post_form("save", {"object": "tls", "action": "new", "data": json.dumps(tls_vless)})
    vless_tls_id = [t["id"] for t in res_t2["obj"]["tls"] if t["name"] == "VLESS-Reality"][-1]
    print(f"[API] TLS 创建完成: HY2(id={hy2_tls_id}), VLESS-Reality(id={vless_tls_id})")

    # 3. 创建入站（注意 addrs[].remark 必须为空字符串，否则节点名会与 tag 重复拼接）
    hy2_obfs_pwd = ""
    hy2_obfs_cfg = None
    if not args.no_hy2_obfs:
        hy2_obfs_pwd = rand_str(24, "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789")
        hy2_obfs_cfg = {"type": "salamander", "password": hy2_obfs_pwd}

    def build_hy2_inbound(tag: str, port: int) -> dict:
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
        r = client.post_form("save", {"object": "inbounds", "action": "new", "data": json.dumps(in_tmp)})
        inbound_ids.append([i["id"] for i in r["obj"]["inbounds"] if i["tag"] == in_tmp["tag"]][-1])
        print(f"[API] 热切临时入站已创建: {in_tmp['tag']} (UDP {args.tmp_hy2_port})")
    else:
        in_hy2 = build_hy2_inbound(f"{args.node_prefix}-HY2", args.hy2_port)
        r1 = client.post_form("save", {"object": "inbounds", "action": "new", "data": json.dumps(in_hy2)})
        inbound_ids.append([i["id"] for i in r1["obj"]["inbounds"] if i["tag"] == in_hy2["tag"]][-1])

        in_vless = {
            "type": "vless",
            "tag": f"{args.node_prefix}-VLESS",
            "enable": True,
            "listen": "::",
            "listen_port": args.vless_port,
            "tls_id": vless_tls_id,
            "addrs": [{"server": args.vps_ip, "server_port": args.vless_port, "remark": ""}],
        }
        r2 = client.post_form("save", {"object": "inbounds", "action": "new", "data": json.dumps(in_vless)})
        inbound_ids.append([i["id"] for i in r2["obj"]["inbounds"] if i["tag"] == in_vless["tag"]][-1])
        print(f"[API] 正式双入站已创建: HY2(UDP {args.hy2_port}, obfs={'salamander' if hy2_obfs_cfg else 'none'}) & VLESS(TCP {args.vless_port})")

    # 4. 批量创建高熵随机 Token 用户（防串号）
    expiry_ts = parse_expiry_unix(args.expiry)
    created_users = []
    for spec in [s.strip() for s in args.users.split(",") if s.strip()]:
        parts = spec.split(":")
        label = parts[0]
        gb = int(parts[1]) if len(parts) > 1 else 0
        grp = parts[2] if len(parts) > 2 else "friends"
        token = f"{label[0].lower() if label[0].isalpha() else 'u'}{rand_str(15)}"
        hy2_pwd = secrets.token_hex(12)
        vless_uuid = str(uuid.uuid4())
        desc = f"{label} - {'unlimited' if gb == 0 else f'{gb}GB'}"
        payload = {
            "enable": True,
            "name": token,
            "desc": desc,
            "group": grp,
            "volume": gb * 1024 * 1024 * 1024,
            "expiry": expiry_ts,
            "inbounds": inbound_ids,
            "links": [],  # 必须显式传空数组，否则 s-ui 反序列化报 unexpected end of JSON input
            "config": {
                "hysteria2": {"name": token, "password": hy2_pwd},
                "vless": {"name": token, "uuid": vless_uuid, "flow": "xtls-rprx-vision"},
            },
        }
        client.post_form("save", {"object": "clients", "action": "new", "data": json.dumps(payload)})
        created_users.append({
            "label": label,
            "token": token,
            "gb": gb,
            "sub_url": f"http://{args.vps_ip}:{args.sub_port}{sub_path}{token}?format=clash",
        })
    print(f"[API] 已创建 {len(created_users)} 个高熵随机订阅用户")

    # 5. 可选全套面板安全加固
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
            "webCertFile": args.cert_path,
            "webKeyFile": args.key_path,
            "sessionMaxAge": "120",
        })
        client.post_form("save", {"object": "settings", "action": "set", "data": json.dumps(hardened_settings)})
        client.post_form("restartApp", {})
        final_panel_scheme = "https"
        print("[API] 面板安全加固已提交并触发平滑重启，等待 4 秒...")
        time.sleep(4)

    print("\n================ 部署交付清单（请妥善离线保存） ================")
    print(f"PANEL_URL  = {final_panel_scheme}://{args.vps_ip}:{args.panel_port}{web_path}")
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
