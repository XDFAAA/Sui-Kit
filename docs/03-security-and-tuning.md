# 03. 面板安全加固、UFW 防火墙与小内存 VPS 调优

本阶段目标：将暴露面压缩到最小、防止后台登录被抓包或扫描爆破，并确保 1 GiB 内存 VPS 长期运行不发生 OOM（内存溢出）。

---

## 1. `s-ui` 面板安全加固清单（`03_configure_sui_api.py --harden` 已自动包含）

1. **隐藏面板路径（`webPath`）**：将默认 `/app/` 替换为 `/p_<10位随机>/`，阻断全网针对默认后台路径的自动化扫描（旧 `/app/` 返回 `404`）。
2. **仅面板开启 HTTPS，订阅保持 HTTP**：
   - `webCertFile=/etc/sing-box/hy2.crt`、`webKeyFile=/etc/sing-box/hy2.key`：管理后台 `2095` 强制走 TLS 加密，防止在公司网或公共 WiFi 登录时明文暴露密码（首次访问浏览器点「高级 → 继续前往」即可）；
   - `subCertFile=""`、`subKeyFile=""`：订阅端口 `2096` 保持 HTTP，保证手机/电脑代理客户端在无域名环境下无需跳过证书校验即可拉取订阅。
   - *(进阶：若后续配置了独立域名与 Let's Encrypt 正规证书，可将面板与订阅均升级为无警告 HTTPS。)*
3. **高强度管理员凭据**：随机用户名（`ops_<6位>`）+ 20 位大小写/数字/符号混合强密码；交付后建议用户直接在网页「管理员」处改为仅本人知晓的密码。
4. **会话自动过期（`sessionMaxAge`）**：设为 `120`（注意 `s-ui` 源码中单位为**分钟**，即 2 小时自动过期），配合 `Secure` + `HttpOnly` + `SameSite=Strict` Cookie 防护。

---

## 2. UFW 最小暴露面防火墙 + `GOMEMLIMIT` 内存软上限

在 VPS 上运行 `scripts/04_harden_ufw_and_mem.sh`（**务必显式传入正确的 `SSH_PORT`**）：

```bash
SSH_PORT=<SSH_PORT> HY2_PORT=8443 VLESS_PORT=443 PANEL_PORT=2095 SUB_PORT=2096 \
  GOMEMLIMIT=384MiB bash 04_harden_ufw_and_mem.sh
```

脚本执行的加固内容：
1. **UFW 防火墙**：默认拒绝所有入站、允许出站，仅放行 5 个必需端口（IPv4 & IPv6）：
   - `<SSH_PORT>/tcp`（SSH，**最先放行严防锁死**）
   - `443/tcp`（VLESS + Reality）
   - `8443/udp`（Hysteria 2）
   - `2095/tcp`（`s-ui` HTTPS 面板）
   - `2096/tcp`（`s-ui` 订阅服务）
2. **Go 运行时内存软上限**：写入 `/etc/systemd/system/s-ui.service.d/memlimit.conf`（`Environment="GOMEMLIMIT=384MiB"`）。使用 systemd drop-in 独立文件，后续运行 `s-ui update` 升级主服务文件时不会丢失该配置。
3. **系统日志限额**（已在 `01_vps_init.sh` 中配置）：`/etc/systemd/journald.conf.d/size-limit.conf` 限制 `RuntimeMaxUse=16M`、`SystemMaxUse=30M`、`MaxRetentionSec=14day`，避免长期运行导致 `systemd-journald` 占用数十上百 MiB 内存。

---

## 3. 1 GiB 内存 VPS 监控排障常识

- **为什么云商面板显示内存 70%~80%，其实并不紧张？**
  - 宿主机监控通常将 Linux 的磁盘读缓存（`buff/cache`）计入“已用内存”。判断真实内存压力请以 VPS 内部 `free -h` 的 **`available`（立即可用内存）** 和 **`Swap used`** 为准。
  - 正常优化后的 1 GiB 节点典型参考值：`used` 约 280–320 MiB，`available` 约 650+ MiB，`sui` 进程约 65–90 MiB，`Swap used` 为 `0 B`。
- **切勿盲目执行 `drop_caches`**：手动清理页缓存只会让云商面板数字暂时变低，反而降低磁盘读取性能。
- **保留 `fail2ban`**：若系统自带 `fail2ban-server`（约占 40 MiB），建议保留以防 SSH 暴力破解。
- **VPS 初始 `root` 密码与自动续费**：首次登录后务必手动执行 `passwd` 修改初始 `root` 密码，并在云商后台按需关闭自动续费。
