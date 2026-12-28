# 06. DNS 防泄露原理、配置清单与 Claude 防封指南

本手册用零基础大白话讲透 **DNS 防泄露** 的底层原理，并提供 **买新 VPS 一键部署链路**、**单网卡 vs 双网卡客户端配置清单**、**一键体检脚本** 以及 **多人共享 / 换机搬家防封规范**。

---

## 一、零基础大白话：到底什么是 DNS、加密 DNS 与 DNS 泄露？

### 1. 上网前必须先“查号”
- **域名**（如 `claude.ai`）：给人看的英文名字。
- **IP 地址**（如 `104.18.x.x`）：给电脑看的纯数字门牌号。**电脑不认识英文字母，连网站前必须先把域名翻译成数字 IP。**
- **DNS（域名系统）**：互联网的“114 查号台”。你访问 `claude.ai`，电脑就去问 DNS 它的数字 IP 是多少。
- **为什么常用端口是 `53`？**  
  每台服务器有 `1`–`65535` 号端口（业务窗口）：`80` 是 HTTP 网页、`443` 是 HTTPS 加密网页、`22` 是 SSH，而 **`53` 是国际标准（IANA）统一分配给 DNS 查号服务的专属窗口**。这也是为什么 `223.5.5.5`、`119.29.29.29` 粘贴到浏览器会空白/打不开——浏览器说的是网页语言（80/443），DNS 服务器只听得懂查号语言（53）。

### 2. 普通 DNS vs 加密 DNS（DoH）
- **普通明文 DNS**（如 `223.5.5.5` 阿里云、`119.29.29.29` 腾讯云）：  
  像**寄明信片**去 114 查号。沿途路由器、宽带运营商、防火墙都能直接看见你在查什么网站，还可能中途篡改结果（DNS 污染/劫持）。
- **加密 DNS（DoH，基于 HTTPS 的加密 DNS）**（如 `https://dns.alidns.com/dns-query`、`https://doh.pub/dns-query`、`https://1.1.1.1/dns-query`）：  
  像把查号单装进**上锁的加密信封（HTTPS）**里寄给 DNS 服务器，别人看不见内容也改不了结果。它们是给软件发标准查号包的接口，用浏览器直接打开显示空白或报错属于正常现象。

### 3. 什么是 DNS 泄露（为什么会影响 Claude 风控）？
把代理想象成请一位**美国代购**帮你去买东西（出口 IP 是美国）：
- **DNS 泄露**：你明明套着“美国人”外壳访问 Claude，但查门牌号这一步却跑去问**中国电信 / 阿里 / 腾讯**。目标网站背后的 CDN、Cloudflare 或第三方风控服务一眼就能看到：**访问流量来自美国，但发起 DNS 查询的服务器来自中国大陆**——身份穿帮。
- **DNS 防护的核心目标**：
  1. **国内网站** → 走阿里/腾讯加密 DNS（速度快、精准分到国内最近机房）；
  2. **海外网站（含 Claude 主域名及第三方风控/统计/验证码域名）** → 本机走 Fake-IP 或**通过代理节点从海外向 `1.1.1.1` / `8.8.8.8` 查询**，绝不问国内 DNS；
  3. **堵死旁路偷跑** → 防止 Windows 并发查物理网卡 DNS、防止程序直连 `53` 端口、防止浏览器自带安全 DNS 绕开代理、关闭 IPv6 直连泄露。

### 4. 配置里 4 个关键角色怎么配合（避免死循环）
| 配置项 | 大白话角色 | 作用与为什么必须配 |
|---|---|---|
| `default-nameserver` | **启动引导员**（纯 IP：`223.5.5.5`、`119.29.29.29`） | 加密 DNS 自己的地址也是域名（如 `dns.alidns.com`），开机第一秒必须用纯数字 IP 把它翻译出来，否则陷入死循环。 |
| `proxy-server-nameserver` | **代理大门门卫**（国内 DoH） | 开启 `respect-rules: true` 后，如果代理服务器地址填的是域名（如 `us.example.com`），必须特批用国内 DNS 先解析它连上 VPS，否则“连代理前要查域名、查域名又要先连代理”会死循环。（填纯 IP 时不触发，但保留作防呆） |
| `nameserver-policy` | **VIP 分拣专线** | `geosite:cn,private` 走国内 DoH（阿里/腾讯），公司内网域名走内网 DNS，互不干扰。 |
| `nameserver` + `respect-rules: true` | **海外总台 + 代理查号开关** | 默认海外加密 DNS（`1.1.1.1`、`8.8.8.8`）。打开 `respect-rules: true` 后，Mihomo 查未知海外域名时，连 DNS 请求本身也通过美国 VPS 代理发出，彻底杜绝遇到 `GEOIP,CN` 规则时走国内 DNS。 |
| `sniffer` | **域名嗅探** | 当客户端（如 Claude Desktop / Electron）缓存了纯数字 IP 直接发起连接时，嗅探 HTTPS/QUIC 握手包里的域名标签（SNI），认出真实域名并拉回 `AI-ISP` 节点。 |
| `dns-hijack` | **53 端口门卫**（Clash Verge UI 配置） | 拦住本机所有软件发往 UDP `53`（`any:53`）与 TCP `53`（`tcp://any:53`）的查号包，统一交由 Clash 处理。 |

---

## 二、`templates/clash-sub-template.yaml` 逐块说明

`templates/clash-sub-template.yaml` 粘贴到 `s-ui` 后台（**设置 → Clash 订阅**）后，会自动下发给所有客户端（Windows / macOS / iOS / Android / 亲友设备），共 5 个区块：

1. **基础开关**（`mixed-port`、`allow-lan: false`、`mode: rule`、`ipv6: false`）：本地混合端口 7897、禁止局域网蹭网、规则分流模式、关闭 IPv6 防直连泄露。
2. **`dns` 防泄露查号台**：启用 `fake-ip`（`198.18.0.1/16`）+ `respect-rules: true` + 上述 4 角色分流 + **`fake-ip-filter` 内置 `geosite:private` 与 `geosite:cn`**（一劳永逸覆盖 11 万+ 中国国内域名：微信、QQ、小红书、钉钉、淘宝、B 站及后续任意新装国内 App 均直接拿到国内真实 IP，彻底解决关 SMHNR 后国内软件拿假 IP 卡顿问题；而所有海外域名仍严格走 Fake-IP + 代理海外 DoH，绝不泄露）。
3. **`sniffer` 域名嗅探**：对 HTTP（80/8080-8880）、TLS（443）、QUIC（443）做域名还原，跳过微信私有协议、米家和苹果推送。
4. **`proxy-groups` 策略组**：`Auto-Fallback`（默认 HY2、60s 懒惰探活、3s 超时自动切 VLESS、恢复切回）、`Proxy`（日常海外）、`AI-ISP`（AI 专用锁线组）。
5. **`rules` 交通指挥规则**（自上而下匹配）：局域网直连 → AI 域名锁死 `AI-ISP` → 苹果国区/国内游戏/国内域名直连 → 常见海外站点走 `Proxy` → 兜底 `GEOIP,CN` 直连、其余 `MATCH,Proxy`。

---

## 三、买一台新 VPS 时，能否“一键配置/部署好”？

答案：**VPS 服务端 100% 全自动一键配好；客户端侧首次配一次后，以后换任意新 VPS 永久免重配。**

| 环节 | 换新 VPS 时是否自动完成 | 具体说明 |
|---|---|---|
| **1. VPS 服务端 + 防 DNS 泄露订阅模板** | **✅ 100% 一键全自动** | 运行 `deploy.sh`（或让 AI 按 `SKILL.md` 执行）会自动拉取最新 `templates/clash-sub-template.yaml`（已内置防 DNS 泄露 `dns` 与 `sniffer`）写入 `s-ui`，并在自检阶段自动核验模板生效。 |
| **2. 手机端（Clash Mi / Stash / Karing）** | **✅ 导入新订阅即生效** | 直接导入新 VPS 的 `?format=clash` 订阅即可，无需额外配置。 |
| **3. 已有电脑换新 VPS** | **✅ 刷新/导入新订阅即生效** | 之前配好的 Clash Verge TUN 设置、全局扩展脚本（如改新 VPS 订阅端口直连 IP）、Windows SMHNR 与浏览器设置**无需重做**。 |
| **4. 全新 Windows 电脑（首次使用）** | **⚡ 半自动（2 步点选 + 1 条脚本）** | 新版 Clash Verge Rev 由 UI 独占接管 TUN 配置（禁止脚本覆盖 `config.tun.*`），按下方“单网卡 vs 双网卡”操作一次即可永久生效，并用 `scripts/win_dns_leak_guard.ps1` 一键验收。 |

---

## 四、Windows 客户端完整配置清单（区分单网卡 vs 双网卡）

### 场景 A：普通单网卡电脑（家用 / 笔记本 / 亲友通用，最省心）

1. **导入/刷新订阅**：在 Clash Verge 导入最新 `?format=clash` 订阅（或点击刷新）。
2. **设置 TUN 虚拟网卡模式**：打开 **设置 → 虚拟网卡模式（右侧齿轮）**：
   - **严格路由（Strict Route）**：**开启**
   - **DNS 劫持（DNS Hijack）**：填写 `any:53,tcp://any:53`
   - 点击 **保存** 并重载配置。
3. **关闭浏览器自带“安全 DNS”**（推荐）：
   - **Chrome**：设置 → 隐私和安全 → 安全 → 关闭 **「使用安全 DNS」**
   - **Edge**：设置 → 隐私、搜索和服务 → 安全性 → 关闭 **「使用安全的 DNS 指定如何查找网站的网络地址」**
4. **无需扩展脚本、无需改 Windows 注册表**，直接跳到第五节跑一键验收。

### 场景 B：双网卡办公电脑（外网网卡 + 公司内网网卡）

> **为什么双网卡不能开“严格路由”？**  
> 开启 `严格路由` 会强制锁死路由表，截断第二张物理网卡访问公司内网的路径导致内网打不开。但关闭 `严格路由` 后，Windows 默认的 **SMHNR（智能多宿主名称解析）** 会背着你同时给所有活动网卡的 DNS 群发查询，导致物理网卡的运营商 DNS 泄露。  
> **解法**：保持 `严格路由 = 关闭` + 关闭 Windows SMHNR（对网速、下载、看视频无负面影响）。

1. **导入/刷新订阅 + 叠加全局扩展脚本**（若有公司私有内网域名）：按 `templates/clash-verge-global-script.js` 填入 `officeDns` / `officeDomains`。
2. **设置 TUN 虚拟网卡模式**：打开 **设置 → 虚拟网卡模式（右侧齿轮）**：
   - **严格路由（Strict Route）**：保持 **关闭**
   - **DNS 劫持（DNS Hijack）**：填写 `any:53,tcp://any:53`
   - **排除自定义网段**：填写 `10.0.0.0/8`（按需补充其他内网段）
   - 点击 **保存** 并重载配置。
3. **关闭 Windows SMHNR（二选一，首次配一次即可）**：
   - **方式 1（一键脚本，推荐）**：管理员 PowerShell 执行：
     ```powershell
     powershell -ExecutionPolicy Bypass -File .\scripts\win_dns_leak_guard.ps1 -DisableSMHNR
     ```
     *(如需恢复 Windows 默认行为，执行 `-RestoreSMHNR` 即可无损回滚。)*
   - **方式 2（组策略图形界面）**：`Win + R` 输入 `gpedit.msc` → 计算机配置 → 管理模板 → 网络 → DNS 客户端 → **「关闭智能多宿主名称解析」→ 设为「已启用」** → 确定。
4. **关闭 Chrome / Edge 的「使用安全 DNS」**（同场景 A）。

---

## 五、一键实测验收（确认零 DNS 泄露 + 国内 App 不卡顿）

- **最简单用法（防闪退）**：在资源管理器找到 `scripts/win_dns_leak_guard.ps1`，直接 **右键 → 使用 PowerShell 运行**（全简体中文报告，跑完会自动停住等待按回车关闭，不会闪退）。
- **命令行用法**：在仓库目录打开普通 PowerShell 运行（如需自动化不暂停，可追加 `-NoPause`）：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\win_dns_leak_guard.ps1 -Check
```

**合格标准**：
1. `short.weixin.qq.com` 等国内软件域名返回**真实国内 IP**，`claude.ai` / `api.anthropic.com` 返回 **`198.18.x.x` Fake-IP**；
2. `claude.ai` 出口 IP 与地区（如 `loc=US`）与你的 VPS 一致；
3. `bash.ws` 返回的解析器列表中，**不再出现中国大陆/港澳/台湾运营商 DNS**，全部为海外加密 DNS（如美国 Google / Cloudflare），脚本打印绿色 **`[通过]`**；
4. 双网卡办公用户额外核对公司内网网页与 OA 能正常打开。

### 进阶：多订阅 / 第三方共享机场混用全量体检与防忘开代理安全门禁（`win_claude_proxy_guard.ps1`）

如果你经常在自建节点与多个第三方共享机场订阅之间切换捣鼓配置，担心**忘开代理、TUN 被关、误踩机场默认香港（HK）禁区节点、或换订阅后防泄露配置失效**，直接使用全功能守护脚本：

```powershell
# 1. 全量 6 大维度 20+ 项配置深度体检（兼容任意自建或第三方共享机场）
powershell -ExecutionPolicy Bypass -File .\scripts\win_claude_proxy_guard.ps1 -Check

# 2. 2秒预检安全启动 Claude（忘开代理/误选香港禁区直接弹窗拦截；可选 -PreferredIps 设定主力独享 IP 防忘切回，或加 -AllowSharedAirport 允许合规地区共享机场直通）
powershell -ExecutionPolicy Bypass -File .\scripts\win_claude_proxy_guard.ps1 -LaunchClaude -AllowSharedAirport

# 3. 可选：在桌面生成「安全启动 Claude」与「代理全量配置体检」快捷图标
powershell -ExecutionPolicy Bypass -File .\scripts\win_claude_proxy_guard.ps1 -CreateDesktopShortcut

# 4. 可选（管理员）：开启系统级 NRPT 防裸连物理保险丝（忘开 Clash/TUN 或出差港澳连酒店 Wi-Fi 时底层阻断裸连，不影响任何其他网站，-DisableKillSwitch 一键卸载）
powershell -ExecutionPolicy Bypass -File .\scripts\win_claude_proxy_guard.ps1 -EnableKillSwitch
```

---

## 六、Claude / AI 防封与多人共享、换 VPS 搬家规范

DNS 防护是必要基础，但不是唯一风控项。结合实战经验，遵守以下 4 条可最大限度稳住主力账号：

1. **IP 纯净度与独享性**：优先选用原生静态 ISP/家宽属性 VPS（可用 `IPQuality` 体检，确保 `Scamalytics=0`、`AbuseIPDB=0`、黑名单为 `0`）。
2. **亲友共享约法三章（防连坐）**：
   - `s-ui` 建多个子账号时，所有人对外的公网出口 IP 仍是同一颗 VPS IP；
   - 3–5 位熟人各自正常使用合规个人号风险较低；但必须明确**禁止批量/反复注册新号、禁止跑自动化高并发脚本/API 中转池、禁止将订阅链接二次转分享给陌生人**。
3. **不要跨区机场注册后切主力 IP**：避免先用日/新等公共机场注册新号，次日切美国独享 IP 登录（易触发异地迁移/买号风控）。
4. **月付 VPS 到期换机“安全搬家” 3 步**：
   - 优先原机续费或换至**同一国家**的干净静态原生 IP；
   - 切换新 VPS 前，先停止使用 Claude 数小时（避免“瞬移”跨国）；
   - 可使用 `scripts/05_backup_restore.sh` 加密导出原机 `s-ui.db` 与证书并在新机传入 `--new-ip <新机IP>` 一键恢复（亲友免换随机订阅 Token）；新机用 `IPQuality` 验净、客户端验收零 DNS 泄露后再登录，切过去后保持长期固定。
