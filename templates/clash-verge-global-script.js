/**
 * Windows Clash Verge (Mihomo 内核) 全局扩展脚本模板 — 纯规则叠加模式
 *
 * 设计红线：
 *   1. 绝不在此脚本中硬编码任何代理节点 IP、UUID 或密码，彻底避免覆盖 s-ui 订阅更新。
 *   2. 仅负责叠加：VPS 管理精细分流、TUN 排除公司内网网段、公司内网直连与内网 DNS、办公/国内大流量软件进程直连、电脑端 AI 开发接口补齐。
 *
 * 使用前请替换下方 <PLACEHOLDER> 占位符（若无公司内网需求，可清空 office* 相关数组）。
 */
function main(config) {
  // === 按实际环境替换以下常量 ===
  const VPS_IP = "<VPS_IP>";           // 例如 "1.2.3.4"
  const VPS_SUB_PORT = "<SUB_PORT>";   // 订阅端口，例如 "2096"

  config.ipv6 = false;

  // 若当前订阅已定义 AI-ISP 组则直接复用；否则兜底指向 Proxy 或当前节点列表
  const aiGroupName = "AI-ISP";
  config["proxy-groups"] = config["proxy-groups"] || [];
  if (!config["proxy-groups"].some((g) => g.name === aiGroupName)) {
    const hasProxy = config["proxy-groups"].some((g) => g.name === "Proxy");
    const proxyNames = (config.proxies || []).map((p) => p.name);
    config["proxy-groups"].unshift({
      name: aiGroupName,
      type: "select",
      proxies: hasProxy ? ["Proxy", ...proxyNames] : (proxyNames.length ? proxyNames : ["DIRECT"])
    });
  }

  // TUN 层显式排除公司内网网段（不强制覆盖 tun.enable，由客户端界面开关控制）
  // 防止开启 strict-route 时劫持内网；若公司还有 172.16.0.0/12 等内网段可一并追加
  // 注：Clash Verge Rev 的 UI 虚拟网卡设置可能会覆盖此字段，建议在界面「虚拟网卡设置 → 排除路由地址」同步填写 10.0.0.0/8
  config.tun = config.tun || {};
  config.tun["auto-detect-interface"] = true;
  const existingExclude = config.tun["route-exclude-address"] || [];
  config.tun["route-exclude-address"] = [
    ...new Set(["10.0.0.0/8", ...existingExclude])
  ];

  // 第一优先级：VPS 管理精细分流 + 公司内网 + 国内大流量/办公进程直连
  const directRules = [
    // 仅保留订阅端口直连兜底；SSH 与 HTTPS 管理面板自动走 Proxy（穿透企业防火墙并享 HY2 抗丢包）
    `AND,((IP-CIDR,${VPS_IP}/32,no-resolve),(DST-PORT,${VPS_SUB_PORT})),DIRECT`,

    // 私有内网段直连（按需保留或增删企业内网域名）
    "IP-CIDR,10.0.0.0/8,DIRECT,no-resolve",
    // "DOMAIN,<INTRANET_SHORT_HOST>,DIRECT",
    // "DOMAIN-SUFFIX,<CORP_DOMAIN>,DIRECT",

    // 大流量国内下载客户端直连（开 TUN 时避免走代理或反复匹配规则）
    "PROCESS-NAME,quark_cloud_drive.exe,DIRECT",
    "PROCESS-NAME,QuarkCloudDrive.exe,DIRECT",

    // 常见国内办公/通讯进程直连（按需增删）
    "PROCESS-NAME,Weixin.exe,DIRECT",
    "PROCESS-NAME,WeChat.exe,DIRECT",
    "PROCESS-NAME,WeixinAppEx.exe,DIRECT",
    "PROCESS-NAME,WeChatAppEx.exe,DIRECT",
    "DOMAIN-SUFFIX,weixin.qq.com,DIRECT",
    "DOMAIN-SUFFIX,wechat.com,DIRECT",
    "DOMAIN-SUFFIX,servicewechat.com,DIRECT",
    "PROCESS-NAME,OUTLOOK.EXE,DIRECT"
  ];

  // 第二优先级：电脑端 AI 与 Google / Antigravity 开发接口补齐（锁死 AI-ISP 组）
  const aiRules = [
    "DOMAIN-SUFFIX,anthropic.com," + aiGroupName,
    "DOMAIN-SUFFIX,claude.ai," + aiGroupName,
    "DOMAIN-SUFFIX,claude.com," + aiGroupName,
    "DOMAIN-SUFFIX,claudeusercontent.com," + aiGroupName,
    "DOMAIN-SUFFIX,clau.de," + aiGroupName,

    "DOMAIN-SUFFIX,openai.com," + aiGroupName,
    "DOMAIN-SUFFIX,chatgpt.com," + aiGroupName,
    "DOMAIN-SUFFIX,oaistatic.com," + aiGroupName,
    "DOMAIN-SUFFIX,oaiusercontent.com," + aiGroupName,
    "DOMAIN-SUFFIX,sora.com," + aiGroupName,
    "DOMAIN-SUFFIX,ai.com," + aiGroupName,

    "DOMAIN-SUFFIX,gemini.google.com," + aiGroupName,
    "DOMAIN-SUFFIX,aistudio.google.com," + aiGroupName,
    "DOMAIN-SUFFIX,makersuite.google.com," + aiGroupName,
    "DOMAIN-SUFFIX,generativelanguage.googleapis.com," + aiGroupName,
    "DOMAIN-SUFFIX,alkalimakersuite-pa.clients6.google.com," + aiGroupName,
    "DOMAIN-SUFFIX,geller-pa.googleapis.com," + aiGroupName,
    "DOMAIN-SUFFIX,proactivebackend-pa.googleapis.com," + aiGroupName,
    "DOMAIN-SUFFIX,cloudcode-pa.googleapis.com," + aiGroupName,
    "DOMAIN-SUFFIX,notebooklm.google.com," + aiGroupName,
    "DOMAIN-SUFFIX,notebooklm.google," + aiGroupName,
    "DOMAIN-SUFFIX,deepmind.com," + aiGroupName,
    "DOMAIN-SUFFIX,deepmind.google," + aiGroupName,
    "DOMAIN-SUFFIX,aicode.googleapis.com," + aiGroupName,
    "DOMAIN-SUFFIX,daily-cloudcode-pa.googleapis.com," + aiGroupName,
    "DOMAIN-SUFFIX,jetski-webchannel.googleapis.com," + aiGroupName
  ];

  // 兜底国内直连（若订阅本身已有 GEOSITE,cn / GEOIP,CN 则不重复插入）
  const baseRules = [...(config.rules || [])];
  const hasCnDirect = baseRules.some((r) => /GEOIP,CN|GEOSITE,cn/i.test(r));
  if (!hasCnDirect) {
    const cnFallback = [
      "GEOIP,PRIVATE,DIRECT,no-resolve",
      "GEOSITE,cn,DIRECT",
      "GEOIP,CN,DIRECT"
    ];
    const matchIdx = baseRules.findIndex((r) => /^(MATCH|FINAL),/i.test(r));
    if (matchIdx !== -1) {
      baseRules.splice(matchIdx, 0, ...cnFallback);
    } else {
      baseRules.push(...cnFallback);
    }
  }

  config.rules = [...new Set([...directRules, ...aiRules, ...baseRules])];

  // 公司内网 DNS 定向解析（按需填入企业 DNS 与域名；无内网需求保持空数组即可）
  const officeDns = [
    // "udp://<OFFICE_DNS_1>#以太网",
    // "udp://<OFFICE_DNS_2>#以太网"
  ];
  const officeDomains = [
    // "+.<CORP_DOMAIN>"
  ];

  // 若有内网短主机名映射，可在此追加：
  // config.hosts = { ...config.hosts, "<SHORT_HOST>": "<FQDN_HOST>" };

  const dns = config.dns || (config.dns = {});
  if (!dns.enable) {
    dns.enable = true;
    dns["enhanced-mode"] = dns["enhanced-mode"] || "fake-ip";
    dns["fake-ip-range"] = dns["fake-ip-range"] || "198.18.0.1/16";
    dns["default-nameserver"] = dns["default-nameserver"] || ["223.5.5.5", "119.29.29.29"];
    dns.nameserver = dns.nameserver || [
      "https://doh.pub/dns-query",
      "https://dns.alidns.com/dns-query"
    ];
  }
  dns.ipv6 = false;

  if (officeDns.length > 0 && officeDomains.length > 0) {
    dns["nameserver-policy"] = { ...dns["nameserver-policy"] };
    for (const domain of officeDomains) {
      dns["nameserver-policy"][domain] = officeDns;
    }
  }

  if (dns["enhanced-mode"] === "fake-ip") {
    const mode = dns["fake-ip-filter-mode"] || "blacklist";
    const current = dns["fake-ip-filter"] || [];
    if (mode === "blacklist") {
      dns["fake-ip-filter"] = [
        ...new Set([
          "*.lan",
          "*.local",
          ...officeDomains,
          ...current
        ])
      ];
    }
  }

  return config;
}
