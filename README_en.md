<div align="center">

# vps-sui-deploy-kit

**Bring any cheap VPS — deploy your own fast, private proxy in 1–2 minutes. Say goodbye to sketchy proxy subscriptions, peak-hour congestion, and shared-IP AI bans.**

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![OS](https://img.shields.io/badge/OS-Debian%2012%2F13%20%7C%20Ubuntu%2022.04%2B-orange.svg)](#-3-easy-ways-to-get-started)
[![Core](https://img.shields.io/badge/Core-s--ui%20%2B%20sing--box-brightgreen.svg)](https://github.com/alireza0/s-ui)
[![Protocols](https://img.shields.io/badge/Protocols-Hysteria%202%20%2B%20VLESS%20Reality-purple.svg)](#-under-the-hood-for-power-users)
[![Agent Skill](https://img.shields.io/badge/AI%20Ready-Agent%20Skill-0ea5e9.svg)](SKILL.md)

[简体中文](README.md) | **English**

[Highlights](#-why-self-host-with-this-kit) · [Quick Start](#-3-easy-ways-to-get-started) · [Daily Usage](#-everyday-client-selection) · [Under the Hood](#-under-the-hood-for-power-users) · [Architecture](#-architecture) · [Docs](#-structure--documentation) · [FAQ](#-faq) · [Changelog](CHANGELOG.md)

</div>

---

Tired of paying for unreliable third-party proxy subscriptions that throttle at peak hours, vanish overnight, or get your **Claude / ChatGPT / Gemini** accounts flagged because hundreds of strangers share the same IP?

All you need is a single inexpensive **VPS / cloud server** (**1 GiB RAM is plenty — no domain name and no Linux sysadmin experience required**). Run one command or hand the repo to your AI assistant, and in **1–2 minutes** you get a private, fast, hardened proxy stack with a web dashboard and QR-code subscriptions for all your devices.

---

## ✨ Why Self-Host With This Kit?

- 🚀 **No Third-Party Subscriptions, Clean Dedicated IP**: Your server belongs only to you and the people you trust — no crowded shared nodes, smoother browsing/coding, and dramatically lower risk of AI account restrictions.
- 💸 **Budget-Friendly & Zero Domain Needed**: Runs comfortably on the cheapest 1 GiB Debian/Ubuntu VPS with zero domain purchase or manual certificate renewals.
- 📱 **Scan & Connect on Phone and Desktop**: Automatically generates Clash subscriptions and QR codes for Windows, macOS, iOS, and Android — with smart split-tunneling (local/domestic traffic stays direct; global & AI traffic routes cleanly).
- 🔄 **Dual-Protocol Auto-Failover**: Ships with two complementary protocols + automatic `Auto-Fallback` failover and anti-throttling UDP obfuscation (`obfs: salamander`), so mobile 4G/5G stays smooth and never drops dead.
- 👥 **Built-In Web Dashboard for Sharing**: Create isolated links for family or friends in seconds, with per-user traffic quotas, expiry dates, live usage stats, and one-click disable.
- 🛡️ **Hardened Out of the Box**: Randomized HTTPS admin URL, strong 20-char credentials, UFW minimal firewall, and 1 GiB anti-OOM tuning are all configured automatically.
- 🤖 **Beginner-Friendly via AI or One-Click Script**: Don't want to touch Linux commands? Paste this repo to Antigravity / Claude Code / Codex and watch it deploy live in `tmux`.

---

## ⚡ 3 Easy Ways to Get Started

> **Prerequisite**: Any fresh **Debian 12/13** or **Ubuntu 22.04+** VPS with its **public IP** and **root access**.

### Option 1 — One-Click Script (No AI Required)

SSH into your VPS as `root` and run:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/XDFAAA/vps-sui-deploy-kit/main/deploy.sh)
```

Or clone first:

```bash
git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git
cd vps-sui-deploy-kit && ./deploy.sh
```

> Just press Enter through sane defaults: auto-detects public IP & SSH port, tunes kernel networking (BBR + 16 MiB QUIC UDP buffers), installs `s-ui`, generates TLS/Reality/Salamander keys, configures multi-user Clash subscriptions with `Auto-Fallback`, locks down UFW & HTTPS panel, and runs automated health checks.

---

### Option 2 — Hand It to Your AI Agent (Supports Zero-Downtime Hot Swap)

Using Antigravity, Claude Code, or Codex? Pass this repo and the prompt below to your agent. Even if your current session routes through an existing proxy on the same VPS, the agent follows a **dual-active hot-swap** flow with zero disconnect and live `tmux` visibility.

<details>
<summary><b>📋 Copy-ready prompt for AI agents</b></summary>

```text
Read https://github.com/XDFAAA/vps-sui-deploy-kit (SKILL.md and docs/05-ai-pitfalls-and-gates.md), then deploy this s-ui dual-protocol proxy stack while enforcing every safety rule and verification gate.

Target VPS parameters:
- Public IPv4: <VPS_IP>
- SSH Port: <SSH_PORT, e.g. 22 or 30022>
- Mode: <fresh / hot-swap>
- Node Prefix: <e.g. MyVPS-US>
- Ports: HY2 UDP 8443 / VLESS TCP 443 / Panel TCP 2095 / Sub TCP 2096
- SNI / Reality Target: bing.com / www.apple.com
- Quota & Expiry: <e.g. 1024 GB / 2027-01-21>
- Accounts:
  1. Primary (me): 1024 GB, expiry matching VPS
  2. Sub-accounts: <e.g. friend1 100GB, friend2 150GB, expiry matching VPS>
- Enable live tmux ops session: yes
```

</details>

---

### Option 3 — Install as a Reusable Agent Skill

Clone once into your agent's global skills directory:

```powershell
# Windows (Antigravity)
git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git "$env:USERPROFILE\.gemini\config\skills\vps-sui-deploy"
```

```bash
# macOS / Linux
git clone https://github.com/XDFAAA/vps-sui-deploy-kit.git ~/.gemini/config/skills/vps-sui-deploy
```

Next time you spin up a new server, simply say: *"Use `vps-sui-deploy` to set up `<VPS_IP>`."*

---

## 📱 Everyday Client Selection

Import the generated `?format=clash` subscription into **Clash Verge** (desktop) or **Clash Mi / Stash / Karing** (iOS/mobile), then select **`Auto-Fallback`** for both **`Proxy`** and **`AI-ISP`**:

| Scenario | Recommended Selection | Behavior |
|---|---|---|
| **Everyday Default (Recommended)** | **`Auto-Fallback`** | Uses fast Hysteria 2 by default; automatically switches to VLESS on timeout (3s) and returns when HY2 recovers |
| **Wired / Wi-Fi (Manual)** | **`<Prefix>-HY2`** | Lowest latency and highest throughput on lossy cross-border routes |
| **Mobile 4G/5G (Manual Fallback)** | **`HY2`** (with Salamander obfs), or **`VLESS`** | Salamander hides QUIC headers from carrier DPI; VLESS TCP 443 stays rock-solid as a fallback |

---

## 🎯 Under the Hood (For Power Users)

Most scripts stop at "it connects". This kit turns **12 real-world production pitfalls** into deterministic engineering guardrails:

| Operational Challenge | Typical Setup | How This Kit Solves It |
|---|---|---|
| **High-loss routes & mobile 5G UDP DPI** | Single TCP stalls (`800–1800 ms`); plain HY2 gets throttled by carrier DPI | **HY2 (`obfs: salamander` + 16 MiB kernel UDP buffers + 50/200 Brutal tuning) + VLESS Reality (TCP 443) + `Auto-Fallback`** |
| **Subscription URL enumeration** | Predictable `/sub/<name>` paths are easily probed | **Randomized prefix `/s_<8-char>/` + 16-char high-entropy user tokens** (`32¹⁶` keyspace); human labels stay in descriptions |
| **Bandwidth waste & split tunneling** | Raw node links route local traffic overseas | Built-in **Clash YAML template** (`Auto-Fallback` + `AI-ISP` + `GEOSITE,cn` / `GEOIP,CN` direct + `all` auto-expansion) |
| **Exposed plaintext admin panel** | Default `http://IP:2095/app/` gets scanned constantly | **HTTPS panel + randomized path `/p_<10-char>/` + 20-char password + 120-min session TTL**; subscription port stays HTTP for domainless import |
| **1 GiB VPS memory stability** | Unbounded logs & lazy Go GC risk OOM | **1 GB Swap** + **`journald` caps (`16M`/`30M`)** + upgrade-safe **`GOMEMLIMIT=384MiB`** systemd drop-in |
| **Mobile client false-red quota badges** | `total=0` / `expire=0` renders as red `0 B / 1970/1/1` in Karing | Explicit per-account quota and VPS expiry date configured by default |
| **Corporate dual-NIC & restrictive firewalls** | Hardcoded nodes break updates; firewalls block non-standard SSH/panel ports | **Pure rule-overlay script** (zero secrets) keeping only `<VPS_IP>:<SUB_PORT>` direct while routing SSH & HTTPS panel via proxy + NRPT guide |
| **Opaque remote execution** | Blind SSH commands are hard to monitor | Pre-configured **`tmux ops` shared session** (`tmux attach -t ops`) with live viewing and instant takeover |

---

## 🏗️ Architecture

```mermaid
flowchart LR
    subgraph Clients["Multi-Device Clients (QR Import · Clean Separation)"]
        Win["Windows / macOS · Clash Verge\n(Subscription + Pure Rule Overlay)"]
        iOS["iOS / Android · Clash Mi / Stash / Karing\n(Native ?format=clash Subscription)"]
        SubAcc["Family / Friend Devices\n(Isolated Token, Quota & Expiry)"]
    end

    subgraph Routing["Split-Tunneling & Failover"]
        AF["Auto-Fallback\nPrimary HY2 · Auto-Switch to VLESS"]
        AI["AI-ISP Group\nClaude / ChatGPT / Gemini"]
        Proxy["Proxy Group\nGlobal / Proxied SSH & Panel"]
        Direct["DIRECT\nLocal / Domestic / Intranet"]
    end

    subgraph VPS["Personal VPS · Debian 12/13 (1 GiB Friendly · UFW Allowlist)"]
        HY2["Hysteria 2 · UDP 8443\nSalamander Obfs · 16MiB Buffer · Cert Pin"]
        VLESS["VLESS + Reality · TCP 443\nFallback · www.apple.com"]
        Panel["s-ui HTTPS Panel · TCP 2095\nRandom Path / Strong Pass / 120m TTL"]
        Sub["s-ui Sub Server · TCP 2096\nRandom Prefix / High-Entropy Tokens"]
        Ops["tmux ops + 1GB Swap + BBR\njournald Caps + GOMEMLIMIT=384M"]
    end

    Win --> Routing
    iOS --> Routing
    SubAcc --> Routing
    AI --> AF
    Proxy --> AF
    AF --> HY2
    AF -.->|On timeout| VLESS
    Clients -.->|Direct Sync| Sub
```

---

## 📁 Structure & Documentation

```text
vps-sui-deploy-kit/
├── deploy.sh                          # Interactive one-click installer + post-deploy self-check
├── SKILL.md                           # Standard Agent Skill definition, safety guardrails & gates
├── CHANGELOG.md                       # Full version history
├── scripts/                           # Modular, syntax-checked deployment scripts (LF enforced)
│   ├── 01_vps_init.sh                 #   BBR + fq, 16 MiB QUIC UDP buffers, MTU probing, 1 GB Swap, tmux ops
│   ├── 02_install_sui.sh              #   Safe s-ui install (guards running sing-box on hot-swap)
│   ├── 03_configure_sui_api.py        #   s-ui API orchestrator (Salamander, Reality, dual inbounds, hardening)
│   └── 04_harden_ufw_and_mem.sh       #   UFW minimal allowlist (SSH first, optional port hopping) + GOMEMLIMIT
├── templates/                         # 100% sanitized templates
│   ├── clash-sub-template.yaml        #   s-ui "Settings -> Clash Subscription" YAML template with Auto-Fallback
│   └── clash-verge-global-script.js   #   Windows Clash Verge pure rule-overlay script
└── docs/                              # Step-by-step manuals (Chinese)
    ├── 01-vps-bootstrap-and-sui.md    #   Bootstrap, tmux ops, fresh install vs zero-downtime hot-swap
    ├── 02-protocols-and-users.md      #   Dual protocols, Salamander & Brutal tuning, high-entropy accounts
    ├── 03-security-and-tuning.md      #   HTTPS panel hardening, UFW firewall & 1 GiB memory guide
    ├── 04-client-setup-and-ops.md     #   Windows / iOS (Clash Mi / Karing) setup & day-2 operations
    └── 05-ai-pitfalls-and-gates.md    #   12 production pitfalls & 6 mandatory verification gates
```

---

## ❓ FAQ

<details>
<summary><b>1. Do I need a domain name or Linux experience? What VPS specs are enough?</b></summary>

**No domain and no Linux expertise required.** Any entry-level **1 vCPU / 1 GiB RAM** VPS running Debian 12 or Ubuntu 22.04/24.04 works out of the box using either the one-click script or an AI coding agent.

</details>

<details>
<summary><b>2. Why does the browser show a certificate warning on the HTTPS panel?</b></summary>

Expected behavior. Port `2095` reuses the self-signed ECDSA certificate to encrypt admin logins in transit. Click **Advanced → Proceed**. Port `2096` intentionally stays HTTP so Clash clients without a custom domain can import subscriptions cleanly.

</details>

<details>
<summary><b>3. Where are the Clash routing rules stored in s-ui? Does changing the admin password affect subscriptions?</b></summary>

- **Clash routing rules**: Go to **Settings (gear icon) → Clash Subscription** (top-right tab). The left sidebar **Routing** menu only governs server-side outbound routing, not client Clash rules.
- **Admin password**: Changing it under **Admins** only affects panel login; active user subscriptions and proxy connections are unaffected.

</details>

<details>
<summary><b>4. Why does the VPS dashboard show 70%+ memory usage on a 1 GiB instance?</b></summary>

Hypervisor dashboards count Linux page cache (`buff/cache`) as "used". Check `free -h` inside the VPS and focus on **`available`** and **`Swap used`**: after tuning, real process RSS sits around ~290–320 MiB with ~650+ MiB immediately available (`s-ui` uses ~65–90 MiB).

</details>

<details>
<summary><b>5. How are multi-user subscriptions isolated and revoked?</b></summary>

In **Clients**, click the **QR Code icon → Subscription → Clash Subscription** to copy an account's `?format=clash` link. Because both the subscription prefix and each client identifier are high-entropy random strings, accounts cannot be enumerated. To revoke a leaked link, regenerate that client's name in the panel.

</details>

---

## 🔒 Security & Compliance

- **Zero secrets in repo**: No real IPs, keys, certificates, or tokens are committed; all credentials are generated locally on your VPS at deploy time.
- Store the generated panel credentials and primary subscription link securely offline.
- Intended strictly for lawful personal network engineering, developer tooling access, and self-hosted infrastructure management.

## 📄 License

Released under the [MIT License](LICENSE). If this saved you hours of troubleshooting, feel free to leave a ⭐ Star!
