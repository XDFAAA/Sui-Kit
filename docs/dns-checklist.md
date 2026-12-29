# DNS 防泄露实操配置清单

本手册面向「直接照着配到位」的场景：把服务端自动下发与客户端必做项拆清楚，单/双网卡 Windows 均只需配一次即可长期生效。

> 想了解底层原理与订阅模板结构请看 [DNS 防泄露原理与模板解析](./dns-principles.md)；配完后一键验收与安全启动请看 [配置体检脚本与 AI 防封指南](./audit-and-ai-safety.md)。

---

## 4 步做到位快速自查

1. **服务端自动下发**：通过 `deploy.sh` 或 AI 部署完成后，订阅模板已自带 `respect-rules: true`、海外加密 DoH、`sniffer` 与 `geosite:cn` 国内免假 IP。
2. **客户端 TUN 设置**：Clash Verge 虚拟网卡中 `DNS 劫持` 填 `any:53,tcp://any:53`，推荐 `堆栈: mixed`、`MTU: 1280`、关闭 IPv6（单网卡开严格路由；双网卡关严格路由并排除内网段）。
3. **堵死系统与浏览器旁路**：双网卡办公电脑关闭 Windows SMHNR；Chrome / Edge 关闭自带「使用安全 DNS」。
4. **运行体检脚本验绿**：依次跑 `win_dns_leak_guard.ps1` 与 `win_claude_proxy_guard.ps1`，确认零国内 DNS 泄露、国内应用直返真实 IP。

---

## 一、服务端自动完成 vs 客户端必做项

| 环节 | 换新 VPS 时是否自动完成 | 说明 |
| --- | --- | --- |
| **VPS 服务端与订阅模板** | 自动完成 | 运行 `deploy.sh` 或交给 AI 部署时自动写入 `templates/clash-sub-template.yaml` 并自检核验 |
| **手机端（Clash Mi / Stash / Karing）** | 导入订阅即生效 | 直接导入 `?format=clash` 订阅即可，无需额外改配置 |
| **已有电脑换新 VPS** | 刷新订阅即生效 | 之前配好的 Clash Verge TUN、SMHNR 与浏览器设置均永久保留，无需重做 |
| **全新 Windows 电脑（首次）** | 一次配置永久有效 | 按下方「场景 A / 场景 B」完成 2–3 步设置，再用体检脚本验收即可 |

---

## 二、Windows 客户端配置清单

### 场景 A：普通单网卡电脑（家用 / 笔记本，最省心）

1. **导入或刷新订阅**：在 Clash Verge 导入最新 `?format=clash` 订阅。
2. **配置 TUN 虚拟网卡**：打开 **设置 → 虚拟网卡模式（右侧齿轮）**：
   - **严格路由（Strict Route）**：**开启**
   - **堆栈（Stack）**：推荐 **`mixed`**
   - **MTU**：推荐 **`1280`**（避免跨国丢包链路分片黑洞）
   - **DNS 劫持（DNS Hijack）**：填写 `any:53,tcp://any:53`
   - 点击 **保存** 并重载配置。
3. **关闭浏览器自带「安全 DNS」**（防止浏览器绕过 Clash 直连加密 DNS）：
   - **Chrome**：设置 → 隐私和安全 → 安全 → 关闭 **「使用安全 DNS」**
   - **Edge**：设置 → 隐私、搜索和服务 → 安全性 → 关闭 **「使用安全的 DNS 指定如何查找网站的网络地址」**
4. **无需修改 Windows 注册表**，直接进入 [配置体检脚本与 AI 防封指南](./audit-and-ai-safety.md) 跑一键验收。

---

### 场景 B：双网卡办公电脑（外网网卡 + 公司内网网卡）

> **为什么双网卡不能开「严格路由」？**  
> 开启严格路由会接管全量路由表，导致第二张物理网卡无法访问公司内网。但关闭严格路由后，Windows 默认的 **SMHNR（智能多宿主名称解析）** 会并发向物理网卡的运营商 DNS 发起查询，造成 DNS 泄露。  
> **解法**：保持 `严格路由 = 关闭` + 关闭 Windows SMHNR（对网速、下载、看视频无任何负面影响）。

1. **叠加全局扩展脚本**（若有公司私有内网域名，或需要拦截海外 `UDP:443` QUIC）：
   - 按 `templates/clash-verge-global-script.js` 填入 `officeDns` 与 `officeDomains`；
   - 该模板默认内置规则拦截海外代理 `UDP:443`（QUIC），强制网页版 Claude / Gemini 走 TCP 复用 HY2 隧道，避免 QUIC-over-HY2 双重拥塞卡顿，同时保留国内网站与内网直连不受影响。
2. **配置 TUN 虚拟网卡**：打开 **设置 → 虚拟网卡模式（右侧齿轮）**：
   - **严格路由（Strict Route）**：保持 **关闭**
   - **堆栈（Stack）**：推荐 **`mixed`**；**MTU**：推荐 **`1280`**
   - **DNS 劫持（DNS Hijack）**：填写 `any:53,tcp://any:53`
   - **排除自定义网段**：填写 `10.0.0.0/8`（按需补充其他内网网段）
   - 点击 **保存** 并重载配置。
3. **关闭 Windows SMHNR（二选一，配一次永久生效）**：
   - **方式 1（一键脚本，推荐）**：管理员 PowerShell 执行：
     ```powershell
     powershell -ExecutionPolicy Bypass -File .\scripts\win_dns_leak_guard.ps1 -DisableSMHNR
     ```
     *(如需还原默认状态，执行 `-RestoreSMHNR` 即可无损恢复。)*
   - **方式 2（组策略图形界面）**：`Win + R` 运行 `gpedit.msc` → 计算机配置 → 管理模板 → 网络 → DNS 客户端 → **「关闭智能多宿主名称解析」→ 设为「已启用」** → 确定。
4. **关闭 Chrome / Edge 自带「使用安全 DNS」**（同场景 A）。

---

## 下一步

- 立即跑一键体检确认零泄露与配置到位 → [配置体检脚本与 AI 防封指南](./audit-and-ai-safety.md)
- 想了解 DNS 泄露原理与订阅模板每行含义 → [DNS 防泄露原理与模板解析](./dns-principles.md)
