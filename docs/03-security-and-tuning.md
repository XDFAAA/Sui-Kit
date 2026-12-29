# 03. 面板安全加固、UFW 防火墙与小内存 VPS 调优

> 所属项目：`Sui-Kit` · 返回 [文档目录](./README.md)

本阶段目标：将暴露面压缩到最小、防止后台登录被抓包或扫描爆破，并确保 1 GiB 内存 VPS 长期运行不发生 OOM（内存溢出）。

---

## 1. `s-ui` 面板安全加固清单（`03_configure_sui_api.py --harden` 已自动包含）

1. **隐藏面板路径（`webPath`）**：将默认 `/app/` 替换为 `/p_<10位随机>/`，阻断全网针对默认后台路径的自动化扫描（旧 `/app/` 返回 `404`）。
2. **仅面板开启 HTTPS（独立证书解耦指纹），订阅保持 HTTP**：
   - `webCertFile=/etc/sing-box/panel.crt`、`webKeyFile=/etc/sing-box/panel.key`：管理后台 `2095` 强制走 TLS 加密，且**使用与 HY2（`8443/udp`）完全独立的随机 CN 自签证书**（私钥权限强制 `0600`），切断全网测绘引擎（Censys / Shodan / FOFA）通过相同证书 SHA256 指纹关联识别代理节点与后台端口的路径；
   - 可选极致隐蔽模式：传入 `--panel-listen 127.0.0.1` 与 `PANEL_LOCAL_ONLY=1`，让 `2095` 仅绑定本地回环且不在 UFW 对公网放行，日常通过 `ssh -L 2095:127.0.0.1:2095` 隧道零暴露访问；
   - `subCertFile=""`、`subKeyFile=""`：订阅端口 `2096` 保持 HTTP，保证手机/电脑代理客户端在无域名环境下无需跳过证书校验即可拉取订阅。
   - *(进阶：若后续配置了独立域名与 Let's Encrypt 正规证书，可将面板与订阅均升级为无警告 HTTPS，避免直连刷新订阅时在运营商链路暴露明文订阅路径。)*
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

---

## 4. 状态加密备份与换机无缝搬家（`scripts/05_backup_restore.sh`）

多用户场景下若 VPS 损坏或月付到期换机，重新随机生成订阅会导致所有子账号客户端失联。使用内置备份恢复脚本可 **100% 保留所有用户的随机订阅路径、Token、流量统计与节点密钥**：

```bash
# 1. 在原 VPS 一键打包备份（可选 --encrypt 使用 AES-256-CBC + PBKDF2 密码加密）
BACKUP_PASSPHRASE='你的备份密码' bash scripts/05_backup_restore.sh backup --encrypt

# 2. 在新 VPS 安装好基础环境与 s-ui 后，一键恢复并自动将入站/订阅 IP 替换为新机公网 IP
BACKUP_PASSPHRASE='你的备份密码' bash scripts/05_backup_restore.sh restore \
  --in /root/sui-backup-YYYYMMDD-HHMMSS.tar.gz.enc \
  --new-ip <NEW_VPS_IP>
```
