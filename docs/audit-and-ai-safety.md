# 配置体检脚本与 AI 防封指南

本手册介绍 `Sui-Kit` 内置的两个 Windows 一键验收与防风控脚本，以及长期维护 AI 账号稳定性的 4 条实操规范。

> 尚未完成客户端配置请先看 [DNS 防泄露实操配置清单](./dns-checklist.md)；想了解底层原理请看 [DNS 防泄露原理与模板解析](./dns-principles.md)。

---

## 一、脚本 1：DNS 防泄露一键体检与 SMHNR 开关

脚本路径：`scripts/win_dns_leak_guard.ps1`（全简体中文输出，UTF-8 BOM 编码，支持直接 **右键 → 使用 PowerShell 运行** 且执行完防闪退暂停）。

```powershell
# 1. 只读一键体检：检查 SMHNR、Clash 配置、国内真 IP vs 海外 Fake-IP 分流与 bash.ws 真实泄露
powershell -ExecutionPolicy Bypass -File .\scripts\win_dns_leak_guard.ps1 -Check

# 2. 双网卡办公电脑一键关闭 Windows SMHNR（需管理员权限；-RestoreSMHNR 可无损恢复）
powershell -ExecutionPolicy Bypass -File .\scripts\win_dns_leak_guard.ps1 -DisableSMHNR
```

*(自动化或终端调用可追加 `-NoPause` 跳过回车等待。)*

**合格标准**：
1. `short.weixin.qq.com` 等国内域名返回**真实国内 IP**，`claude.ai` / `api.anthropic.com` 返回 **`198.18.x.x` Fake-IP**；
2. `claude.ai` 出口 IP 与地区（如 `loc=US`）与你的 VPS 一致；
3. `bash.ws` 解析器列表中**无中国大陆/港澳/台湾运营商 DNS**，全部为海外加密 DNS，脚本输出绿色 **`[通过]`**；
4. 双网卡办公电脑同时核对公司内网网页可正常访问。

---

## 二、脚本 2：全量配置体检、安全启动与系统级防裸连

脚本路径：`scripts/win_claude_proxy_guard.ps1`（兼容自建独享节点、多订阅切换及任意第三方共享机场）。

针对经常切换订阅、担心**忘开代理、TUN 意外关闭、误踩机场默认香港（HK）禁区或换订阅后防泄露失效**的场景：

```powershell
# 1. 7 大维度 20+ 项全量深度体检（加 -Quick 可跳过 bash.ws 实现 2 秒极速体检）
powershell -ExecutionPolicy Bypass -File .\scripts\win_claude_proxy_guard.ps1 -Check

# 2. 2 秒预检安全启动 Claude（忘开代理 / 误选港澳陆俄禁区 / 误开直连模式直接红灯拦截）
#    -PreferredIps 指定主力独享 IP 防忘切回；-AllowSharedAirport 允许合规地区共享机场直接放行
powershell -ExecutionPolicy Bypass -File .\scripts\win_claude_proxy_guard.ps1 -LaunchClaude -AllowSharedAirport

# 3. 在桌面一键生成「Claude 安全启动」与「代理全量配置体检」快捷方式
powershell -ExecutionPolicy Bypass -File .\scripts\win_claude_proxy_guard.ps1 -CreateDesktopShortcut

# 4. 可选（管理员）：开启 Windows 系统级 NRPT 防裸连物理保险丝
#    绑定 Claude/Anthropic 域名到 198.18.0.2（TUN DNS）；一旦忘开代理直接阻断解析，不影响任何其他网站
powershell -ExecutionPolicy Bypass -File .\scripts\win_claude_proxy_guard.ps1 -EnableKillSwitch

# 5. 无损移除系统级防裸连物理保险丝
powershell -ExecutionPolicy Bypass -File .\scripts\win_claude_proxy_guard.ps1 -DisableKillSwitch
```

**全量体检覆盖的 7 大维度**：
1. 代理内核进程、TUN 虚拟网卡在线状态、系统代理与当前激活订阅名称；
2. 运行模式（防误开 `direct`）与 `AI-ISP` 策略组选路（防误选香港/公告假节点/`DIRECT`）；
3. 生效配置完整性（IPv6 关闭、`respect-rules`、海外 DoH、`geosite:cn` 免假 IP、`sniffer`、`any:53` 劫持）；
4. 可选扩展脚本母本漂移比对（`-ReferenceScriptPath`）；
5. 单/双网卡联动（`strict-route` 与 SMHNR 搭配、内网排除、NRPT 规则、浏览器安全 DNS、防裸连锁状态）；
6. 国内真实 IP vs Claude Fake-IP 分流实测与出口禁区（`CN/HK/MO/RU` 等）硬拦截；
7. `bash.ws` 真实权威 DNS 泄露检测。

---

## 三、AI 账号长期防封与换机搬家规范

DNS 防护是必要基础，结合以下 4 条可最大限度稳住主力账号：

1. **IP 纯净度优先**：优先选用原生静态 ISP / 低风控属性 VPS（可用 `IPQuality` 检查，确认 `Scamalytics=0`、`AbuseIPDB=0`、黑名单为 `0`）。
2. **多子账号使用边界（防连坐）**：`s-ui` 创建的多个子账号对外共享同一颗 VPS 出口 IP。少量合规个人日常使用风险较低，但须避免批量注册新号、高频自动化爬虫/中转池，且不将订阅链接公开扩散。
3. **避免跨区注册后切主力 IP**：不要先在公共机场（如日/新节点）注册账号，次日再切美国独享 IP 登录，容易触发异地异常风控。
4. **月付 VPS 到期换机「安全搬家」3 步**：
   - 优先原机续费或更换至**同一国家**的干净原生 IP；
   - 切换新 VPS 前暂停使用 AI 服务数小时，避免跨国「瞬移」；
   - 使用 `scripts/05_backup_restore.sh` 加密导出原机 `s-ui.db` 与证书，在新机传入 `--new-ip <新机IP>` 一键恢复（现有子账号免换随机订阅链接）；验收新机 IP 纯净度与零 DNS 泄露后再恢复日常使用。
