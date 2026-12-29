<#
.SYNOPSIS
    Sui-Kit · 通用代理全量配置体检 + Claude 防忘开代理/防串禁区安全启动与系统级防裸连守护工具
    （兼容自建 VPS 独享节点、多订阅频繁切换与任意第三方多人共享机场节点）

.DESCRIPTION
    支持以下运行模式：
      1. -Check                （默认，100% 只读）7 大维度全量体检：
                                 - 代理内核进程、TUN 虚拟网卡实时状态、系统代理与当前激活订阅名称
                                 - 运行模式（防误开 direct 直连）与 AI 策略组选路（防误选香港/假节点/DIRECT）
                                 - 当前合成配置完整性（IPv6 关闭、respect-rules、海外 DoH、geosite:cn 免假 IP、sniffer、53 劫持）
                                 - 可选扩展脚本母本漂移比对（-ReferenceScriptPath）
                                 - 单/双网卡联动检查（strict-route vs SMHNR、内网网段排除、企业内网 NRPT、浏览器内置安全 DNS、系统防裸连锁状态）
                                 - 国内真实 IP vs Claude Fake-IP 分流实测
                                 - Claude 真实出口地区禁区拦截（CN/HK/MO/RU 等）与独享节点 vs 第三方共享机场智能识别
                                 - bash.ws 真实 DNS 泄露检测（加 -Quick 可跳过以实现 2 秒极速体检）
      2. -LaunchClaude         （2 秒极速预检门禁 + 安全启动 Claude）
                                 - 忘开代理 / 断网 / 误选香港等禁区 / 误开全局直连 -> 红灯弹窗硬拦截，绝不启动 Claude
                                 - 若设置了 -PreferredIps 且当前切到了第三方共享机场合规地区（如美/日/新）：
                                   默认弹窗提醒确认（防捣鼓完忘切回主力节点）；加 -AllowSharedAirport 则合规地区直接放行
      3. -EnableKillSwitch     （需管理员）启用系统级 NRPT 防裸连物理保险丝（绑定 198.18.0.2 Mihomo TUN DNS）
                                 - 兼容任意自建或第三方机场订阅；一旦忘开 Clash/TUN 裸连，系统底层直接阻断 Claude 域名解析（出差港澳 Wi-Fi 亦不会裸连泄露），不影响其他国内外网站
      4. -DisableKillSwitch    （需管理员）无损移除系统级 NRPT 防裸连物理保险丝
      5. -CreateDesktopShortcut 在桌面生成「Claude 安全启动」与「代理全量配置体检」快捷方式

.EXAMPLE
    # 零配置通用全量体检（适用于任何自建或第三方机场用户）
    powershell -ExecutionPolicy Bypass -File .\scripts\win_claude_proxy_guard.ps1 -Check

    # 第三方共享机场用户一键安全启动 Claude（只要非港澳陆俄禁区且代理正常即放行）
    powershell -ExecutionPolicy Bypass -File .\scripts\win_claude_proxy_guard.ps1 -LaunchClaude -AllowSharedAirport

    # 有主力独享 IP 的用户（切到其他机场时会贴心提醒确认）
    powershell -ExecutionPolicy Bypass -File .\scripts\win_claude_proxy_guard.ps1 -Check -PreferredIps "203.0.113.10"
#>
[CmdletBinding(DefaultParameterSetName = 'Check')]
param(
    [Parameter(ParameterSetName = 'Check')]
    [switch]$Check,

    [Parameter(ParameterSetName = 'Launch')]
    [switch]$LaunchClaude,

    [Parameter(ParameterSetName = 'EnableKS')]
    [switch]$EnableKillSwitch,

    [Parameter(ParameterSetName = 'DisableKS')]
    [switch]$DisableKillSwitch,

    [Parameter(ParameterSetName = 'Shortcut')]
    [switch]$CreateDesktopShortcut,

    [string[]]$PreferredIps = @(),

    [switch]$AllowSharedAirport,

    [string]$LaunchTarget = 'https://claude.ai/new',

    [string[]]$CorpDomains = @(),

    [string[]]$CorpDnsServers = @(),

    [string]$CorpSubnet = '',

    [string]$ReferenceScriptPath = '',

    [switch]$Quick,

    [switch]$DryRun,

    [switch]$NoPause
)

$ErrorActionPreference = 'Continue'
try {
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
} catch {}

$KillSwitchComment = 'Claude-AntiBareConnect-Guard'
$KillSwitchNamespaces = @(
    'claude.ai', '.claude.ai',
    'anthropic.com', '.anthropic.com',
    'claude.com', '.claude.com'
)
$BannedCountries = @('CN', 'HK', 'MO', 'RU', 'BY', 'IR', 'KP', 'CU', 'SY')
$SmhnrPolicyPath = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'
$SmhnrPolicyName = 'DisableSmartNameResolution'

$PassList = New-Object System.Collections.Generic.List[string]
$WarnList = New-Object System.Collections.Generic.List[string]
$FailList = New-Object System.Collections.Generic.List[string]
$FixTips  = New-Object System.Collections.Generic.List[string]

function Add-CheckResult {
    param(
        [ValidateSet('PASS', 'WARN', 'FAIL')]
        [string]$Level,
        [string]$Title,
        [string]$Detail,
        [string]$Fix = ''
    )
    switch ($Level) {
        'PASS' {
            $PassList.Add($Title)
            Write-Host ("  [正常] {0}：{1}" -f $Title, $Detail) -ForegroundColor Green
        }
        'WARN' {
            $WarnList.Add("$Title - $Detail")
            Write-Host ("  [注意] {0}：{1}" -f $Title, $Detail) -ForegroundColor Yellow
            if ($Fix) { $FixTips.Add("[$Title] $Fix") }
        }
        'FAIL' {
            $FailList.Add("$Title - $Detail")
            Write-Host ("  [高危/未配好] {0}：{1}" -f $Title, $Detail) -ForegroundColor Red
            if ($Fix) { $FixTips.Add("[$Title] $Fix") }
        }
    }
}

function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Show-Popup {
    param(
        [string]$Message,
        [string]$Title = 'Claude 代理安全门禁',
        [ValidateSet('Error', 'Warning', 'Question', 'Info')]
        [string]$Kind = 'Error'
    )
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        $buttons = [System.Windows.Forms.MessageBoxButtons]::OK
        $icon = [System.Windows.Forms.MessageBoxIcon]::Information
        switch ($Kind) {
            'Error'    { $icon = [System.Windows.Forms.MessageBoxIcon]::Error }
            'Warning'  { $icon = [System.Windows.Forms.MessageBoxIcon]::Warning }
            'Question' {
                $buttons = [System.Windows.Forms.MessageBoxButtons]::YesNo
                $icon = [System.Windows.Forms.MessageBoxIcon]::Warning
            }
        }
        return [System.Windows.Forms.MessageBox]::Show($Message, $Title, $buttons, $icon)
    } catch {
        return $null
    }
}

function Invoke-CurlSafe {
    param([string[]]$CurlArgs)
    $oldEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & curl.exe @CurlArgs 2>$null
        $code = $LASTEXITCODE
        return @{
            Success  = ($code -eq 0)
            ExitCode = $code
            Output   = ($out -join "`n")
        }
    } catch {
        return @{ Success = $false; ExitCode = -1; Output = '' }
    } finally {
        $ErrorActionPreference = $oldEap
    }
}

function Get-ClashVergeDir {
    $candidates = New-Object System.Collections.Generic.List[string]
    if ($env:APPDATA) {
        $candidates.Add((Join-Path $env:APPDATA 'io.github.clash-verge-rev.clash-verge-rev'))
        $candidates.Add((Join-Path $env:APPDATA 'clash-verge'))
    }
    try {
        $procs = Get-Process -Name 'clash-verge*', 'verge-mihomo*', 'mihomo*' -ErrorAction SilentlyContinue
        foreach ($p in $procs) {
            if ($p.Path) {
                $exeDir = Split-Path -Parent $p.Path
                $candidates.Add((Join-Path $exeDir 'data'))
                $candidates.Add((Join-Path (Split-Path -Parent $exeDir) 'data'))
            }
        }
    } catch {}
    foreach ($d in ($candidates | Select-Object -Unique)) {
        if ($d -and (Test-Path (Join-Path $d 'clash-verge.yaml'))) {
            return $d
        }
    }
    if ($env:APPDATA) {
        return (Join-Path $env:APPDATA 'io.github.clash-verge-rev.clash-verge-rev')
    }
    return ''
}

function Get-ActiveProfileSummary {
    param([string]$CvDir)
    $result = @{
        CurrentUid   = ''
        ProfileName  = '未知订阅'
        ProfileType  = 'unknown'
        SelectedMap  = @{}
        ScriptExists = $false
        ScriptPath   = ''
    }
    if (-not $CvDir) { return $result }

    $scriptPath = Join-Path $CvDir 'profiles\Script.js'
    if (Test-Path $scriptPath) {
        $result.ScriptExists = $true
        $result.ScriptPath = $scriptPath
    }

    $pFile = Join-Path $CvDir 'profiles.yaml'
    if (-not (Test-Path $pFile)) { return $result }

    $raw = Get-Content $pFile -Raw -Encoding UTF8
    $mCur = [regex]::Match($raw, '(?m)^current:\s*(\S+)')
    if (-not $mCur.Success) { return $result }
    $uid = $mCur.Groups[1].Value.Trim("'", '"')
    $result.CurrentUid = $uid

    $blocks = $raw -split '(?m)^-\s+uid:\s*'
    foreach ($blk in $blocks) {
        if ($blk -match ("^" + [regex]::Escape($uid) + "\b")) {
            $mName = [regex]::Match($blk, '(?m)^\s*name:\s*(.+)$')
            $mType = [regex]::Match($blk, '(?m)^\s*type:\s*(\S+)')
            if ($mName.Success) { $result.ProfileName = $mName.Groups[1].Value.Trim().Trim("'", '"') }
            if ($mType.Success) { $result.ProfileType = $mType.Groups[1].Value.Trim() }

            $selMatches = [regex]::Matches($blk, '(?ms)-\s*name:\s*([^\r\n]+)\r?\n\s*now:\s*([^\r\n]+)')
            foreach ($sm in $selMatches) {
                $gName = $sm.Groups[1].Value.Trim().Trim("'", '"')
                $gNow  = $sm.Groups[2].Value.Trim().Trim("'", '"')
                $result.SelectedMap[$gName] = $gNow
            }
            break
        }
    }
    return $result
}

function Invoke-SecurityAudit {
    param([bool]$FastMode = $false)

    Write-Host "=======================================================================" -ForegroundColor Cyan
    Write-Host "  代理全量配置状态体检 & Claude 防封安全门禁 (兼容自建与第三方共享机场)" -ForegroundColor Cyan
    Write-Host "=======================================================================" -ForegroundColor Cyan

    # --- 1. 代理进程、TUN/系统代理开关与当前激活订阅 ---
    Write-Host "`n=== [1/6] 代理运行态与当前激活订阅 ===" -ForegroundColor Cyan
    $coreProcs = @(Get-Process -Name 'verge-mihomo*', 'mihomo*', 'clash*' -ErrorAction SilentlyContinue)
    if ($coreProcs.Count -gt 0) {
        Add-CheckResult -Level PASS -Title '代理内核进程' -Detail ("正在运行 ({0})" -f (($coreProcs | Select-Object -ExpandProperty Name -Unique) -join ', '))
    } else {
        Add-CheckResult -Level FAIL -Title '代理内核进程' -Detail '未检测到 Clash Verge / Mihomo 进程（可能忘记打开代理软件！）' -Fix '请先启动 Clash Verge 并确认节点连接正常。'
    }

    $tunAdapters = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object {
        ($_.Name -match 'Mihomo|Clash|Meta|utun' -or $_.InterfaceDescription -match 'Meta Tunnel|WireGuard|Wintun') -and $_.Status -eq 'Up'
    })
    $tunIsUp = ($tunAdapters.Count -gt 0)

    $regInet = Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction SilentlyContinue
    $sysProxyOn = ($regInet -and $regInet.ProxyEnable -eq 1)
    $sysProxyAddr = if ($sysProxyOn) { [string]$regInet.ProxyServer } else { '未开启' }

    if ($tunIsUp) {
        Add-CheckResult -Level PASS -Title 'TUN 虚拟网卡实时状态' -Detail ("已激活 Up ({0})；系统代理={1}" -f (($tunAdapters | Select-Object -ExpandProperty Name) -join ', '), $(if ($sysProxyOn) { "已开启($sysProxyAddr)" } else { '关闭(由TUN全接管)' }))
    } elseif ($sysProxyOn) {
        Add-CheckResult -Level WARN -Title '代理接管模式' -Detail ("TUN 虚拟网卡未开启，当前仅开启「系统代理」({0})。浏览器可用，但部分终端/桌面软件可能绕过系统代理或发生 DNS 泄露" -f $sysProxyAddr) -Fix '建议在 Clash Verge 主界面打开「虚拟网卡模式 (TUN)」。'
    } else {
        Add-CheckResult -Level FAIL -Title '代理接管模式' -Detail 'TUN 虚拟网卡与 Windows 系统代理均处于【关闭】状态（当前处于纯裸连状态！）' -Fix '请在 Clash Verge 主界面开启「虚拟网卡模式」（或开启系统代理）。'
    }

    $cvDir = Get-ClashVergeDir
    $profileInfo = Get-ActiveProfileSummary -CvDir $cvDir
    Write-Host ("  [信息] 当前激活订阅：{0} (UID={1}, 类型={2})" -f $profileInfo.ProfileName, $(if ($profileInfo.CurrentUid) { $profileInfo.CurrentUid } else { '未知' }), $profileInfo.ProfileType) -ForegroundColor Gray

    # --- 2. 当前合成配置完整性与策略组防呆 ---
    Write-Host "`n=== [2/6] 当前生效 Clash 配置与 AI 选路检查 ===" -ForegroundColor Cyan
    $cfgPath = if ($cvDir) { Join-Path $cvDir 'clash-verge.yaml' } else { '' }
    $strictVal = 'unknown'
    $hasExcludeCorp = $false

    if ($cfgPath -and (Test-Path $cfgPath)) {
        $raw = Get-Content $cfgPath -Raw -Encoding UTF8

        $modeMatch = [regex]::Match($raw, '(?m)^mode:\s*(\S+)')
        $runMode = if ($modeMatch.Success) { $modeMatch.Groups[1].Value.Trim().ToLower() } else { 'rule' }
        if ($runMode -eq 'direct') {
            Add-CheckResult -Level FAIL -Title 'Clash 运行模式' -Detail '当前被切到了【direct 全局直连】模式，所有代理分流全部失效！' -Fix '请在 Clash Verge 顶部将模式切回「规则 (Rule)」。'
        } else {
            Add-CheckResult -Level PASS -Title 'Clash 运行模式' -Detail ("{0} 模式" -f $runMode)
        }

        $ipv6Off = ($raw -match '(?m)^ipv6:\s*false\b')
        if ($ipv6Off) {
            Add-CheckResult -Level PASS -Title 'IPv6 防旁路泄露' -Detail '已关闭 (ipv6: false)'
        } else {
            Add-CheckResult -Level WARN -Title 'IPv6 防旁路泄露' -Detail '当前配置未关闭 IPv6，双栈网络下可能经本地 IPv6 旁路直连泄露' -Fix '建议启用全局扩展脚本将 config.ipv6 设为 false。'
        }

        $hasRespect = ($raw -match '(?m)^\s*respect-rules:\s*true\b')
        if ($hasRespect) {
            Add-CheckResult -Level PASS -Title 'DNS 遵循代理规则 (respect-rules)' -Detail '已开启（海外未知域名通过代理节点查询 DNS）'
        } else {
            Add-CheckResult -Level FAIL -Title 'DNS 遵循代理规则 (respect-rules)' -Detail '未开启！（切换到第三方机场订阅时常见：未命中规则的海外域名会在末尾 GEOIP,CN 触发本地国内 DNS 泄露）' -Fix '请在 Clash Verge「订阅 -> 全局扩展脚本」启用本项目的纯规则防泄露叠加脚本。'
        }

        $hasForeignDoh = ($raw -match '1\.1\.1\.1|8\.8\.8\.8|cloudflare-dns\.com|dns\.google')
        if ($hasForeignDoh) {
            Add-CheckResult -Level PASS -Title '默认海外加密 DNS' -Detail '已配置海外 DoH (Cloudflare / Google)'
        } else {
            Add-CheckResult -Level WARN -Title '默认海外加密 DNS' -Detail '未检测到 1.1.1.1 / 8.8.8.8 海外 DoH，当前订阅可能将默认 nameserver 设为了国内 DNS' -Fix '建议启用全局扩展脚本覆写防 DNS 泄露策略。'
        }

        $hasCnFilter = ($raw -match 'geosite:cn')
        if ($hasCnFilter) {
            Add-CheckResult -Level PASS -Title '国内软件免假 IP 白名单' -Detail '已包含 geosite:cn（微信等国内软件直返真实 IP 不卡顿）'
        } else {
            Add-CheckResult -Level WARN -Title '国内软件免假 IP 白名单' -Detail 'fake-ip-filter 未包含 geosite:cn，关 SMHNR 或开严格路由后微信等国内 App 可能转圈卡顿' -Fix '建议更新订阅或启用本项目最新全局扩展脚本。'
        }

        $hasSniffer = ($raw -match '(?m)^sniffer:\s*(#.*)?$' -and $raw -match '(?ms)^sniffer:.*?^\s+enable:\s*true\b')
        if ($hasSniffer) {
            Add-CheckResult -Level PASS -Title 'Sniffer 域名嗅探' -Detail '已开启（防止应用缓存纯 IP 绕过域名分流）'
        } else {
            Add-CheckResult -Level WARN -Title 'Sniffer 域名嗅探' -Detail '未开启域名嗅探' -Fix '建议在全局扩展脚本中开启 config.sniffer。'
        }

        $hasTcp53 = ($raw -match 'tcp://any:53')
        if ($hasTcp53) {
            Add-CheckResult -Level PASS -Title 'TUN 53 端口 UDP+TCP 双栈劫持' -Detail '已配置 any:53 + tcp://any:53'
        } else {
            Add-CheckResult -Level WARN -Title 'TUN 53 端口 UDP+TCP 双栈劫持' -Detail '未检测到 tcp://any:53（仅劫持 UDP 53 时部分 TCP DNS 请求可能漏出）' -Fix '在 Clash Verge「设置 -> 虚拟网卡模式(齿轮) -> DNS 劫持」填入 any:53,tcp://any:53。'
        }

        $sm = [regex]::Match($raw, '(?m)^\s*strict-route:\s*(true|false)\b')
        if ($sm.Success) { $strictVal = $sm.Groups[1].Value }
        if ($CorpSubnet -and ($raw -match [regex]::Escape($CorpSubnet))) {
            $hasExcludeCorp = $true
        } elseif ($raw -match '10\.0\.0\.0/8') {
            $hasExcludeCorp = $true
        }

        # 检查 claude.ai 分流规则与策略组当前选中节点
        $claudeRule = [regex]::Match($raw, '(?m)^\s*-\s*DOMAIN-SUFFIX,claude\.ai,([^\r\n#]+)')
        if ($claudeRule.Success) {
            $targetGrp = $claudeRule.Groups[1].Value.Trim()
            $selNode = if ($profileInfo.SelectedMap.ContainsKey($targetGrp)) { $profileInfo.SelectedMap[$targetGrp] } else { '默认首项' }
            $bannedNodeRe = '^(DIRECT|REJECT)$|香港|\bHK\b|Hong\s*Kong|澳门|\bMO\b|Macao|中国|\bCN\b|俄罗斯|\bRU\b|剩余流量|套餐到期|官网'
            if ($targetGrp -in @('DIRECT', 'REJECT') -or $selNode -match $bannedNodeRe) {
                Add-CheckResult -Level FAIL -Title 'Claude 策略组选路' -Detail ("claude.ai 指向策略组 [{0}]，当前选中 [{1}]（命中直连/假节点/封号禁区！）" -f $targetGrp, $selNode) -Fix ("请在 Clash Verge 代理页将 [{0}] 组切换到美国/日本/新加坡等合规节点。" -f $targetGrp)
            } else {
                Add-CheckResult -Level PASS -Title 'Claude 策略组选路' -Detail ("claude.ai 锁定策略组 [{0}] -> 当前选择 [{1}]" -f $targetGrp, $selNode)
            }
        } else {
            Add-CheckResult -Level WARN -Title 'Claude 专属分流规则' -Detail '当前生效配置中未发现 DOMAIN-SUFFIX,claude.ai 显式规则（将走默认兜底 MATCH 组，换机场时易串线）' -Fix '强烈建议开启全局扩展脚本以锁死 AI-ISP 专属分组。'
        }
    } else {
        Add-CheckResult -Level FAIL -Title 'Clash Verge 运行配置文件' -Detail '未找到 clash-verge.yaml' -Fix '请确认 Clash Verge 已安装并至少启动过一次。'
    }

    # 比对本机生效 Script.js 与参考母本是否脱节
    if ($ReferenceScriptPath -and (Test-Path $ReferenceScriptPath)) {
        if ($profileInfo.ScriptExists) {
            $refNorm = ((Get-Content $ReferenceScriptPath -Raw -Encoding UTF8) -replace "`r`n", "`n").Trim()
            $curNorm = ((Get-Content $profileInfo.ScriptPath -Raw -Encoding UTF8) -replace "`r`n", "`n").Trim()
            if ($refNorm -eq $curNorm) {
                Add-CheckResult -Level PASS -Title '全局扩展脚本母本同步' -Detail '本机生效 Script.js 与工作区母本 100% 一致'
            } else {
                Add-CheckResult -Level WARN -Title '全局扩展脚本母本同步' -Detail ("本机生效 Script.js 与母本 [{0}] 内容不一致（存在未同步更新）" -f (Split-Path -Leaf $ReferenceScriptPath)) -Fix ("执行 Copy-Item `"{0}`" `"{1}`" -Force 并在 Clash Verge 重载配置。" -f $ReferenceScriptPath, $profileInfo.ScriptPath)
            }
        } else {
            Add-CheckResult -Level WARN -Title '全局扩展脚本母本同步' -Detail '未在 Clash Verge profiles 目录找到 Script.js'
        }
    }

    # --- 3. 网卡拓扑、SMHNR、企业内网 NRPT、浏览器 DoH 与防裸连锁 ---
    Write-Host "`n=== [3/6] 系统防泄露、双网卡内网联动与防裸连保险丝 ===" -ForegroundColor Cyan
    $physNics = @(Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object {
        $_.NetAdapter.Status -eq 'Up' -and $_.IPv4Address -ne $null -and $_.InterfaceAlias -notmatch 'Mihomo|Clash|Meta|Loopback|vEthernet|WSL|VMware|VirtualBox'
    })
    $isDualNic = ($physNics.Count -ge 2) -or ($CorpDomains.Count -gt 0)

    $smhnrVal = $null
    if (Test-Path $SmhnrPolicyPath) {
        $smhnrVal = (Get-ItemProperty -Path $SmhnrPolicyPath -Name $SmhnrPolicyName -ErrorAction SilentlyContinue).$SmhnrPolicyName
    }
    $smhnrClosed = ($smhnrVal -eq 1)

    if ($isDualNic) {
        if ($strictVal -eq 'true') {
            Add-CheckResult -Level WARN -Title '双网卡严格路由冲突' -Detail '检测到多网卡/企业内网环境，但开启了 strict-route: true，可能截断公司内网连接' -Fix '双网卡办公电脑建议在 Clash Verge 虚拟网卡设置中关闭「严格路由」，改用关闭 Windows SMHNR 防漏。'
        } else {
            Add-CheckResult -Level PASS -Title '双网卡严格路由设置' -Detail 'strict-route 已保持关闭（不截断第二网卡内网路由）'
        }

        if ($smhnrClosed) {
            Add-CheckResult -Level PASS -Title 'Windows SMHNR 防并发泄露' -Detail '已关闭 (DisableSmartNameResolution=1)'
        } else {
            Add-CheckResult -Level FAIL -Title 'Windows SMHNR 防并发泄露' -Detail '双网卡且未开严格路由时，SMHNR 处于开启状态会并发向物理网卡国内 DNS 群发查询导致泄露！' -Fix '请以管理员运行本脚本所在目录的 win_dns_leak_guard.ps1 -DisableSMHNR。'
        }

        if ($CorpSubnet) {
            if ($hasExcludeCorp) {
                Add-CheckResult -Level PASS -Title 'TUN 内网网段排除' -Detail ("已排除内网网段 {0}" -f $CorpSubnet)
            } else {
                Add-CheckResult -Level WARN -Title 'TUN 内网网段排除' -Detail ("未在 TUN route-exclude-address 检测到 {0}" -f $CorpSubnet) -Fix ("在 Clash Verge 虚拟网卡设置「排除自定义网段」填入 {0}。" -f $CorpSubnet)
            }
        }
    } else {
        if ($strictVal -eq 'true' -or $smhnrClosed) {
            Add-CheckResult -Level PASS -Title '单网卡系统防 DNS 旁路' -Detail ("strict-route={0}, SMHNR关闭={1}" -f $strictVal, $smhnrClosed)
        } else {
            Add-CheckResult -Level WARN -Title '单网卡系统防 DNS 旁路' -Detail '未开启 TUN 严格路由且未关闭 Windows SMHNR，可能向路由器/运营商 DNS 并发漏包' -Fix '单网卡用户建议在 Clash Verge 虚拟网卡设置中开启「严格路由 (Strict Route)」。'
        }
    }

    $nrptRules = @(Get-DnsClientNrptRule -ErrorAction SilentlyContinue)
    if ($CorpDomains.Count -gt 0) {
        $allNrptNs = @($nrptRules | ForEach-Object { $_.Namespace })
        $missingCorpNrpt = New-Object System.Collections.Generic.List[string]
        foreach ($cd in $CorpDomains) {
            $cleanCd = $cd.TrimStart('+').TrimStart('.')
            $matched = $allNrptNs | Where-Object { $_.TrimStart('.') -ieq $cleanCd }
            if (-not $matched) { $missingCorpNrpt.Add($cleanCd) }
        }
        if ($missingCorpNrpt.Count -eq 0) {
            Add-CheckResult -Level PASS -Title '企业内网系统级 NRPT 规则' -Detail ("全部 {0} 个企业域名均已配置系统 NRPT 兜底" -f $CorpDomains.Count)
        } else {
            $missStr = ($missingCorpNrpt -join ', ')
            $dnsArg = if ($CorpDnsServers.Count -gt 0) { '@("' + ($CorpDnsServers -join '","') + '")' } else { '@("<内网DNS1>","<内网DNS2>")' }
            Add-CheckResult -Level WARN -Title '企业内网系统级 NRPT 漏配' -Detail ("以下企业域名尚未配置 Windows NRPT（关闭 TUN 时可能无法解析内网地址）：{0}" -f $missStr) -Fix ("管理员 PowerShell 执行 Add-DnsClientNrptRule -Namespace `".{0}`" -NameServers {1}" -f $missingCorpNrpt[0], $dnsArg)
        }
    }

    $ksRules = @($nrptRules | Where-Object { $_.Comment -eq $KillSwitchComment })
    if ($ksRules.Count -gt 0) {
        Add-CheckResult -Level PASS -Title '系统级 Claude 防裸连保险丝' -Detail '已启用（忘开代理/出差港澳连 Wi-Fi 时系统底层自动阻断 Claude 裸连）'
    } else {
        Write-Host "  [可选] 系统级 Claude 防裸连保险丝：未启用（如需防忘开代理直连，可管理员运行 -EnableKillSwitch 开启）" -ForegroundColor DarkGray
    }

    # 检查 Chrome / Edge 内置安全 DNS (DoH)
    foreach ($b in @(
        @{ Name = 'Chrome'; Path = "$env:LOCALAPPDATA\Google\Chrome\User Data\Local State" },
        @{ Name = 'Edge';   Path = "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Local State" }
    )) {
        if ($b.Path -and (Test-Path $b.Path)) {
            try {
                $bJson = Get-Content $b.Path -Raw -Encoding UTF8 | ConvertFrom-Json
                $dohMode = if ($bJson.dns_over_https -and $bJson.dns_over_https.mode) { [string]$bJson.dns_over_https.mode } else { 'default' }
                if ($dohMode -eq 'off') {
                    Add-CheckResult -Level PASS -Title ("$($b.Name) 浏览器安全 DNS") -Detail '已关闭 (mode=off，不绕过 Clash DNS 分流)'
                } elseif ($dohMode -eq 'secure') {
                    Add-CheckResult -Level WARN -Title ("$($b.Name) 浏览器安全 DNS") -Detail '强制开启了浏览器独立安全 DNS (mode=secure)，可能绕过本地 Fake-IP 与防裸连规则' -Fix ("建议在 $($b.Name) 设置 -> 隐私和安全 -> 安全 -> 关闭「使用安全 DNS」。")
                }
            } catch {}
        }
    }

    # --- 4. 域名解析分流验证 ---
    Write-Host "`n=== [4/6] 国内软件 vs Claude 域名解析实测 ===" -ForegroundColor Cyan
    $wxRes = Resolve-DnsName 'short.weixin.qq.com' -Type A -DnsOnly -ErrorAction SilentlyContinue | Where-Object { $_.QueryType -eq 'A' } | Select-Object -First 1
    $wxIp = if ($wxRes) { $wxRes.IPAddress } else { '' }
    if ($wxIp -and ($wxIp -notmatch '^198\.18\.')) {
        Add-CheckResult -Level PASS -Title '国内微信域名解析' -Detail ("short.weixin.qq.com -> {0} (真实国内 IP)" -f $wxIp)
    } elseif ($wxIp -match '^198\.18\.') {
        Add-CheckResult -Level WARN -Title '国内微信域名解析' -Detail ("short.weixin.qq.com 返回了假 IP ({0})，可能导致国内软件发消息转圈" -f $wxIp) -Fix '请确认 fake-ip-filter 包含 geosite:cn 并执行 ipconfig /flushdns。'
    } else {
        Add-CheckResult -Level WARN -Title '国内微信域名解析' -Detail '解析超时或无响应'
    }

    foreach ($aiDom in @('claude.ai', 'api.anthropic.com')) {
        $aiRes = Resolve-DnsName $aiDom -Type A -DnsOnly -ErrorAction SilentlyContinue | Where-Object { $_.QueryType -eq 'A' } | Select-Object -First 1
        $aiIp = if ($aiRes) { $aiRes.IPAddress } else { '' }
        if ($tunIsUp) {
            if ($aiIp -match '^198\.18\.') {
                Add-CheckResult -Level PASS -Title ("$aiDom Fake-IP 接管") -Detail ("$aiDom -> $aiIp (已被 TUN Fake-IP 安全接管)")
            } else {
                Add-CheckResult -Level FAIL -Title ("$aiDom Fake-IP 接管") -Detail ("TUN 开启下未返回 198.18.x.x 假 IP（当前返回：{0}），存在直连或 DNS 旁路风险！" -f $(if ($aiIp) { $aiIp } else { '解析失败' })) -Fix '请执行 ipconfig /flushdns 或重启 Clash Verge TUN 模式。'
            }
        } else {
            Write-Host ("  [信息] {0} 当前系统解析结果：{1}（未开 TUN 模式下由系统代理远端解析）" -f $aiDom, $(if ($aiIp) { $aiIp } else { '已阻断/未解析' })) -ForegroundColor Gray
        }
    }

    # --- 5. Claude 真实出口地区禁区拦截与共享机场识别 ---
    Write-Host "`n=== [5/6] Claude 真实出口 IP、地区合规与共享节点识别 ===" -ForegroundColor Cyan
    $curlProxyArgs = @('-s', '--connect-timeout', '5', '--max-time', '8', 'https://claude.ai/cdn-cgi/trace')
    if ((-not $tunIsUp) -and $sysProxyOn -and $sysProxyAddr) {
        $px = if ($sysProxyAddr -match '://') { $sysProxyAddr } else { "http://$sysProxyAddr" }
        $curlProxyArgs = @('-s', '-x', $px, '--connect-timeout', '5', '--max-time', '8', 'https://claude.ai/cdn-cgi/trace')
    }

    $exitInfo = @{
        Connected   = $false
        Ip          = ''
        Loc         = ''
        Colo        = ''
        Org         = ''
        IsPreferred = $true
        IsBanned    = $false
    }

    $traceRes = Invoke-CurlSafe -CurlArgs $curlProxyArgs
    if ($traceRes.Success -and $traceRes.Output -match 'ip=') {
        $tLines = $traceRes.Output -split "`r?`n"
        $exitInfo.Connected = $true
        $exitInfo.Ip   = (($tLines | Where-Object { $_ -match '^ip=' }   | Select-Object -First 1) -replace '^ip=', '').Trim()
        $exitInfo.Loc  = (($tLines | Where-Object { $_ -match '^loc=' }  | Select-Object -First 1) -replace '^loc=', '').Trim().ToUpper()
        $exitInfo.Colo = (($tLines | Where-Object { $_ -match '^colo=' } | Select-Object -First 1) -replace '^colo=', '').Trim()

        # 查询 ASN / 运营商归属（辅助识别机房/机场节点）
        $infoArgs = @('-s', '--connect-timeout', '3', '--max-time', '4', "https://ipinfo.io/$($exitInfo.Ip)/json")
        if ((-not $tunIsUp) -and $sysProxyOn -and $sysProxyAddr) {
            $px = if ($sysProxyAddr -match '://') { $sysProxyAddr } else { "http://$sysProxyAddr" }
            $infoArgs = @('-s', '-x', $px, '--connect-timeout', '3', '--max-time', '4', "https://ipinfo.io/$($exitInfo.Ip)/json")
        }
        $infoRes = Invoke-CurlSafe -CurlArgs $infoArgs
        if ($infoRes.Success -and $infoRes.Output) {
            try {
                $infoJson = $infoRes.Output | ConvertFrom-Json
                if ($infoJson.org) { $exitInfo.Org = [string]$infoJson.org }
            } catch {}
        }

        if ($exitInfo.Loc -in $BannedCountries) {
            $exitInfo.IsBanned = $true
            Add-CheckResult -Level FAIL -Title 'Claude 实际出口地区' -Detail ("当前出口 {0} 位于高危禁区 [{1}] ({2})！登录 Claude 极易触发秒封！" -f $exitInfo.Ip, $exitInfo.Loc, $exitInfo.Org) -Fix '严禁使用香港(HK)/澳门(MO)/大陆(CN)/俄罗斯(RU)节点访问 Claude，请立即切换到美/日/新等支持地区节点！'
        } elseif ($PreferredIps.Count -gt 0) {
            if ($exitInfo.Ip -in $PreferredIps) {
                $exitInfo.IsPreferred = $true
                Add-CheckResult -Level PASS -Title 'Claude 实际出口校验' -Detail ("已锁定主力独享出口 {0} | 地区={1} | Cloudflare={2} | {3}" -f $exitInfo.Ip, $exitInfo.Loc, $exitInfo.Colo, $exitInfo.Org)
            } else {
                $exitInfo.IsPreferred = $false
                Add-CheckResult -Level WARN -Title 'Claude 出口节点变动（共享机场/非主力节点）' -Detail ("当前出口为 {0} (地区={1}, {2})，不在你设定的主力独享 IP 清单中（当前订阅：{3}）" -f $exitInfo.Ip, $exitInfo.Loc, $(if ($exitInfo.Org) { $exitInfo.Org } else { "Colo=$($exitInfo.Colo)" }), $profileInfo.ProfileName) -Fix '若刚捣鼓过第三方机场忘记切回，请在 Clash Verge「订阅」切回主力节点；若确需临时使用该机场节点，请确保固定同一地区不要频繁跳 IP。'
            }
        } else {
            Add-CheckResult -Level PASS -Title 'Claude 实际出口地区合规' -Detail ("出口 IP={0} | 地区={1} (合规支持区) | Cloudflare={2} | {3}" -f $exitInfo.Ip, $exitInfo.Loc, $exitInfo.Colo, $exitInfo.Org)
        }
    } else {
        Add-CheckResult -Level FAIL -Title 'Claude 连通性探测' -Detail ("无法连接 claude.ai (curl 退出码={0}，可能忘记开代理或当前节点已断流)" -f $traceRes.ExitCode) -Fix '请检查 Clash Verge 是否已启动、当前选中节点是否有延迟回显。'
    }

    # --- 6. bash.ws 真实 DNS 泄露检测（快速预检模式跳过） ---
    if ($FastMode) {
        Write-Host "`n=== [6/6] 权威 DNS 泄露实测 (快速预检模式已跳过，全量检查请运行 -Check) ===" -ForegroundColor DarkGray
    } else {
        Write-Host "`n=== [6/6] 权威 DNS 泄露实测 (bash.ws) ===" -ForegroundColor Cyan
        $testId = Get-Random -Minimum 1000000 -Maximum 9999999
        for ($i = 1; $i -le 6; $i++) {
            Write-Host -NoNewline "`r  正在发送随机海外域名探测包 ($i/6)..."
            $null = Invoke-CurlSafe -CurlArgs @('-s', '-o', 'NUL', '--connect-timeout', '2', '--max-time', '3', "http://${i}.${testId}.bash.ws/")
        }
        Write-Host "`r  正在拉取 bash.ws 权威解析器报告...          "
        $repRes = Invoke-CurlSafe -CurlArgs @('-s', '--max-time', '10', "https://bash.ws/dnsleak/test/${testId}?json")
        if ($repRes.Success -and (-not [string]::IsNullOrWhiteSpace($repRes.Output))) {
            try {
                $items = $repRes.Output | ConvertFrom-Json
                $dnsItems = @($items | Where-Object { $_.type -eq 'dns' })
                $cnLeaks = @($dnsItems | Where-Object { $_.country -in @('cn', 'hk', 'mo') })
                if ($dnsItems.Count -eq 0) {
                    Add-CheckResult -Level WARN -Title 'bash.ws DNS 泄露检测' -Detail '未采集到解析器记录（接口波动），可稍后重跑核验'
                } elseif ($cnLeaks.Count -gt 0) {
                    Add-CheckResult -Level FAIL -Title 'bash.ws DNS 泄露检测' -Detail ("检测到 {0} 个中国大陆/港澳 DNS 解析器泄露！" -f $cnLeaks.Count) -Fix '① 确认已启用本项目防泄露全局扩展脚本并重启 Clash Verge；② 单网卡开严格路由，双网卡运行 -DisableSMHNR。'
                } else {
                    $countries = (($dnsItems | Select-Object -ExpandProperty country_name -Unique) -join ', ')
                    Add-CheckResult -Level PASS -Title 'bash.ws DNS 泄露检测' -Detail ("零国内 DNS 泄露（共 {0} 个海外解析器：{1}）" -f $dnsItems.Count, $countries)
                }
            } catch {
                Add-CheckResult -Level WARN -Title 'bash.ws DNS 泄露检测' -Detail '返回格式非有效 JSON（第三方检测站繁忙），请稍后重试'
            }
        } else {
            Add-CheckResult -Level WARN -Title 'bash.ws DNS 泄露检测' -Detail '连接 bash.ws 超时（不影响代理正常使用，可稍后重测）'
        }
    }

    # --- 汇总成绩单 ---
    Write-Host "`n=======================================================================" -ForegroundColor Cyan
    $summaryColor = if ($FailList.Count -gt 0) { 'Red' } elseif ($WarnList.Count -gt 0) { 'Yellow' } else { 'Green' }
    Write-Host ("  体检汇总：{0} 项正常  |  {1} 项注意  |  {2} 项高危/未配好" -f $PassList.Count, $WarnList.Count, $FailList.Count) -ForegroundColor $summaryColor
    Write-Host "=======================================================================" -ForegroundColor Cyan

    if ($FixTips.Count -gt 0) {
        Write-Host "`n>>> 建议优化 / 修复清单：" -ForegroundColor Yellow
        $idx = 1
        foreach ($tip in $FixTips) {
            Write-Host ("  {0}. {1}" -f $idx, $tip) -ForegroundColor White
            $idx++
        }
    }

    return @{
        FailCount   = $FailList.Count
        WarnCount   = $WarnList.Count
        ExitInfo    = $exitInfo
        ProfileName = $profileInfo.ProfileName
    }
}

$FinalExitCode = 0

try {
    if ($EnableKillSwitch) {
        if (-not (Test-IsAdmin)) {
            Write-Host "[错误] 启用系统级防裸连保险丝需要管理员权限，请右键以「管理员身份运行」PowerShell。" -ForegroundColor Red
            $FinalExitCode = 1
        } else {
            $existing = @(Get-DnsClientNrptRule -ErrorAction SilentlyContinue | Where-Object { $_.Comment -eq $KillSwitchComment })
            foreach ($r in $existing) {
                Remove-DnsClientNrptRule -Name $r.Name -Force -ErrorAction SilentlyContinue
            }
            Add-DnsClientNrptRule -Namespace $KillSwitchNamespaces -NameServers '198.18.0.2' -Comment $KillSwitchComment -ErrorAction Stop
            Clear-DnsClientCache -ErrorAction SilentlyContinue
            Write-Host "[成功] 已启用系统级 Claude 防裸连物理保险丝（NRPT -> 198.18.0.2 Mihomo TUN DNS）！" -ForegroundColor Green
            Write-Host "       - 开启 Clash TUN（无论用自建节点还是任意第三方机场）：100% 正常无感通行；" -ForegroundColor Cyan
            Write-Host "       - 忘开代理裸连（哪怕出差香港/海外连酒店 Wi-Fi 直接点书签）：系统底层自动阻断 Claude 解析，绝不裸连泄露 IP；" -ForegroundColor Cyan
            Write-Host "       - 如需卸载恢复默认，管理员运行 -DisableKillSwitch 即可。" -ForegroundColor Gray
        }
    }
    elseif ($DisableKillSwitch) {
        if (-not (Test-IsAdmin)) {
            Write-Host "[错误] 移除系统级防裸连保险丝需要管理员权限，请右键以「管理员身份运行」PowerShell。" -ForegroundColor Red
            $FinalExitCode = 1
        } else {
            $existing = @(Get-DnsClientNrptRule -ErrorAction SilentlyContinue | Where-Object { $_.Comment -eq $KillSwitchComment })
            foreach ($r in $existing) {
                Remove-DnsClientNrptRule -Name $r.Name -Force -ErrorAction Stop
            }
            Clear-DnsClientCache -ErrorAction SilentlyContinue
            Write-Host ("[成功] 已无损移除系统级 Claude 防裸连保险丝（共清理 {0} 条规则，不影响公司内网 NRPT）。" -f $existing.Count) -ForegroundColor Green
        }
    }
    elseif ($CreateDesktopShortcut) {
        $desktop = [Environment]::GetFolderPath('Desktop')
        $wsh = New-Object -ComObject WScript.Shell
        $selfPath = $MyInvocation.MyCommand.Path

        $lnkLaunch = $wsh.CreateShortcut((Join-Path $desktop '安全启动 Claude.lnk'))
        $lnkLaunch.TargetPath = 'powershell.exe'
        $extraPref = if ($PreferredIps.Count -gt 0) { ' -PreferredIps "' + ($PreferredIps -join ',') + '"' } else { '' }
        $extraShared = if ($AllowSharedAirport) { ' -AllowSharedAirport' } else { '' }
        $lnkLaunch.Arguments = "-ExecutionPolicy Bypass -File `"$selfPath`" -LaunchClaude -NoPause$extraPref$extraShared"
        $lnkLaunch.WorkingDirectory = (Split-Path -Parent $selfPath)
        $lnkLaunch.Description = '2秒预检代理进程、TUN、防泄露配置与出口地区安全后再启动 Claude'
        $lnkLaunch.Save()

        $lnkAudit = $wsh.CreateShortcut((Join-Path $desktop '代理全量配置体检.lnk'))
        $lnkAudit.TargetPath = 'powershell.exe'
        $lnkAudit.Arguments = "-ExecutionPolicy Bypass -File `"$selfPath`" -Check$extraPref"
        $lnkAudit.WorkingDirectory = (Split-Path -Parent $selfPath)
        $lnkAudit.Description = '一键全面检查当前代理、DNS 防泄露、双网卡内网与 Claude 出口状态'
        $lnkAudit.Save()

        Write-Host "[成功] 已在桌面生成「安全启动 Claude」与「代理全量配置体检」两个快捷方式！" -ForegroundColor Green
    }
    elseif ($LaunchClaude) {
        $audit = Invoke-SecurityAudit -FastMode $true

        if ($audit.FailCount -gt 0) {
            [Console]::Beep(500, 350)
            $msg = "检测到 $($audit.FailCount) 项高危问题，已为您拦截启动 Claude 以防账号风控：`n`n- " + ($FailList -join "`n- ") + "`n`n请先开启/修复 Clash Verge 配置后再重新打开！"
            Write-Host "`n[已拦截] 存在高危风险，已阻止启动 Claude！" -ForegroundColor Red
            if (-not $DryRun) {
                $null = Show-Popup -Message $msg -Title 'Claude 安全门禁：已拦截启动' -Kind Error
            }
            $FinalExitCode = 2
        }
        elseif ((-not $audit.ExitInfo.IsPreferred) -and (-not $AllowSharedAirport)) {
            $msg = "当前代理已连通且地区合规 ($($audit.ExitInfo.Loc))，但检测到您正在使用【非主力节点 / 第三方共享机场】：`n`n" +
                   "  当前订阅：$($audit.ProfileName)`n" +
                   "  当前出口：$($audit.ExitInfo.Ip) ($($audit.ExitInfo.Loc) / $($audit.ExitInfo.Org))`n`n" +
                   "如果您刚才在捣鼓机场配置忘记切回自建独享节点，请点【否】取消并切回；`n" +
                   "如果您确认本次就是要使用该共享节点访问 Claude，请点【是】继续打开。"
            if ($DryRun) {
                Write-Host "`n[DryRun] 检测到非主力共享节点，正常运行时将弹窗请用户确认是否放行。" -ForegroundColor Yellow
                $FinalExitCode = 0
            } else {
                $ans = Show-Popup -Message $msg -Title 'Claude 节点变动提醒（共享机场确认）' -Kind Question
                if ($ans -eq [System.Windows.Forms.DialogResult]::Yes) {
                    Write-Host "`n[已确认放行] 正在打开 Claude: $LaunchTarget" -ForegroundColor Green
                    Start-Process $LaunchTarget
                    $FinalExitCode = 0
                } else {
                    Write-Host "`n[已取消] 您已取消启动，请在 Clash Verge 切回主力订阅后再试。" -ForegroundColor Yellow
                    $FinalExitCode = 3
                }
            }
        }
        else {
            if ($DryRun) {
                Write-Host "`n[DryRun 通过] 预检全部合规，正常运行时将自动打开: $LaunchTarget" -ForegroundColor Green
            } else {
                Write-Host "`n[安全门禁通过] 正在为您打开 Claude: $LaunchTarget" -ForegroundColor Green
                Start-Process $LaunchTarget
            }
            $FinalExitCode = 0
        }
    }
    else {
        $audit = Invoke-SecurityAudit -FastMode ([bool]$Quick)
        if ($audit.FailCount -gt 0) {
            $FinalExitCode = 2
        } elseif ($audit.WarnCount -gt 0) {
            $FinalExitCode = 0
        }
    }
} catch {
    Write-Host "`n[异常] 脚本执行遇到意外错误：$($_.Exception.Message)" -ForegroundColor Red
    $FinalExitCode = 1
} finally {
    if ((-not $NoPause) -and (-not $LaunchClaude)) {
        Write-Host ""
        try {
            if ([Environment]::UserInteractive -and (-not [Console]::IsInputRedirected)) {
                $null = Read-Host "检查/操作已完成，按回车键关闭窗口"
            }
        } catch {}
    }
}

exit $FinalExitCode
