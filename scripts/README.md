# 脚本说明

## 服务端脚本（Linux VPS · `root` 运行）

| 脚本 | 用途 |
| --- | --- |
| [01_vps_init.sh](./01_vps_init.sh) | 开启 BBR、扩容 UDP 缓冲、建 1 GB Swap 与 `tmux ops` |
| [02_install_sui.sh](./02_install_sui.sh) | 安全安装 `s-ui` 面板，支持热切共存与版本锁定 |
| [03_configure_sui_api.py](./03_configure_sui_api.py) | API 自动签证书、建双入站/子账号与 HTTPS 加固 |
| [04_harden_ufw_and_mem.sh](./04_harden_ufw_and_mem.sh) | 配置 UFW 最小端口放行与 `GOMEMLIMIT` 内存保护 |
| [05_backup_restore.sh](./05_backup_restore.sh) | 加密热备与换新 VPS 无缝搬家（免换订阅链接） |

## Windows 客户端脚本（PowerShell）

| 脚本 | 用途 |
| --- | --- |
| [win_dns_leak_guard.ps1](./win_dns_leak_guard.ps1) | 一键体检 DNS 泄露与双网卡 SMHNR 开关 |
| [win_claude_proxy_guard.ps1](./win_claude_proxy_guard.ps1) | 全量配置体检、Claude 安全启动与系统级防裸连锁 |

返回 [项目主页](../README.md) · [文档目录](../docs/README.md)
