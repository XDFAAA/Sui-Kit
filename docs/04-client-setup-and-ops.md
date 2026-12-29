# 04. 多端客户端配置、场景选节点与日常运维

本手册面向最终使用与日常管理，确保电脑端、手机端和朋友端均遵循清晰的分流职责分离。

---

## 1. Windows 端（Clash Verge / Mihomo 内核）

1. **导入订阅**：在「订阅」页导入主账号的 Clash 订阅链接（`http://<VPS_IP>:2096/<subPath>/<meToken>?format=clash`）并启用。
2. **配置全局扩展脚本（纯规则叠加）**：
   - 以 `templates/clash-verge-global-script.js` 为蓝本，将 `<VPS_IP>` 和 `<SUB_PORT>` 替换为新服务器参数，按需补充企业内网域名与 DNS；
   - **关键精细分流**：
     ```javascript
     `AND,((IP-CIDR,${VPS_IP}/32,no-resolve),(DST-PORT,${VPS_SUB_PORT})),DIRECT`,
     ```
     - 发往 VPS 的 **SSH 端口** 与 **HTTPS 面板端口（`2095`）** 自动走 `Proxy`（穿透受限网络/企业防火墙对非标 SSH 与非标 HTTPS 端口的拦截，并享 HY2 抗丢包加速）；
     - 仅保留 **`2096` 订阅端口**走 `DIRECT`（极端情况下代理异常时仍可刷新订阅）。
   - **严格红线**：绝不在全局扩展脚本里写死节点 IP、UUID 或密码，防止覆写订阅更新。
3. **双网卡场景（公司内网有线 + 高速外网有线/手机热点）**：
   推荐将**内网路由与内网 DNS 分流下沉到 Windows 系统层兜底**，让 Clash 只专注外网代理；这样无论是否开启 TUN 模式（甚至关闭 Clash），公司内网均稳走内网网卡，国内大流量下载与外网代理均稳走高速外网网卡：
   - **① 锁定网卡跃点（越小越优先）**（管理员 PowerShell）：
     ```powershell
     Set-NetIPInterface -InterfaceAlias "<外网网卡名>" -AddressFamily IPv4 -InterfaceMetric 10
     Set-NetIPInterface -InterfaceAlias "<内网网卡名>" -AddressFamily IPv4 -InterfaceMetric 50
     ```
   - **② 添加公司内网永久静态路由**：
     ```powershell
     $lanIf = (Get-NetAdapter -Name "<内网网卡名>").ifIndex
     route -p add 10.0.0.0 mask 255.0.0.0 <内网网关IP> metric 1 if $lanIf
     ```
   - **③ 配置 Windows NRPT（系统级内网 DNS 分流）**，避免关闭 TUN 后内网域名误问外网公共 DNS：
     ```powershell
     Add-DnsClientNrptRule -Namespace ".<CORP_DOMAIN>" -NameServers @("<OFFICE_DNS_1>", "<OFFICE_DNS_2>")
     Clear-DnsClientCache
     ```
   - **④ Clash TUN 侧配合**：模板脚本已将常见国内大流量下载进程设为 `DIRECT`；而 TUN 的排除路由由 Clash Verge Rev 客户端 UI 独占接管（**不要在全局扩展脚本中写 `config.tun.*`**，否则客户端会弹窗告警并丢弃），请直接在界面 **「设置 → 虚拟网卡模式（右侧齿轮）→ 排除自定义网段（旧版称排除路由地址）」** 中填入 `10.0.0.0/8` 保存（开启 `strict-route` 时也不劫持内网）。日常仅需下载大文件时可直接关闭 TUN 跑满外网网卡物理带宽。
   - **⑤ TUN 模式下个别公司内网域名打不开排查**：若已排除 `10.0.0.0/8` 仍有个别企业业务域（如多根域 OA / 审批流）无法访问，先在 PowerShell 对比解析结果：
     ```powershell
     Resolve-DnsName <内网域名>
     Resolve-DnsName <内网域名> -Server <OFFICE_DNS_1>
     ```
     若前者返回 `198.18.x.x`（Fake-IP）而后者返回 `10.x.x.x`，说明该域名漏配。只需将其后缀（如 `"+.<CORP_DOMAIN_2>"`）加入全局扩展脚本的 `officeDomains`（模板会自动联动生成 `DIRECT` 规则、`nameserver-policy` 与 `fake-ip-filter`），双网卡场景再补一条对应的 Windows NRPT 规则；重载配置后执行 `ipconfig /flushdns` 清除旧 Fake-IP 缓存即可恢复。

4. **防 DNS 泄露配置（降低 Claude / AI 风控，按单网卡 vs 双网卡区分）**：
   完整配置步骤、原理科普与一键体检脚本详见 **[DNS 防泄露实操配置清单](dns-checklist.md)**、**[DNS 防泄露原理与模板解析](dns-principles.md)** 与 **[配置体检脚本与 AI 防封指南](audit-and-ai-safety.md)**。核心步骤速查：
   - **订阅与脚本**：`templates/clash-sub-template.yaml` 与 `templates/clash-verge-global-script.js` 均已内置 `respect-rules: true`、`proxy-server-nameserver`、海外 DoH（`1.1.1.1`/`8.8.8.8`）、`nameserver-policy` 与 `sniffer`；
   - **普通单网卡用户**：在 Clash Verge **「设置 → 虚拟网卡模式（齿轮）」** 开启 **「严格路由（Strict Route）」**，并将 **DNS 劫持** 设为 `any:53,tcp://any:53`；
   - **双网卡办公用户**：**保持「严格路由 = 关闭」**（防止截断公司内网），DNS 劫持设为 `any:53,tcp://any:53`，排除 `10.0.0.0/8`，并用管理员 PowerShell 运行一键脚本关闭 Windows SMHNR（可随时 `-RestoreSMHNR` 回滚）：
     ```powershell
     powershell -ExecutionPolicy Bypass -File .\scripts\win_dns_leak_guard.ps1 -DisableSMHNR
     ```
   - **一键自检验证**（确认无国内/物理网卡 DNS 泄露）：
     ```powershell
     powershell -ExecutionPolicy Bypass -File .\scripts\win_dns_leak_guard.ps1 -Check
     ```
   - Chrome / Edge 建议关闭「使用安全 DNS（DoH）」。

---

## 2. iOS / 手机端（Karing 或 Clash Mi）

- **推荐客户端**：**Karing**（基于 `sing-box` 内核）或 **Clash Mi**（基于 `Mihomo` 内核），均原生支持 `hysteria2` 与 `vless+reality`。
- **不推荐**：直接用 Shadowrocket 导入 Clash YAML（容易丢失自定义 `rules` 分流规则）。
- **导入方式**：直接复制或扫码 `s-ui` 后台的 **「QrCode → 订阅 → Clash 订阅」**（末尾带 `?format=clash` 最稳妥）。

### Karing 实现「仅在自建 HY2 与 VLESS 之间超时自动切换」

由于 Karing 底层是 `sing-box` 且很多用户会在 App 内同时混用多个机场节点，按场景二选一（**注意**：务必导入末尾带 `?format=clash` 的链接，以便完整获取 `Auto-Fallback` 策略组与 HY2 端口跳跃 `ports` 参数）：

1. **场景 A（Karing 里混用了很多其他节点，只想让自建这两个节点互切，最推荐）**：
   - 进入 **「设置 → 分流 → 自定义代理组（自定义自动选择）」**，点击右上角 **「+」** 新建一个组（例如命名 `自建自动切`）；
   - 节点筛选条件填关键词/正则：**`<前缀>`**（例如 `ISP-SaltLake`，确保候选列表里**只有** `<前缀>-HY2` 和 `<前缀>-VLESS` 两个节点，不混入其他机场节点）；
   - 保存后，在 **主屏底部选择当前服务器** 时选这个 **`自建自动切`** 组（或在 **「设置 → 分流 → 分流规则」** 中把 AI / 代理规则的匹配动作指向该组）；
   - 断开再重新连接生效。由于 HY2（~300 ms）平时远快于 VLESS（~800+ ms），Karing 会稳定走 HY2；一旦 HY2 遇到运营商 UDP QoS 超时，Karing 会自动切到 VLESS，等 HY2 恢复后自动切回。
2. **场景 B（Karing 里主要使用自建 `s-ui` 订阅）**：
   - 在 **「我的配置 → 编辑该订阅」** 中开启 **「启用 ISP 分流规则」** 并刷新订阅；
   - 订阅模板自带的 **`Auto-Fallback`**（`type: fallback`，HY2 排第一、VLESS 排第二，60 秒懒惰探活、3 秒超时切换）会自动生效，在 `Proxy` / `AI-ISP` 组选择 `Auto-Fallback` 即可。

---

## 3. 不同网络环境如何选择节点

`Proxy` 与 `AI-ISP` 两个代理组推荐日常直接选 **`Auto-Fallback`**（默认走 HY2，超时自动切 VLESS 兜底，恢复后自动切回）；若需手动锁定，按以下场景切换：

| 网络环境 | 首选节点 | 备选切换时机 |
|---|---|---|
| 日常推荐 | **`Auto-Fallback`** | 自动优先 HY2，遇超时自动容灾至 VLESS |
| 有线网 / WiFi（手动） | **`<前缀>-HY2`** | 仅当网络防火墙拦截 UDP 时切 VLESS |
| 流量（4G/5G 手动） | 先用 **`HY2`** | 蜂窝网晚高峰若遇运营商 UDP QoS 卡顿/断流，切 **`<前缀>-VLESS`** 兜底；若长期频发，可在 VPS 启用 HY2 端口跳跃（`HY2_HOP_RANGE=20000:50000`） |

---

## 4. `s-ui` 网页后台日常运维操作

登录地址：`https://<VPS_IP>:2095/<webPath>`（右上角可切换「简体中文」）。

- **修改管理员密码**：左侧 **「管理员」** → 编辑当前账号 → 输入原密码、新用户名、新密码 → 保存（**修改管理员密码不影响任何用户的订阅链接和代理连接**）。
- **查看/修改全局 Clash 分流规则**：左侧最底部齿轮 **「设置」→ 顶部最右「Clash 订阅」** 标签页，编辑下方 YAML 文本框保存后，各端刷新订阅立即生效（左侧「路由」菜单仅控制 VPS 服务端转发，并非客户端分流规则）。
- **新增子账号**：左侧 **「用户管理」→「添加」**：
  1. **名称**：直接使用随机生成的乱码字符串（**避免使用可预测名称，防止路径枚举**）；
  2. **描述**：填清晰标识与额度（如 `User-01 - 100GB`）；
  3. **入站**：同时勾选 `HY2` 和 `VLESS` 两个入站；
  4. **流量 / 到期**：填具体 GB 上限（如 `100`）与 VPS 到期日（避免 Karing 显示红色 `1970/1/1`）；
  5. 保存后点击该行操作栏的 **二维码（QrCode）图标 →「订阅」→ 向下滚动点「Clash 订阅」** 即可一键复制专属链接。
- **一键停用 / 改额度 / 清零流量**：在「用户管理」列表直接拨动「启用」开关，或点「编辑」修改流量/重置统计。
- **共享使用规范（防止连坐封号）**：仅分发对应子账号的专属 Clash 订阅链接（严禁二次转分享给陌生人）；多人共用同一 VPS 出口 IP 时，约定仅正常使用合规个人 AI 账号，**禁止拿该节点批量注册新号、禁止跑高并发自动化/采集/中转脚本或 BT 下载**，保护原生 ISP 静态 IP 纯净度。
