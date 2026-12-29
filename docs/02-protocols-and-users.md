# 02. 双协议入站、防串号多用户与 Clash 订阅模板

> 所属项目：`Sui-Kit` · 返回 [文档目录](./README.md)

本阶段目标：通过 `s-ui` 官方 API 一次性建立「抗丢包主力 + 抗封锁兜底」双入站、高熵防串号多用户体系与开箱即用的 Clash 分流模板。

---

## 1. 为什么采用 Hysteria 2 + VLESS Reality 双协议

| 维度 | Hysteria 2（主力，UDP 8443 + Salamander 混淆 + 自适应 BBR） | VLESS + Reality（备用，TCP 443） |
|---|---|---|
| 底层传输 | UDP + QUIC + 自适应 BBR（默认开启 `ignore_client_bandwidth: true`） | TCP + TLS 1.3 + Reality 偷取证书 |
| 抗跨境丢包能力 | **极强**（跨海丢包下仍可稳在低延迟与高吞吐，且不盲目超发丢包） | 较弱（TCP 丢包重传与降速会导致 800–1800 ms） |
| 抗运营商限速/拦截 | 默认开启 **`obfs: salamander`（UDP 混淆）** + `16 MiB` 内核缓冲 + 自适应 BBR，有效绕过移动 5G 对裸 QUIC 的 DPI 拦截（端口跳跃保持按需可选，避免 30s 高频跳跃触发 `nf_conntrack` 冲突致桌面端卡顿） | **极强**（伪装 `www.apple.com` 443，极难拦截） |
| 证书要求 | 自签 ECDSA 证书 + SHA256 指纹锁定（免域名） | 无需证书，自动生成 X25519 密钥对与 ShortID |

**结论**：日常选 **`Auto-Fallback`** 组自动优先走 **Hysteria 2**；外出使用移动 5G 蜂窝流量即使遇到极端 UDP 丢包，也会自动容灾切至 **VLESS + Reality** 兜底，HY2 恢复后再自动切回。

> **为什么默认采用自适应 BBR 而非固定 Brutal 带宽？** 跨太平洋普通国际线路实测显示：将 Brutal 虚标至 `500 Mbps` 时因严重超发丢包，实际下载反而跌至 `35 Mbps`；改为服务端开启 **`ignore_client_bandwidth: true`（自适应 BBR，两端不填固定带宽上限）** 后，同线路实测飙升至 **`62+ Mbps`（提速 76%）**，且自动适配电脑宽带、手机 5G 与晚高峰波动，零调参即达满血状态。

---

## 2. 订阅路径防枚举与多用户隔离（关键安全规范）

在 `s-ui` 中，**用户的 `name` 字段直接作为订阅 URL 的最后一段**（`/sub/<name>`）。若使用可预测名称（如 `me`、`user1`），存在被自动化扫描或路径枚举的风险。

**强制规范**：
1. **隐藏订阅路径前缀**：将默认 `/sub/` 改为随机 8 位前缀（如 `/s_<8位随机>/`）；
2. **高熵随机用户 `name`**：所有用户的 `name` 统一生成 16 位不可预测随机字符（如 `m9k2...`、`u7p4...`）；
3. **人类备注写入 `desc`**：例如 `Primary (1024GB)`、`Sub-01 (100GB)`，在后台列表一眼可辨；
4. **显式填写流量与到期日（避坑 Karing 标红）**：
   - `s-ui` 返回 `total=0` / `expire=0` 表示无限，但部分手机客户端（如 Karing）会误判为 `0 B` 超流与 `1970/1/1` 过期而标红；
   - 推荐为主账号直接填 VPS 真实月配额（如 `1024 GB`）和 VPS 到期日（如 `2027-01-21`），子账号同样填合理流量上限（如 `100` / `150 GB`）与 VPS 到期日。

---

## 3. Clash 订阅模板自动展开机制

`s-ui v1.7+` 内置了强大的 Clash YAML 模板合并引擎（`sub/clashService.go`），只需开启以下 5 个设置开关：

| 设置键 | 推荐值 | 作用 |
|---|---|---|
| `subShowInfo` | `"true"` | 响应头注入 `Subscription-Userinfo`，客户端显示剩余流量与到期日 |
| `subClashUdp` | `"true"` | 所有生成节点自动开启 `udp: true` |
| `subClashNoDefGrp` | `"true"` | 关闭内置默认代理组，完全使用 `templates/clash-sub-template.yaml` 的分组 |
| `subClashSprtAll` | `"true"` | 支持在 `proxy-groups[].proxies` 中写 `all`，自动按入站顺序展开该用户的全部节点 |
| `subRemarkPrefix` | `"false"` | 节点名直接等于入站 `tag`，不拼接多余前缀 |

配合 `templates/clash-sub-template.yaml` 后，每个用户的订阅链接（特别是带 `?format=clash` 后缀）都会自动生成包含：
- 禁用 IPv6 + 防 DNS 泄露体系（默认海外加密 DoH `1.1.1.1` / `8.8.8.8` + `respect-rules: true`，仅 `geosite:cn,private` 走阿里/腾讯国内 DoH，且 `fake-ip-filter` 放行全量国内域名直返真实 IP 防软件卡顿）+ `sniffer` 域名嗅探；
- `Auto-Fallback`（自动容灾，默认优先 HY2、超时 3 秒切 VLESS）、`Proxy`（`Auto-Fallback` + `all` + `DIRECT`）与 `AI-ISP`（`Auto-Fallback` + `all`）三策略组；
- Claude / ChatGPT / Gemini 全部锁死 `AI-ISP`，局域网与 `GEOSITE,cn` / `GEOIP,CN` 自动直连。

---

## 4. 一键自动化执行（全新 VPS）

将 `scripts/03_configure_sui_api.py` 与 `templates/clash-sub-template.yaml` 放到 VPS 上（或通过 SSH 管道执行）：

```bash
python3 03_configure_sui_api.py \
  --vps-ip <VPS_IP> \
  --panel-port 2095 --sub-port 2096 \
  --admin-user <TEMP_ADMIN_USER> --admin-pass '<TEMP_ADMIN_PASS>' \
  --node-prefix '<NODE_PREFIX>' \
  --hy2-port 8443 --vless-port 443 \
  --hy2-sni bing.com --reality-domain www.apple.com \
  --expiry <YYYY-MM-DD> \
  --users 'me:1024:owner,friend1:100:friends,friend2:100:friends' \
  --template ./clash-sub-template.yaml \
  --mode fresh \
  --harden
```

脚本执行完毕后会输出脱敏隔离后的最终交付清单（HTTPS 面板地址、新管理员账号密码、以及各用户的专属 Clash 订阅链接）。
