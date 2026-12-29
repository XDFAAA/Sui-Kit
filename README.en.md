<p align="center">
  <img src="assets/logo.svg" width="88" alt="Sui-Kit">
</p>

<h1 align="center">Sui-Kit</h1>

<p align="center">
  <a href="./LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue.svg" alt="License: MIT"></a>
  <a href="#quick-start"><img src="https://img.shields.io/badge/OS-Debian%2012%2F13%20%7C%20Ubuntu%2022.04%2B-orange.svg" alt="OS"></a>
  <a href="https://github.com/alireza0/s-ui"><img src="https://img.shields.io/badge/Core-s--ui%20%2B%20sing--box-brightgreen.svg" alt="Core"></a>
  <a href="#key-features"><img src="https://img.shields.io/badge/Protocols-Hysteria%202%20%2B%20VLESS%20Reality-purple.svg" alt="Protocols"></a>
  <a href="./SKILL.md"><img src="https://img.shields.io/badge/AI%20Ready-Agent%20Skill-0ea5e9.svg" alt="Agent Skill"></a>
</p>

<p align="center">
  <a href="./README.md">简体中文</a> · English
</p>

Sui-Kit is a lightweight, domain-free `s-ui` automation kit for personal overseas VPS instances. On a basic **1 GB RAM server**, it deploys a hardened Hysteria 2 + VLESS Reality dual-protocol proxy with Clash subscriptions and per-user quotas in 1–2 minutes.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/arch-en-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/arch-en-light.svg">
    <img src="assets/arch-en-light.svg" alt="Sui-Kit Architecture">
  </picture>
</p>

***

## Motivation

**Setting up a fast, private personal proxy shouldn't take a full day of server tuning and rule writing.**

Whether for cross-region development or reliable access to AI tools like Claude, ChatGPT, and Gemini, existing options each come with trade-offs:

- **Shared proxy providers:** Congested at peak hours, and shared egress IPs frequently trigger AI account risk flags.
- **Generic one-click scripts:** Focus only on basic connectivity, often omitting throttling resistance, DNS leak prevention, memory guards, and panel hardening.
- **Manual configuration:** Certificates, firewall rules, Clash routing, and multi-device sync are tedious to repeat whenever you switch servers.

**Sui-Kit** distills 15 real-world operational pitfalls into a clean script suite and reusable AI Agent Skill—domain-free, 1 GB RAM friendly, anti-DNS-leak by default, and supporting both one-line setup and zero-downtime AI migration.

*Deploy once, stay fast and private.*

***

## Quick Start

> **Prerequisites:** Any overseas VPS running **Debian 12/13** or **Ubuntu 22.04+** (1 GB RAM is enough, no domain required) with `root` SSH access.

### Option 1: One-Line Script

Log in via SSH and run the interactive wizard (press Enter to accept recommended defaults):

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/XDFAAA/Sui-Kit/main/deploy.sh)
```

### Option 2: Automated AI Deployment

Share this repository URL and your VPS parameters with a terminal-capable AI assistant (**Antigravity, Claude Code, Codex**). Even if your active session routes through an existing proxy on the same server, the agent follows [SKILL.md](./SKILL.md) to perform a **zero-downtime dual-active hot swap**.

<details>
<summary>Expand AI deployment prompt template</summary>

```text
Please read SKILL.md and docs/05-ai-pitfalls-and-gates.md from https://github.com/XDFAAA/Sui-Kit first, then deploy Sui-Kit strictly following its safety guardrails and 6 verification gates:

- Public IP: <VPS_IP>
- SSH Port: <e.g., 22>
- Mode: <fresh / zero-downtime hot-swap>
- Node Prefix: <e.g., MyVPS-US>
- Monthly Quota & Expiry: <e.g., 1024 GB / 2027-01-21>
- Users: primary me (1024 GB); sub-accounts <optional>
- Enable tmux ops live session: yes
```

</details>

### Option 3: Install as a Local AI Skill

Clone once into your local skills directory to reuse on future servers:

```powershell
# Windows (Antigravity)
git clone https://github.com/XDFAAA/Sui-Kit.git "$env:USERPROFILE\.gemini\config\skills\sui-kit"
```

```bash
# macOS / Linux
git clone https://github.com/XDFAAA/Sui-Kit.git ~/.gemini/config/skills/sui-kit
```

***

## Key Features

- **Dual-Protocol Auto-Failover:** Hysteria 2 (`UDP 8443`, Salamander obfs, 16 MiB UDP buffers, adaptive BBR) as primary, with automatic 3-second failover to VLESS Reality (`TCP 443`) and seamless recovery.
- **Domain-Free & 1 GB RAM Friendly:** Self-signed fingerprint + Reality requires no domain; ships with 1 GB Swap, `journald` caps, and `GOMEMLIMIT=384MiB` for long-term stability.
- **Isolated Sub-accounts:** Randomized subscription paths and 16-char high-entropy tokens prevent enumeration; manage per-user traffic quotas and expiry dates from the web panel.
- **Anti-DNS-Leak by Default:** Built-in `respect-rules`, remote encrypted DoH, domain sniffing, and `geosite:cn` Fake-IP bypass keep domestic apps fast while protecting overseas and AI traffic.
- **Hardened & Portable:** Separate-cert HTTPS panel on a hidden path, 20-char random password, minimal UFW allowlist, and encrypted backup/restore for seamless server migration without changing user links.

***

## Client Setup

Import the generated `?format=clash` subscription link into your client:

- **Recommended Clients:** **Clash Verge** on desktop; **Clash Mi**, **Stash**, or **Karing** on mobile.
- **Daily Routing:** Keep `Proxy` and `AI-ISP` on **`Auto-Fallback`** for automatic protocol switching.

***

## DNS Protection & Audit Scripts

Server deployment automatically injects an anti-DNS-leak Clash template (`respect-rules`, remote encrypted DoH, `sniffer`, and `geosite:cn` Fake-IP bypass), while the global overlay script blocks overseas `UDP:443` QUIC to eliminate web stalls. On Windows, finish the one-time TUN setup (`any:53,tcp://any:53`) and disable browser Secure DNS (plus disable SMHNR on dual-NIC PCs) following [DNS Setup Checklist](./docs/dns-checklist.md).

Two built-in Windows verification and guard scripts let you confirm everything is properly configured:

```powershell
# 1. One-click DNS leak audit (use -DisableSMHNR on dual-NIC PCs)
powershell -ExecutionPolicy Bypass -File .\scripts\win_dns_leak_guard.ps1 -Check

# 2. Full 20+ item proxy configuration audit (works with self-hosted or 3rd-party subscriptions)
powershell -ExecutionPolicy Bypass -File .\scripts\win_claude_proxy_guard.ps1 -Check

# 3. 2-second preflight safe launch for Claude (-EnableKillSwitch enables OS-level NRPT anti-leak lock)
powershell -ExecutionPolicy Bypass -File .\scripts\win_claude_proxy_guard.ps1 -LaunchClaude -AllowSharedAirport
```

Dedicated guides: [DNS Setup Checklist](./docs/dns-checklist.md) · [DNS Principles & Template](./docs/dns-principles.md) · [Audit Scripts & AI Safety](./docs/audit-and-ai-safety.md).

***

## Documentation

Detailed guides, DNS leak checklists, server migration, and all 15 operational pitfalls live in [`docs/`](./docs/README.md) (in Simplified Chinese):

| Guide | Overview |
| --- | --- |
| [01 · Bootstrap & s-ui](./docs/01-vps-bootstrap-and-sui.md) | Kernel tuning, `tmux` live session, fresh install vs. zero-downtime hot swap |
| [02 · Protocols & Users](./docs/02-protocols-and-users.md) | HY2 / Reality design, Salamander obfs, and high-entropy user isolation |
| [03 · Hardening & Tuning](./docs/03-security-and-tuning.md) | Separate-cert HTTPS panel, UFW allowlist, and 1 GB RAM diagnostics |
| [04 · Clients & Ops](./docs/04-client-setup-and-ops.md) | Clash Verge / Clash Mi / Karing setup and day-to-day operations |
| [05 · Pitfalls & Gates](./docs/05-ai-pitfalls-and-gates.md) | 15 production pitfalls and 6 automated acceptance gates |
| [DNS Setup Checklist](./docs/dns-checklist.md) | 4-step checklist, single/dual-NIC Windows setup, browser DNS, and QUIC guard |
| [DNS Principles](./docs/dns-principles.md) | Beginner-friendly DNS/DoH/leak fundamentals and template walkthrough |
| [Audit & AI Safety](./docs/audit-and-ai-safety.md) | Both Windows guard scripts, NRPT kill switch, and safe VPS migration |

More: [Scripts Guide](./scripts/README.md) · [Templates Guide](./templates/README.md) · [Agent Skill Spec (SKILL.md)](./SKILL.md) · [Changelog (CHANGELOG.md)](./CHANGELOG.md)

<details>
<summary>Expand file & script overview</summary>

| File | Purpose |
| --- | --- |
| `deploy.sh` | Interactive one-click deployment entry |
| `SKILL.md` | AI Agent Skill spec & verification gates |
| `scripts/01_vps_init.sh` | VPS init (BBR, UDP buffers, Swap, tmux) |
| `scripts/02_install_sui.sh` | Safe `s-ui` installer with hot-swap support |
| `scripts/03_configure_sui_api.py` | API setup for certs, protocols, users & HTTPS |
| `scripts/04_harden_ufw_and_mem.sh` | Minimal UFW allowlist & memory guard |
| `scripts/05_backup_restore.sh` | Encrypted backup & `--new-ip` migration |
| `scripts/win_dns_leak_guard.ps1` | Windows DNS leak audit & SMHNR toggle |
| `scripts/win_claude_proxy_guard.ps1` | Full proxy audit, safe launch & NRPT lock |
| `templates/clash-sub-template.yaml` | `s-ui` Clash routing & anti-DNS-leak template |
| `templates/clash-verge-global-script.js` | Clash Verge rule overlay & QUIC blocker |

</details>

***

## Security & License

This repository is **100% sanitized** and contains no real IPs, keys, certificates, or subscription tokens. All credentials are generated locally at deployment time—store them securely offline.

Licensed under the [MIT License](./LICENSE). Intended strictly for lawful personal networking study and private infrastructure administration.
