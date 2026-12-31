# 更新记录（Changelog）

本文件按时间倒序记录 `Sui-Kit`（原 `vps-sui-deploy-kit`）仓库的每次功能更新、脚本改造、模板调整与文档修订。

> **维护规范**：每次修改本仓库任何脚本、模板或文档后，均须同步在本文件顶部追加一条记录（严禁写入真实 VPS IP、密码、UUID 或订阅 Token）。

---

## 2026-12-31

### 变更与优化
- **优化 `sniffer` 嗅探端口并沉淀踩坑 #16，根治 TUN 模式下电脑版微信登录偶发提示「网络连接已断开」**
  - `templates/clash-verge-global-script.js`、`templates/clash-sub-template.yaml`：移除 `sniffer.sniff` 中的明文 `HTTP`（`80`、`8080-8880`）嗅探，仅保留 `TLS` / `QUIC` `[443]`，同时在 `skip-domain` 与直连规则中补齐 `+.weixin.qq.com.cn` 与 `+.qq.com`，避免微信纯 IP `MMTLS` 私有协议握手首包被嗅探器扣留，同时不影响现代海外 HTTPS / AI 域名分流。
  - `docs/05-ai-pitfalls-and-gates.md`、`docs/dns-principles.md`：新增踩坑 #16（TUN 用户态协议栈本地伪造 `TCP SYN-ACK` 破坏微信多 IP 并发竞速导致误选失效节点断连的机理，以及配合 `tun.route-exclude-address` 排除常用国内长连网段的根治方案），同步更新 `sniffer` 原理解析说明。

---

## 2026-12-29

### 变更与优化
- **补充脚本与模板目录中文说明并在中英文 README 新增可折叠文件导览**
  - 新增 `scripts/README.md` 与 `templates/README.md`：在 GitHub 浏览对应文件夹时自动展示每个脚本/模板的运行环境与中文用途说明。
  - `README.md`、`README.en.md`：在文档导航下方补充可折叠的项目文件与脚本用途一览表，兼顾清爽阅读体验与文件可发现性。
- **润色中英文 README 语病与表达细节**
  - `README.md`、`README.en.md`：修正“项目缘起”主谓搭配不当及全文多处重复用词、口语化与动宾不平行表达。
- **拆分 DNS 防护与配置体检专题手册、在 README 突出双检测脚本并补全子目录中文提交说明**
  - 将原 `docs/06-dns-leak-protection.md` 拆分为 3 篇无编号专题手册：`docs/dns-checklist.md`（4 步快速自查、单/双网卡配置与海外 QUIC 拦截）、`docs/dns-principles.md`（零基础原理与模板解析）、`docs/audit-and-ai-safety.md`（双检测/守护脚本完整用法与 AI 防封搬家指南），并同步更新 `deploy.sh`、`SKILL.md`、`docs/04-client-setup-and-ops.md` 与 `docs/README.md` 中的全部引用。
  - `README.md`、`README.en.md`：新增独立的「DNS 防护与配置体检」章节，清晰展示服务端/客户端分工、`win_dns_leak_guard.ps1` 与 `win_claude_proxy_guard.ps1` 可复制运行命令及 3 篇专题手册入口。
  - 统一规范 `docs/`、`scripts/`、`templates/` 内全部子文件的 `Sui-Kit` 文件头与简短中文提交说明，并清理仓内剩余旧表述。
- **精修无图标浅/深色 SVG 架构图、恢复原版圆角徽章并统一子账号表述**
  - `assets/arch-*.svg`：升级为无图标纯净版架构图（`880 × 368`），放大字号至 `17px / 13.5px`，新增点阵纹理、三栏分组底板、柔和卡片阴影与端口胶囊标签，优化视觉精致度与阅读清晰度。
  - `README.md`、`README.en.md`：恢复原版 5 个经典圆角明亮徽章（`License`、`OS`、`Core`、`Protocols`、`AI Ready`），并将多账号表述统一为「独立子账号 / 多用户子账号」。
- **项目更名为 `Sui-Kit`、全面重构中英文 README 并规范中文提交说明**
  - 仓库名与本地目录由 `vps-sui-deploy-kit` 精简更名为 `Sui-Kit`，同步更新 `deploy.sh`、`SKILL.md`、`scripts/win_dns_leak_guard.ps1` 及 `templates/clash-sub-template.yaml` 中的引用；同步将 `README_en.md` 规范命名为 `README.en.md`。
  - 新增 `assets/logo.svg` 与浅/深色自适应架构卡片（`assets/arch-light.svg`、`assets/arch-dark.svg`、`assets/arch-en-light.svg`、`assets/arch-en-dark.svg`），替代原高密度 Mermaid 图。
  - 重构 `README.md` 与 `README.en.md`：移除冗余 Emoji、顶部导航堆砌与高密度对比大表，采用“项目缘起 → 快速开始 → 核心特性 → 客户端使用 → 进阶文档”极简递进排版（篇幅减负约 65%）；新增 `docs/README.md` 目录索引页。
  - 规范各目录与文件提交标题为 6–14 字简短中文（不截断），提升 GitHub 首页浏览可读性；补充 `.gitattributes` SVG 换行规范与 `.gitignore` 临时文件规则。
- **全局扩展脚本模板精准拦截海外代理 `UDP:443`（QUIC），消除网页版 Claude / Gemini 卡顿**
  - `templates/clash-verge-global-script.js`：在直连规则之后、AI 规则之前新增 `AND,((NETWORK,UDP),(DST-PORT,443),(NOT,((GEOSITE,cn))),(NOT,((GEOSITE,private)))),REJECT`，强制海外代理流量走 TCP HTTP/2 复用 HY2 隧道，避免 QUIC-over-HY2 双重拥塞与跨国丢包/MTU 分片黑洞，同时保留国内网站与私有内网的 UDP/443 直连不受影响。

---

## 2026-12-28

### 新增与优化
- **新增高复用全量代理配置体检与 Claude 安全启动/防裸连守护脚本（兼容第三方共享机场多订阅切换）**
  - `scripts/win_claude_proxy_guard.ps1`：新增 100% 脱敏通用的 Windows 全量配置体检与 Claude 防风控门禁脚本（UTF-8 BOM 中文版）——覆盖代理内核进程、TUN 虚拟网卡实时 Up 状态、当前激活订阅名称、运行模式防 `direct`、策略组选路防香港/假节点、`clash-verge.yaml` 防泄露与国内免假 IP 完整性、双网卡 SMHNR/内网排除/NRPT/浏览器安全 DNS 联动、出口地区禁区（`CN`/`HK`/`MO`/`RU`）硬拦截、独享主力 IP（`-PreferredIps`）vs 第三方共享机场（`-AllowSharedAirport`）智能识别、2 秒极速预检安全启动（`-LaunchClaude`）、桌面快捷方式生成（`-CreateDesktopShortcut`）及可选系统级 NRPT 防裸连物理保险丝（`-EnableKillSwitch` / `-DisableKillSwitch`）。
  - `templates/clash-verge-global-script.js`：优化切换到无 `AI-ISP`/`Proxy` 组的第三方共享机场时的自动建组逻辑——自动剔除流量/官网公告假节点及港澳陆俄等 AI 禁区节点，按「美国优先 → 日/新/英/德次之」智能置顶合规节点。
  - `README.md`、`README_en.md`、`docs/06-dns-leak-protection.md`：同步补充全量体检、多机场混用与安全启动门禁指南。
- **全面安全加固、API 幂等重构、端口跳跃清理修复与无缝换机备份脚本**
  - `scripts/03_configure_sui_api.py`：为 HTTPS 面板签发与 HY2（`8443/udp`）完全独立的随机 CN 自签证书（`panel.crt`/`panel.key`），切断 `2095` 与 `8443` 证书 SHA256 指纹关联；所有新签或复用的 `.key` 私钥强制收敛 `0600` 权限；将 TLS、入站、用户与随机路径改为基于 `/api/load` 的幂等创建/更新；为 OpenSSL X25519 DER 解析补充严格 ASN.1 OID 前缀与字节长度断言；新增 `--tz` 时区参数、`SUI_ADMIN_PASS` 环境变量传密（防 `/proc/<pid>/cmdline` 暴露）、`--panel-listen` 本地绑定支持及 `--no-restart` 防双重重启竞态。
  - `scripts/04_harden_ufw_and_mem.sh`：修复 `HY2_HOP_RANGE` 向 `/etc/ufw/before6.rules` 注入 `*nat` 导致无 `ip6table_nat` 内核模块机器 `ufw reload` 失败的缺陷；关闭端口跳跃重跑时自动清理历史 DNAT 块与 `Hysteria2-PortHopping` 放行规则；新增 `PANEL_LOCAL_ONLY=1` 可选面板零公网暴露模式；将 `pgrep` 改为 10 秒轮询等待单 PID 就绪。
  - `scripts/05_backup_restore.sh`：新增 `s-ui` 状态一致性热备（支持 `AES-256-CBC + PBKDF2` 加密）与换新 VPS 一键恢复并批量替换公网 IP（`--new-ip`）脚本，实现亲友免换随机订阅链接无缝搬家。
  - `deploy.sh`、`scripts/02_install_sui.sh`：新增 `prompt_read` 兼容 `curl ... | bash`（自动读取 `/dev/tty`）与 `NONINTERACTIVE=1` 免交互部署；将 `SUB_BODY_FILE` 纳入 `trap EXIT` 强制擦除；`02_install_sui.sh` 增加 `SUI_VERSION` 版本锁定与 `bash -n` 预检。
  - `templates/clash-sub-template.yaml`、`templates/clash-verge-global-script.js`、`scripts/win_dns_leak_guard.ps1`：将本地 `sniffer` 的 TLS/QUIC 嗅探端口从 `[443, 8443]` 收敛为标准目标端口 `[443]`；Windows 体检脚本支持自动探测便携版 Clash Verge 路径，并为 `Resolve-DnsName` 增加 `-DnsOnly` 排除本地 `hosts`/LLMNR 干扰。
  - `.gitignore`、`SKILL.md`、`README.md`、`README_en.md`、`docs/02-protocols-and-users.md`、`docs/03-security-and-tuning.md`、`docs/06-dns-leak-protection.md`：修正 `02-protocols-and-users.md` 过时的国内 DoH 与双代理组描述，强化 `.gitignore` 私有配置文件防误提交规则，并同步双语文档。
- **修复 Windows 一键体检脚本闪退隐患并全面汉化（UTF-8 BOM）**
  - `scripts/win_dns_leak_guard.ps1`：改为全简体中文报告并以 UTF-8 with BOM 保存（避免 Windows PowerShell 5.1 中文编码语法错）；修复 `curl.exe` 异常与非 JSON 响应导致的崩溃退出，新增实时探测进度、微信真实 IP vs Claude Fake-IP 分流校验、全段 `try/catch/finally` 兜底及右键独立弹窗防闪退等待（提供 `-NoPause` 给命令行自动化调用）。
  - `.gitattributes`、`docs/06-dns-leak-protection.md`：为 `.ps1` 规范换行并补充右键运行指引。
- **优化 `fake-ip-filter` 一劳永逸放行全量国内域名（`geosite:cn` / `geosite:private`）并沉淀暗坑 #15**
  - `templates/clash-sub-template.yaml`、`templates/clash-verge-global-script.js`：在 `dns.fake-ip-filter` 中加入 `"geosite:private"` 与 `"geosite:cn"`（一次覆盖 11 万+ 国内软件/网站直返真实 IP，彻底根治关 SMHNR 后微信等国内 App 拿 Fake-IP 卡顿问题，无需逐个手工加白名单；所有海外域名仍严格走 Fake-IP 防泄露）；将更稳的阿里 DoH 置于腾讯 DoH 之前，并在 `sniffer.skip-domain` 中跳过微信域名。
  - `docs/05-ai-pitfalls-and-gates.md`、`docs/06-dns-leak-protection.md`、`README.md`、`README_en.md`：新增踩坑 #15 并同步双语说明。
- **新增独立 DNS 防泄露专题文档、Windows 一键体检/SMHNR 助手脚本，并升级全端防 DNS 泄露与暗坑 #14**
  - `docs/06-dns-leak-protection.md`：独立新增零基础 DNS/DoH/53 端口/防泄露原理解析、订阅模板逐块说明、买新 VPS 一键复现边界、单/双网卡 Windows 配置清单及 Claude 防封与换机搬家指南。
  - `scripts/win_dns_leak_guard.ps1`：新增 Windows 一键只读 DNS 泄露体检（`-Check`）与双网卡 SMHNR 一键关闭/回滚脚本（`-DisableSMHNR` / `-RestoreSMHNR`）。
  - `deploy.sh`、`SKILL.md`：交付自检阶段新增 `respect-rules: true` 与 `sniffer:` 注入校验，确保新 VPS 一键部署开箱自带防 DNS 泄露模板。
  - `templates/clash-sub-template.yaml`、`templates/clash-verge-global-script.js`：将 DNS 升级为 `respect-rules: true` + `proxy-server-nameserver` + `direct-nameserver` + 默认海外加密 DNS（`1.1.1.1`/`8.8.8.8`）+ `nameserver-policy`（仅将 `geosite:cn,private` 与公司内网域名交给国内/内网 DNS），并默认开启 `sniffer` 域名嗅探（严格遵守不写 `config.tun.*` 红线）。
  - `docs/04-client-setup-and-ops.md`、`docs/05-ai-pitfalls-and-gates.md`、`README.md`、`README_en.md`：新增踩坑 #14、补齐单/双网卡防泄露速查、FAQ #6 与多人共享防连坐规范。

---

## 2026-12-27

### 新增与优化
- **HY2 默认切至「满血自适应 BBR 模式」并沉淀 Brutal 超发暗坑 #13（本次提交）**
  - `scripts/03_configure_sui_api.py`：默认开启 `ignore_client_bandwidth: true` 且不写入固定 `up_mbps` / `down_mbps`（走自适应 BBR，仍保留显式传入 `--hy2-server-up`/`--hy2-server-down` 切换 Brutal 的可选能力）。
  - `docs/02-protocols-and-users.md`、`docs/05-ai-pitfalls-and-gates.md`、`README.md`、`README_en.md`：记录实测对比（Brutal `500M` 超发丢包仅 `35 Mbps` vs 自适应 BBR 达 `62+ Mbps` 提速 76%），完善全栈满血配置（Salamander 混淆 + 16 MiB 内核缓冲 + 自适应 BBR + 单端口 8443 + Auto-Fallback）。

---

## 2026-12-25

### 新增与优化
- **精简优化中英文 README 排版与 GitHub About 文案（`e9c8cfe`）**
  - `README.md`、`README_en.md`：移除顶部反问句改为直给价值陈述，将「核心亮点」从密集长段落改为紧凑易扫读的表格布局，并精炼 GitHub About 简介。
- **面向小白全面重写中英文 README 与 GitHub About，并沉淀端口跳跃暗坑 #12（`5913b46`）**
  - `README.md`、`README_en.md`：重构顶部导语与核心亮点——用通俗语言突出“买一台便宜海外 VPS 即可 1–2 分钟自建专属节点、告别机场订阅与共享 IP AI 封号、扫码即用、可分享亲友并按人限流”，将专业架构与工程级参数顺延至快速开始之后，同时同步更新 GitHub 仓库 About 描述与主题标签。
  - `docs/05-ai-pitfalls-and-gates.md`、`docs/02-protocols-and-users.md`：新增踩坑 #12——记录 30s 高频端口跳跃与 Linux `nf_conntrack`（120s UDP 超时）五元组冲突导致桌面端网页间歇性转圈（`stream canceled`），明确推荐默认采用 **`obfs: salamander` + 16 MiB 缓冲 + 单端口 `8443` + `Auto-Fallback`**，端口跳跃保持按需可选。
- **建立更新记录体系（`9e574ef`）**
  - 新增 `CHANGELOG.md` 并在 `README.md` 顶部导航加入入口。
- **HY2 抗移动 5G 限流全栈调优（`4a2156b`）**
  - `scripts/01_vps_init.sh`：写入 `/etc/sysctl.d/99-proxy-tuning.conf`，将 QUIC/HY2 内核 UDP 收发缓冲上限（`net.core.rmem_max` / `wmem_max`）扩容至 `16 MiB`，同时开启 `net.ipv4.tcp_mtu_probing=1` 与 `net.ipv4.tcp_fastopen=3`。
  - `scripts/03_configure_sui_api.py`：默认开启 Hysteria 2 `obfs: salamander`（24 位随机密码，支持 `--no-hy2-obfs` 关闭）；新增 `--hy2-hop-range` / `--hy2-hop-interval` 端口跳跃参数；修正 Brutal 带宽方向默认值（服务端 `up=200 / down=100 Mbps`，客户端 `up=50 / down=200 Mbps` 防 5G 上行突发限流）。
  - `docs/01-vps-bootstrap-and-sui.md`、`docs/02-protocols-and-users.md`：补充内核 UDP 缓冲、Salamander 混淆与带宽方向说明。
- **双协议超时自动切换、HY2 端口跳跃与 Karing/Clash Mi 手机端指南（`5e96525`）**
  - `templates/clash-sub-template.yaml`：新增 `Auto-Fallback`（`type: fallback`，60s 懒惰探活、3000ms 超时切 VLESS，恢复自动切回 HY2），并置顶至 `Proxy` 与 `AI-ISP`。
  - `scripts/04_harden_ufw_and_mem.sh`：新增可选环境变量 `HY2_HOP_RANGE`（如 `20000:50000`），自动放行 UDP 端口段并将 NAT PREROUTING DNAT 规则持久化写入 `/etc/ufw/before.rules` 与 `/etc/ufw/before6.rules`。
  - `docs/04-client-setup-and-ops.md`：补全手机端 Karing 多节点混用自定义代理组与 Clash Mi 原生 `Auto-Fallback` 使用步骤。

---

## 2026-12-24

### 新增与修复
- **企业内网域名单一数据源与 TUN Fake-IP 排障（`4dff9a6`）**
  - `templates/clash-verge-global-script.js`：从 `officeDomains` 自动派生内网直连规则、DNS 分流与 `fake-ip-filter`。
  - `docs/04-client-setup-and-ops.md`、`docs/05-ai-pitfalls-and-gates.md`、`README.md`、`README_en.md`：补充 TUN + Fake-IP 下个别内网域名无法访问的排查步骤。

---

## 2026-12-23

### 新增与修复
- **移除 Clash Verge UI 独占接管的 `config.tun` 字段（`7c49b69`）**
  - `templates/clash-verge-global-script.js`、`docs/04-client-setup-and-ops.md`：避免 Clash Verge Rev 重载时弹窗告警并丢弃 TUN 配置。
- **双网卡 NRPT 系统级内网分流与大流量下载直连（`5fb38bd`）**
  - `templates/clash-verge-global-script.js`、`docs/04-client-setup-and-ops.md`：补充 `10.0.0.0/8` 排除指引、夸克网盘直连及 Windows 网卡跃点/静态路由/NRPT 方案。
- **受限防火墙下 SSH 与 HTTPS 面板走代理穿透（`7e407cb`）**
  - `templates/clash-verge-global-script.js`、`SKILL.md`、`docs/04-client-setup-and-ops.md`、`docs/05-ai-pitfalls-and-gates.md`、`README.md`、`README_en.md`：改为仅保留订阅端口（`2096`）直连，SSH 与 HTTPS 面板走 `Proxy` 穿墙抗丢包。

---

## 2026-12-22

### 初始发布与完善
- **强化 Clash 订阅模板防污染与直连分流（`0f517d1`）**
  - `templates/clash-sub-template.yaml`：加固 `fake-ip-filter`，补充苹果国区、国内游戏 CDN 直连与 `geolocation-!cn` 规则。
- **双语文档与快速开始编排（`abcf2c9`、`fa4c3fc`、`80479c8`）**
  - 确立中文 `README.md` 为默认首页、英文版为 `README_en.md`，新增 3 种快速部署入口、架构图、FAQ 与 `.gitattributes`（强制 `.sh` LF 换行）。
- **项目首个版本发布（`4c98297`）**
  - 发布一键脚本 `deploy.sh`、AI 编排手册 `SKILL.md`、4 阶段初始化/安装/API 配置/防火墙脚本、Clash 模板及 5 篇分阶段实战文档。
