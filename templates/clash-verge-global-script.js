/**
 * Sui-Kit · Windows Clash Verge (Mihomo 内核) 全局扩展脚本模板 — 纯规则叠加模式
 *
 * 设计红线：
 *   1. 绝不在此脚本中硬编码任何代理节点 IP、UUID 或密码，彻底避免覆盖 s-ui 订阅更新。
 *   2. 仅负责叠加：VPS 管理精细分流、公司内网直连与内网 DNS、办公/国内大流量软件进程直连、电脑端 AI 开发接口补齐。
 *   3. 绝不在此脚本中写入 config.tun.* 字段（新版 Clash Verge Rev 由 UI 独占接管 TUN 配置，脚本写入会触发警告并被丢弃；
 *      内网排除路由请直接在客户端界面「设置 → 虚拟网卡模式（齿轮）→ 排除自定义网段（旧版称排除路由地址）」填写 10.0.0.0/8）。
 *
 * 使用前请替换下方 <PLACEHOLDER> 占位符（若无公司内网需求，可清空 office* 相关数组）。
 */
function main(config) {
  // === 按实际环境替换以下常量 ===
  const VPS_IP = "<VPS_IP>";           // 例如 "1.2.3.4"
  const VPS_SUB_PORT = "<SUB_PORT>";   // 订阅端口，例如 "2096"

  config.ipv6 = false;

  // 若当前订阅已定义 AI-ISP 组则直接复用；否则兼容第三方共享机场，自动剔除流量公告假节点与港澳俄等 AI 禁区节点，优先置顶美/日/新合规节点
  const aiGroupName = "AI-ISP";
  config["proxy-groups"] = config["proxy-groups"] || [];
  if (!config["proxy-groups"].some((g) => g.name === aiGroupName)) {
    const hasProxy = config["proxy-groups"].some((g) => g.name === "Proxy");
    const allProxyNames = (config.proxies || []).map((p) => p.name);
    const infoNodeRe = /剩余流量|距离下次|套餐到期|官网|网址|过期|流量重置|订阅|群组|客服/i;
    const bannedRegionRe = /香港|\bHK\b|Hong\s*Kong|澳门|\bMO\b|Macao|Macau|中国|大陆|\bCN\b|俄罗斯|\bRU\b|Russia|伊朗|\bIR\b|朝鲜|\bKP\b/i;
    const tier1UsRe = /美国|\bUS\b|United\s*States|盐湖城|洛杉矶|圣何塞|西雅图|凤凰城|硅谷|纽约|芝加哥/i;
    const tier2SafeRe = /日本|\bJP\b|Japan|东京|大阪|新加坡|\bSG\b|Singapore|英国|\bUK\b|德国|\bDE\b/i;

    const realNodes = allProxyNames.filter((n) => !infoNodeRe.test(n));
    const safeNodes = realNodes.filter((n) => !bannedRegionRe.test(n));
    const candidateNodes = safeNodes.length > 0 ? safeNodes : (realNodes.length > 0 ? realNodes : allProxyNames);
    const sortedCandidates = [
      ...candidateNodes.filter((n) => tier1UsRe.test(n)),
      ...candidateNodes.filter((n) => !tier1UsRe.test(n) && tier2SafeRe.test(n)),
      ...candidateNodes.filter((n) => !tier1UsRe.test(n) && !tier2SafeRe.test(n))
    ];

    config["proxy-groups"].unshift({
      name: aiGroupName,
      type: "select",
      proxies: hasProxy
        ? ["Proxy", ...sortedCandidates]
        : (sortedCandidates.length ? sortedCandidates : ["DIRECT"])
    });
  }

  // 公司内网 DNS 与域名清单（单一数据源：新增企业内网根域/业务域只需填在这里，
  // 脚本会自动同步生成 DIRECT 规则、nameserver-policy 与 fake-ip-filter，避免漏配导致被解析为 198.18.x.x）
  const officeDns = [
    // "udp://<OFFICE_DNS_1>#以太网",
    // "udp://<OFFICE_DNS_2>#以太网"
  ];
  const officeDomains = [
    // "+.<CORP_DOMAIN_1>",
    // "+.<CORP_DOMAIN_2>",
    // "<CORP_APP_HOST>"
  ];
  const officeDirectRules = officeDomains.map((d) =>
    d.startsWith("+.")
      ? `DOMAIN-SUFFIX,${d.slice(2)},DIRECT`
      : `DOMAIN,${d},DIRECT`
  );

  // 第一优先级：VPS 管理精细分流 + 公司内网 + 国内大流量/办公进程直连
  const directRules = [
    // 仅保留订阅端口直连兜底；SSH 与 HTTPS 管理面板自动走 Proxy（穿透企业防火墙并享 HY2 抗丢包）
    `AND,((IP-CIDR,${VPS_IP}/32,no-resolve),(DST-PORT,${VPS_SUB_PORT})),DIRECT`,

    // 私有内网段与企业内网域名直连（短主机名可按需单独补充）
    "IP-CIDR,10.0.0.0/8,DIRECT,no-resolve",
    // "DOMAIN,<INTRANET_SHORT_HOST>,DIRECT",
    ...officeDirectRules,

    // 大流量国内下载客户端直连（开 TUN 时避免走代理或反复匹配规则）
    "PROCESS-NAME,quark_cloud_drive.exe,DIRECT",
    "PROCESS-NAME,QuarkCloudDrive.exe,DIRECT",

    // 常见国内办公/通讯进程直连（按需增删）
    "PROCESS-NAME,Weixin.exe,DIRECT",
    "PROCESS-NAME,WeChat.exe,DIRECT",
    "PROCESS-NAME,WeixinAppEx.exe,DIRECT",
    "PROCESS-NAME,WeChatAppEx.exe,DIRECT",
    "DOMAIN-SUFFIX,weixin.qq.com,DIRECT",
    "DOMAIN-SUFFIX,weixin.qq.com.cn,DIRECT",
    "DOMAIN-SUFFIX,wechat.com,DIRECT",
    "DOMAIN-SUFFIX,servicewechat.com,DIRECT",
    "PROCESS-NAME,OUTLOOK.EXE,DIRECT"
  ];

  // 拦截海外代理出口的 HTTP/3 (UDP:443 QUIC)，强制浏览器走 TCP HTTP/2 复用代理隧道，
  // 消除 QUIC-over-HY2 双重拥塞与跨国丢包/MTU 分片黑洞（保留国内与私有域 UDP:443 直连）
  const quicBlockRules = [
    "AND,((NETWORK,UDP),(DST-PORT,443),(NOT,((GEOSITE,cn))),(NOT,((GEOSITE,private)))),REJECT"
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

  config.rules = [...new Set([...directRules, ...quicBlockRules, ...aiRules, ...baseRules])];

  // 若有内网短主机名映射，可在此追加：
  // config.hosts = { ...config.hosts, "<SHORT_HOST>": "<FQDN_HOST>" };

  // 防 DNS 泄露配置：海外/未知域名通过代理走 DoH；全量国内与私有域通过 geosite:cn/private 直返真实 IP 防微信等国内 App 卡顿
  const domesticDns = [
    "https://dns.alidns.com/dns-query",
    "https://doh.pub/dns-query"
  ];
  const foreignDns = [
    "https://1.1.1.1/dns-query",
    "https://8.8.8.8/dns-query"
  ];

  const prevDns = config.dns || {};
  const prevPolicy = prevDns["nameserver-policy"] || {};
  const prevFilter = prevDns["fake-ip-filter"] || [];

  const nameserverPolicy = {
    ...prevPolicy,
    "geosite:cn,private": domesticDns
  };
  if (officeDns.length > 0 && officeDomains.length > 0) {
    for (const domain of officeDomains) {
      nameserverPolicy[domain] = officeDns;
    }
  }

  config.dns = {
    ...prevDns,
    enable: true,
    ipv6: false,
    "enhanced-mode": "fake-ip",
    "fake-ip-range": prevDns["fake-ip-range"] || "198.18.0.1/16",
    "fake-ip-filter-mode": "blacklist",
    "fake-ip-filter": [
      ...new Set([
        "geosite:private",
        "geosite:cn",
        "*.lan",
        "*.local",
        ...officeDomains,
        "+.msftconnecttest.com",
        "+.msftncsi.com",
        "time.*.com",
        "ntp.*.com",
        "+.stun.*.*",
        "+.stun.*.*.*",
        "localhost.ptlogin2.qq.com",
        ...prevFilter
      ])
    ],
    "respect-rules": true,
    "default-nameserver": ["223.5.5.5", "119.29.29.29"],
    "proxy-server-nameserver": domesticDns,
    "direct-nameserver": domesticDns,
    nameserver: foreignDns,
    "nameserver-policy": nameserverPolicy
  };

  // 开启域名嗅探（仅嗅探 443 TLS/QUIC 还原缓存 IP 域名；不嗅探 80/8080 明文 HTTP，避免扣留微信纯 IP MMTLS 握手首包）
  config.sniffer = {
    enable: true,
    "parse-pure-ip": true,
    sniff: {
      TLS: { ports: [443] },
      QUIC: { ports: [443] }
    },
    "skip-domain": [
      "Mijia Cloud",
      "+.push.apple.com",
      "+.weixin.qq.com",
      "+.weixin.qq.com.cn",
      "+.wechat.com",
      "+.servicewechat.com",
      "+.qq.com",
      ...officeDomains
    ]
  };

  return config;
}
