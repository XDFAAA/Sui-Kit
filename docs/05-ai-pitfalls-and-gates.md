# 05. 实战踩坑记录与 AI 强制验收门禁

> 所属项目：`Sui-Kit` · 返回 [文档目录](./README.md)

本文件记录了真实生产部署中遇到并已彻底解决的所有坑点。AI 在执行新 VPS 部署时必须逐条规避，严禁重踩。

---

## 一、16 个真实踩坑与根治方案

| # | 踩坑现象 | 根因定位 | 根治方案（已固化进脚本） |
|---|---|---|---|
| 1 | 盲跑官方 `s-ui` `install.sh` 导致当前代理瞬间断连 | 安装脚本检测到 `/etc/systemd/system/sing-box.service` 会直接 `systemctl stop sing-box` | 热切模式先检查该路径，`02_install_sui.sh` 默认 `ALLOW_STOP_SINGBOX=0` 拦截误杀，采用临时 `UDP 8444` 双活过渡 |
| 2 | 非交互运行 `s-ui` 安装后管理员密码落入默认弱密码或无复杂性警告 | 传 `n` 跳过交互时若 DB 已由 `migrate` 初始化可能跳过随机密码；纯 hex 密码缺大写与符号 | 安装后显式调用 `sui setting` 与 `sui admin`，并在加固阶段生成 20 位大小写+数字+符号强密码 |
| 3 | 调 `s-ui` `/api/login` 返回 `403 Forbidden` | `s-ui v1.7+` 开启同源校验，缺少 `Origin`/`Referer` 请求头被拒绝 | 所有 POST API 请求统一携带与目标一致的 `Origin` 和 `Referer` 头 |
| 4 | 通过 `127.0.0.1:2095` 调 API 建入站，生成订阅的节点地址变成 `127.0.0.1` | `s-ui` 根据 HTTP 请求的 `Host` 头自动填充入站公网地址 | 脚本走本地 TCP 连接 `127.0.0.1:2095`，同时保持 `Host: <VPS_IP>:2095`，且在 `addrs` 中显式指定公网 IP |
| 5 | 订阅节点名出现重复拼接（如 `Node-HY2Node-HY2`） | `s-ui` 会将入站 `tag` 与 `addrs[].remark` 直接字符串拼接 | 创建入站时 `addrs[].remark` 必须设为 `""`（空字符串） |
| 6 | 创建或编辑用户后，拉取订阅报 `HTTP 400 Error!`，日志提示 `unexpected end of JSON input` | ① `new` 用户未传 `"links": []`；② `/api/load` 返回的用户对象省略了 `config` 字段，直接拿去 `edit` 会把 `config` 置空 | 创建用户必传 `"links": []`；编辑用户时务必显式带上完整的 `config`（含 `hysteria2` 与 `vless` 凭据）与 `links: []` |
| 7 | 删除入站 `object=inbounds, action=del` 传入数字 ID 失败 | `s-ui` 删除入站的 `data` 接收的是带引号的 JSON 字符串 tag（如 `'"Node-HY2-tmp"'`），而非裸数字 ID | 删除入站时传 JSON 编码后的入站 `tag` 字符串 |
| 8 | 默认 `/sub/<name>` 路径易被扫描探测或枚举串号 | `s-ui` 直接用用户 `name` 作为订阅 URL 末段 | 必须使用随机 `subPath`（`/s_<8位>/`）+ 16 位高熵随机用户 `name`，可读标签只写 `desc` |
| 9 | Karing 等手机客户端订阅信息标红显示 `... / 0 B` 与 `1970/1/1` | 客户端将 `total=0`（无限）与 `expire=0`（永不过期）按字面渲染为 0 字节与 Unix 0 时间戳 | 为主账号与朋友账号均设置具体的合理流量上限（如 `1024 GB` / `100 GB`）与 VPS 到期日（如 `2027-01-21`） |
| 10 | 客户端全局脚本仍硬编码同名旧节点，或加全端口直连后受限网 SSH/HTTPS 面板断连（`ERR_CONNECTION_CLOSED` / 超时） | ① 同名硬编码节点用旧密码覆写了新订阅；② 企业防火墙常拦截直连公网非标 SSH（30022）与非标 HTTPS（2095）握手 | 全局脚本彻底移除所有节点定义；使用 `AND` 规则**仅让 `<VPS_IP>:<SUB_PORT>` 走 `DIRECT`**，SSH 与 HTTPS 面板自动走 `Proxy` 穿墙抗丢包 |
| 11 | 开启 TUN + `fake-ip` 且已在 UI 排除 `10.0.0.0/8`，但个别公司内网业务域名仍打不开 | 该域名（常见于企业多根域 OA/审批流）漏配进内网白名单，系统将其解析为 Clash 虚拟地址 `198.18.x.x` 且由公共 DNS 处理，拿不到真实 `10.x.x.x` 内网 IP | 用 `Resolve-DnsName` 对比系统解析与内网 DNS 确认后，将域名加入全局脚本 `officeDomains`（模板单一数据源自动联动 `DIRECT`、`nameserver-policy` 与 `fake-ip-filter`），双网卡补齐 NRPT，重载后执行 `ipconfig /flushdns` 清缓存 |
| 12 | 给 HY2 开启端口跳跃（`ports: 20000-50000`）后，电脑端浏览器每隔 30 秒网页加载转圈卡顿 | `s-ui` 下发 Clash YAML 时未携带 `hop-interval`，Mihomo 默认每 30 秒跳端口；客户端复用同一本地 UDP 源端口经 `DNAT -> :8443` 时，与 120 秒未过期的 Linux `nf_conntrack` 五元组冲突，内核被迫每 30 秒重写源端口并触发 QUIC 路径迁移与流取消（`stream canceled by remote`） | 抗运营商 UDP 限流优先使用 **`obfs: salamander` 混淆 + `16 MiB` UDP 缓冲 + 单端口 `8443` + `Auto-Fallback`**；端口跳跃保持**默认关闭**，仅在极少数强制单端口限流环境按需开启 |
| 13 | 将 HY2 带宽调大到 `200–500 Mbps` 后，下载与刷视频反而变慢、首字节变高 | Hysteria 2 Brutal 拥塞控制按设定值硬发包；当设定值远超实际跨海物理带宽（如 `60 Mbps` 线路填 `500 Mbps`）时，大量超发包被中间运营商丢弃，造成重传风暴（实测 `500M Brutal` 仅 `35 Mbps`，远低于 `BBR` 的 `62 Mbps`） | 服务端 HY2 默认开启 **`ignore_client_bandwidth: true`** 且两端留空 `up_mbps`/`down_mbps`，改用 **自适应 BBR**，自动贴合宽带、5G 与晚高峰真实带宽（提速 76%，零超发丢包） |
| 14 | 出口 IP 已是纯净美国原生 IP 且开了 TUN + `fake-ip`，但 DNS 泄露检测仍暴露中国电信/物理网卡 DNS，增加 Claude 等 AI 风控风险 | ① Clash `dns.nameserver` 仅配国内 DoH 且未开 `respect-rules: true`，未命中域名白名单的海外请求落到末尾 `GEOIP,CN` 时被迫走国内 DNS 解析；② Windows 默认开启 SMHNR（智能多宿主名称解析），双网卡且 `strict-route: false` 时系统并发向物理网卡 DNS 发包 | 订阅模板与全局脚本统一升级为 **`respect-rules: true` + `proxy-server-nameserver` + 默认海外 DoH（`1.1.1.1`/`8.8.8.8`）+ `nameserver-policy` 仅将 `geosite:cn,private` 交给国内 DoH + 开启 `sniffer`**；Windows 单网卡用户开启 TUN 严格路由，双网卡公司内网用户保持关闭严格路由并关闭 Windows SMHNR |
| 15 | 关闭 Windows SMHNR 或开启 TUN 严格路由后，微信（`Weixin.exe`）等国内 App 发消息转圈卡顿、耗时很久 | 关闭旁路物理 DNS 并发后，所有国内 App 的域名查询全部进入 Clash 并返回 `198.18.x.x` Fake-IP；微信等自带私有网络库/长连接池的国内 App 对保留段假 IP 兼容性差，反复超时重连；逐个手工加软件白名单无法覆盖未来新增的国内应用 | 利用 Mihomo 原生特性，在 **`dns.fake-ip-filter` 直接加入 `"geosite:private"` 与 `"geosite:cn"`**（一次性放行 11 万+ 国内域名直返真实国内 IP，海外域名仍严格走 Fake-IP 防泄露），同时将更稳的阿里 DoH 置于腾讯 DoH 之前，并在 `sniffer.skip-domain` 中跳过微信域名 |
| 16 | 已配置 `Weixin.exe` 直连与 `geosite:cn` 免假 IP，但开启 TUN 模式时电脑版微信登录仍偶发报错「网络连接已断开」 | ① TUN 用户态协议栈在本地毫秒级向客户端伪造返回 `TCP SYN-ACK`，废掉了微信底层网络库的多 IP 并发握手竞速（Happy Eyeballs），使微信误选本地缓存中的失效服务器节点并在后台直连超时后被掐断；② `sniffer` 嗅探 `HTTP 80/8080-8880` 时，无法在嗅探前识别纯 IP 微信 `MMTLS` 二进制握手，导致首包被扣留直至嗅探失败 | ① `sniffer` 移除无用的 `HTTP 80/8080-8880` 嗅探，仅保留 **`TLS/QUIC [443]`** 并补齐 `+.weixin.qq.com.cn` / `+.qq.com` 跳过列表；② 在 Clash Verge `tun.route-exclude-address` 中按需追加腾讯微信常用国内长连网段（如 `125.88.0.0/16`、`183.47.0.0/16`、`183.60.0.0/16`、`119.147.0.0/16`、`14.116.0.0/16`），使微信长连直接走物理网卡原生竞速，同时丝毫不影响 `198.18.0.0/16` Fake-IP 接管海外 AI 流量 |

---

## 二、AI 交付前 6 项强制验收门禁（全部实测通过方可结案）

```bash
# 1. 旧默认路径彻底封死（期望 404 / 400）
curl -k -s -o /dev/null -w "old_panel:%{http_code}\n" "https://<VPS_IP>:<PANEL_PORT>/app/"
curl -s -o /dev/null -w "old_sub:%{http_code}\n" "http://<VPS_IP>:<SUB_PORT>/sub/me"
curl -s -o /dev/null -w "guess_me:%{http_code}\n" "http://<VPS_IP>:<SUB_PORT><SUB_PATH>me"

# 2. 新 HTTPS 面板登录成功（期望 HTTP 200 且 {"success":true}）
curl -k -s -w "\nHTTP:%{http_code}\n" -X POST "https://<VPS_IP>:<PANEL_PORT><WEB_PATH>api/login" \
  -H "Origin: https://<VPS_IP>:<PANEL_PORT>" \
  -H "Referer: https://<VPS_IP>:<PANEL_PORT><WEB_PATH>" \
  --data-urlencode "user=<ADMIN_USER>" \
  --data-urlencode "pass=<ADMIN_PASS>"

# 3. 每个用户新 Clash 订阅返回 HTTP 200，核查 Subscription-Userinfo、proxies、proxy-groups 与防 DNS 泄露段（respect-rules / sniffer）
curl -i -s -A "clash-verge/v2.0" "http://<VPS_IP>:<SUB_PORT><SUB_PATH><USER_TOKEN>?format=clash"

# 4. UFW 防火墙状态为 active 且仅含 5 个放行端口
ufw status verbose

# 5. s-ui 内核进程实际加载 GOMEMLIMIT，Swap 与 journald 生效
tr '\0' '\n' < /proc/$(pgrep -x sui)/environ | grep '^GOMEMLIMIT='
swapon --show
free -h

# 6. 客户端双节点测通与零 DNS 泄露核验：HY2 与 VLESS 均有延迟，AI 命中 AI-ISP，国内命中 DIRECT；
#    Windows 端运行 powershell -ExecutionPolicy Bypass -File .\scripts\win_dns_leak_guard.ps1 -Check 确认无国内 DNS 泄露
```
