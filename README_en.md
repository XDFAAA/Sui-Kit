<div align="center">

# vps-sui-deploy-kit

**Production-ready `s-ui` (Hysteria 2 + VLESS Reality) deployment kit — one-click script, AI automation, and Agent Skill.**

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![OS](https://img.shields.io/badge/OS-Debian%2012%2F13%20%7C%20Ubuntu%2022.04%2B-orange.svg)](#quick-start)
[![Core](https://img.shields.io/badge/Core-s--ui%20%2B%20sing--box-brightgreen.svg)](https://github.com/alireza0/s-ui)
[![Protocols](https://img.shields.io/badge/Protocols-Hysteria%202%20%2B%20VLESS%20Reality-purple.svg)](#why-this-kit)
[![Agent Skill](https://img.shields.io/badge/AI%20Ready-Agent%20Skill-0ea5e9.svg)](SKILL.md)

[简体中文](README.md) | **English**

[Quick Start](#-quick-start) · [Why This Kit](#-why-this-kit) · [Architecture](#-architecture) · [Protocol Selection](#-protocol-selection) · [Docs](#-structure--documentation) · [FAQ](#-faq)

</div>

---

Deploy a clean, hardened dual-protocol proxy stack on any 1 GiB+ Debian/Ubuntu VPS in **1–2 minutes** — complete with **Hysteria 2** (loss-tolerant UDP), **VLESS + Reality** (TCP 443 fallback), **multi-user Clash split-tunneling subscriptions**, **HTTPS panel hardening**, **UFW firewall**, and **low-memory tuning**.

Choose the workflow that fits you best: run a single interactive shell script without AI, hand the repo to your coding agent, or install it as a reusable Agent Skill.

---

## ⚡ Quick Start

### Option 1 — One-Click Script (No AI Required)

SSH into a fresh Debian 12/13 or Ubuntu 22.04+ VPS as `root` and run:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/XDFAAA/vps-sui-deploy-kit/main/deploy.sh)
```

Or clone first:

```bash
git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git
cd vps-sui-deploy-kit && ./deploy.sh
```

> Auto-detects public IPv4 and SSH port, accepts sane defaults on Enter, sets up BBR + 1 GB Swap + `tmux ops`, installs `s-ui`, generates TLS/Reality keys, hardens the HTTPS panel & UFW firewall, and runs post-deploy health checks.

---

### Option 2 — Hand It to Your AI Agent (Supports Zero-Downtime Hot Swap)

Using Antigravity, Claude Code, or Codex? Pass this repository and the prompt below to your agent. Even if your current session routes through an existing proxy on the same VPS, the agent follows a **dual-active hot-swap** flow with zero disconnect and live `tmux` visibility.

<details>
<summary><b>📋 Copy-ready prompt for AI agents</b></summary>

```text
Read https://github.com/XDFAAA/vps-sui-deploy-kit (SKILL.md and docs/05-ai-pitfalls-and-gates.md), then deploy this s-ui dual-protocol proxy stack while enforcing every safety rule and verification gate.

Target VPS parameters:
- Public IPv4: <VPS_IP>
- SSH Port: <SSH_PORT, e.g. 22 or 30022>
- Mode: <fresh / hot-swap>
- Node Prefix: <e.g. ISP-US>
- Ports: HY2 UDP 8443 / VLESS TCP 443 / Panel TCP 2095 / Sub TCP 2096
- SNI / Reality Target: bing.com / www.apple.com
- Quota & Expiry: <e.g. 1024 GB / 2027-01-21>
- Accounts:
  1. Primary (me): 1024 GB, expiry matching VPS
  2. Sub-accounts: <e.g. user1 100GB, user2 150GB, expiry matching VPS>
- Enable live tmux ops session: yes
```

</details>

---

### Option 3 — Install as a Reusable Agent Skill

The repository ships with a standard [`SKILL.md`](SKILL.md). Clone it into your agent's global skills directory once:

```powershell
# Windows (Antigravity)
git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git "$env:USERPROFILE\.gemini\config\skills\vps-sui-deploy"
```

```bash
# macOS / Linux
git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git ~/.gemini/config/skills/vps-sui-deploy
```

Next time you provision a new server, simply ask: *"Use `vps-sui-deploy` to set up `<VPS_IP>`."*

---

## 🎯 Why This Kit

Most one-click scripts stop at "it connects". This kit solves the operational, security, and multi-device edge cases that surface in daily use:

| Challenge | Typical Setup | How This Kit Solves It |
|---|---|---|
| **High-loss cross-border routes** | Single TCP protocol slows down severely under packet loss (`800–1800 ms`) | **HY2 (UDP 8443) primary + VLESS Reality (TCP 443) fallback**: ~280–350 ms under 20% loss, instant TCP fallback when UDP is throttled |
| **Subscription URL enumeration** | Predictable default paths (`/sub/<name>`) are easy to probe or guess | **Randomized prefix `/s_<8-char>/` + 16-char high-entropy user tokens** (`32¹⁶` keyspace); human labels live only in descriptions |
| **Bandwidth waste & split tunneling** | Raw node links lack routing rules, sending local/domestic traffic overseas | Built-in **Clash YAML template** (`AI-ISP` group + `GEOSITE,cn` / `GEOIP,CN` direct + `all` auto-expansion), ready out of the box |
| **Exposed plaintext admin panel** | Default `http://IP:2095/app/` is scanned constantly and transmits plaintext credentials | **HTTPS panel + randomized path `/p_<10-char>/` + 20-char strong password + 120-min session timeout**; subscription port stays HTTP for zero-friction client import |
| **1 GiB VPS memory stability** | Unbounded journald logs and lazy Go GC risk OOM under concurrent load | **1 GB Swap** + **`journald` caps (`16M`/`30M`)** + upgrade-safe systemd drop-in **`GOMEMLIMIT=384MiB`** |
| **Client UI false-red warnings** | `total=0` / `expire=0` renders as red `0 B` & `1970/1/1` in clients like Karing | Explicit quota and VPS expiry date configured per account for clean usage bars |
| **Client config drift & restrictive firewalls** | Hardcoded nodes in override scripts break subscription updates; restrictive networks block direct non-standard SSH / HTTPS panel ports | **Pure rule-overlay script** (zero hardcoded secrets) + `AND` rule keeping only `<VPS_IP>:<SUB_PORT>` direct while routing SSH & HTTPS panel via proxy |
| **Opaque remote operations** | Blind background SSH commands are hard to inspect | Pre-configured **`tmux ops` shared session** (`tmux attach -t ops`) with mouse scroll for real-time visibility and instant takeover |

---

## 🏗️ Architecture

```mermaid
flowchart LR
    subgraph Clients["Multi-Device Clients (Clean Separation)"]
        Win["Windows · Clash Verge\n(Subscription + Pure Rule Overlay)"]
        iOS["iOS · Clash Mi / Karing\n(Native Clash Subscription)"]
        SubAcc["Sub-Account Devices\n(Isolated Token & Quota)"]
    end

    subgraph Routing["Client Split-Tunneling"]
        AI["AI-ISP Group\nClaude / ChatGPT / Gemini"]
        Proxy["Proxy Group\nGlobal / Proxied SSH & Panel"]
        Direct["DIRECT\nLocal / Domestic / Intranet"]
    end

    subgraph VPS["VPS · Debian 12/13 (1 GiB Friendly · UFW 5-Port Allowlist)"]
        HY2["Hysteria 2 · UDP 8443\nPrimary · Self-Signed + SHA256 Pin"]
        VLESS["VLESS + Reality · TCP 443\nFallback · www.apple.com"]
        Panel["s-ui HTTPS Panel · TCP 2095\nRandom Path / Strong Pass / 120m TTL"]
        Sub["s-ui Sub Server · TCP 2096\nRandom Prefix / High-Entropy Tokens"]
        Ops["tmux ops + 1GB Swap\njournald Caps + GOMEMLIMIT=384M"]
    end

    Win --> Routing
    iOS --> Routing
    SubAcc --> Routing
    AI --> HY2
    Proxy --> HY2
    Proxy -.->|When UDP is throttled| VLESS
    Clients -.->|Direct Profile Sync| Sub
```

---

## 📶 Protocol Selection

Set both **`Proxy`** and **`AI-ISP`** groups according to your current connection:

| Network | Recommended Node | Notes |
|---|---|---|
| **Wired Ethernet** | **`<Prefix>-HY2`** | Best throughput and lowest latency on lossy routes (~280–350 ms) |
| **WiFi** | **`<Prefix>-HY2`** | Broadband rarely throttles UDP; smooth streaming and AI responses |
| **Cellular (4G/5G)** | Try **`HY2`**, switch to **`VLESS`** if throttled | Mobile carriers occasionally apply UDP QoS during peak hours; TCP 443 Reality stays rock-solid |

---

## 📁 Structure & Documentation

```text
vps-sui-deploy-kit/
├── deploy.sh                          # Interactive one-click installer + post-deploy self-check
├── SKILL.md                           # Standard Agent Skill definition, safety guardrails & gates
├── scripts/                           # Modular, syntax-checked deployment scripts (LF enforced)
│   ├── 01_vps_init.sh                 #   BBR + fq, 1 GB Swap, journald caps, tmux ops session
│   ├── 02_install_sui.sh              #   Safe s-ui install (guards running sing-box on hot-swap)
│   ├── 03_configure_sui_api.py        #   s-ui API orchestrator (TLS, Reality, dual inbounds, hardening)
│   └── 04_harden_ufw_and_mem.sh       #   UFW 5-port allowlist (SSH first) + GOMEMLIMIT drop-in
├── templates/                         # 100% sanitized templates
│   ├── clash-sub-template.yaml        #   s-ui "Settings -> Clash Subscription" YAML template
│   └── clash-verge-global-script.js   #   Windows Clash Verge pure rule-overlay script
└── docs/                              # Step-by-step manuals (Chinese)
    ├── 01-vps-bootstrap-and-sui.md    #   Bootstrap, tmux ops, fresh install vs zero-downtime hot-swap
    ├── 02-protocols-and-users.md      #   Dual protocols, high-entropy accounts & Clash expansion
    ├── 03-security-and-tuning.md      #   HTTPS panel hardening, UFW firewall & 1 GiB memory guide
    ├── 04-client-setup-and-ops.md     #   Windows / iOS setup & day-2 panel operations
    └── 05-ai-pitfalls-and-gates.md    #   10 production pitfalls & 6 mandatory verification gates
```

---

## ❓ FAQ

<details>
<summary><b>1. Why does the browser show a certificate warning on the HTTPS panel?</b></summary>

Expected behavior. Port `2095` reuses the self-signed ECDSA certificate to encrypt admin logins in transit (protecting credentials on untrusted networks). Click **Advanced → Proceed**. Port `2096` intentionally stays HTTP so Clash clients without a custom domain can import subscriptions cleanly.

</details>

<details>
<summary><b>2. Where are the Clash routing rules stored in s-ui? Does changing the admin password affect subscriptions?</b></summary>

- **Clash routing rules**: Go to **Settings (gear icon) → Clash Subscription** (top-right tab). Note that the left sidebar **Routing** menu only governs server-side outbound routing, not client Clash rules.
- **Admin password**: Changing it under **Admins** only affects panel login; active user subscriptions and proxy connections are unaffected.

</details>

<details>
<summary><b>3. Why does the VPS provider dashboard show 70%+ memory usage on a 1 GiB instance?</b></summary>

Hypervisor dashboards count Linux page cache (`buff/cache`) as "used". Check `free -h` inside the VPS and focus on **`available`** and **`Swap used`**: after tuning, real process RSS sits around ~290–320 MiB with ~650+ MiB immediately available (`s-ui` uses ~65–90 MiB) and `0 B` Swap used.

</details>

<details>
<summary><b>4. How are multi-user subscriptions isolated and rotated?</b></summary>

In **Clients**, click the **QR Code icon → Subscription → Clash Subscription** to copy an account's `?format=clash` link. Because both the subscription prefix and each client identifier are high-entropy random strings, accounts cannot be enumerated. To revoke a leaked link, regenerate that client's name or reset its credentials in the panel.

</details>

---

## 🔒 Security & Compliance

- **Zero secrets in repo**: No real IPs, keys, certificates, or tokens are committed; all credentials are generated locally on your VPS at deploy time.
- Store the generated panel credentials and primary subscription link securely offline.
- Intended strictly for lawful personal network engineering, developer tooling access, and self-hosted infrastructure management.

## 📄 License

Released under the [MIT License](LICENSE). If this saved you hours of troubleshooting, feel free to leave a ⭐ Star!
