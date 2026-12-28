<#
.SYNOPSIS
    vps-sui-deploy-kit Windows 一键 DNS 防泄露体检与双网卡 SMHNR 开关工具（简体中文版）

.DESCRIPTION
    支持三种运行模式：
      -Check         （默认，只读）依次体检：
                       1. Windows SMHNR（智能多宿主名称解析）状态与各网卡 DNS
                       2. Clash Verge 当前运行配置（respect-rules / sniffer / strict-route / tcp://any:53）
                       3. 国内软件与 AI 域名解析验证（微信等国内域名应返真实 IP，Claude 应返 198.18.x.x）
                       4. Claude 实际出口 IP 与地区
                       5. bash.ws 真实 DNS 泄露检测
      -DisableSMHNR  （需管理员权限）关闭 Windows SMHNR，适合双网卡办公电脑（不可开严格路由）
      -RestoreSMHNR  （需管理员权限）恢复 Windows 默认 SMHNR 行为
      -NoPause       执行结束后不等待按回车（适合命令行/自动化调用；右键运行默认自动暂停防闪退）

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\scripts\win_dns_leak_guard.ps1 -Check
    powershell -ExecutionPolicy Bypass -File .\scripts\win_dns_leak_guard.ps1 -DisableSMHNR
#>
[CmdletBinding(DefaultParameterSetName = 'Check')]
param(
    [Parameter(ParameterSetName = 'Check')]
    [switch]$Check,

    [Parameter(ParameterSetName = 'Disable')]
    [switch]$DisableSMHNR,

    [Parameter(ParameterSetName = 'Restore')]
    [switch]$RestoreSMHNR,

    [switch]$NoPause
)

$ErrorActionPreference = 'Continue'
$PolicyPath = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'
$PolicyName = 'DisableSmartNameResolution'
$ExitCode = 0

try {
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
} catch {}

function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Invoke-CurlSafe {
    param(
        [string[]]$CurlArgs
    )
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
        return @{
            Success  = $false
            ExitCode = -1
            Output   = ''
            Error    = $_.Exception.Message
        }
    } finally {
        $ErrorActionPreference = $oldEap
    }
}

function Find-ClashVergeConfig {
    $candidates = New-Object System.Collections.Generic.List[string]
    if ($env:APPDATA) {
        $candidates.Add((Join-Path $env:APPDATA 'io.github.clash-verge-rev.clash-verge-rev\clash-verge.yaml'))
        $candidates.Add((Join-Path $env:APPDATA 'clash-verge\clash-verge.yaml'))
    }
    try {
        $procs = Get-Process -Name 'clash-verge*', 'verge-mihomo*', 'mihomo*' -ErrorAction SilentlyContinue
        foreach ($p in $procs) {
            if ($p.Path) {
                $exeDir = Split-Path -Parent $p.Path
                $candidates.Add((Join-Path $exeDir 'data\clash-verge.yaml'))
                $candidates.Add((Join-Path (Split-Path -Parent $exeDir) 'data\clash-verge.yaml'))
            }
        }
    } catch {}

    foreach ($c in ($candidates | Select-Object -Unique)) {
        if ($c -and (Test-Path $c)) {
            return $c
        }
    }
    return (Join-Path $env:APPDATA 'io.github.clash-verge-rev.clash-verge-rev\clash-verge.yaml')
}

try {
    if ($DisableSMHNR) {
        if (-not (Test-IsAdmin)) {
            Write-Host "[错误] 关闭 Windows SMHNR 需要管理员权限，请右键以「管理员身份运行」PowerShell 后重试。" -ForegroundColor Red
            $ExitCode = 1
        } else {
            New-Item -Path $PolicyPath -Force -ErrorAction Stop | Out-Null
            Set-ItemProperty -Path $PolicyPath -Name $PolicyName -Type DWord -Value 1 -ErrorAction Stop
            ipconfig /flushdns | Out-Null
            Write-Host "[成功] 已关闭 Windows SMHNR（$PolicyPath\$PolicyName = 1）并刷新系统 DNS 缓存。" -ForegroundColor Green
            Write-Host "[提示] 接下来可运行 -Check 参数一键复测，确认无国内 DNS 泄露。" -ForegroundColor Cyan
            $ExitCode = 0
        }
    }
    elseif ($RestoreSMHNR) {
        if (-not (Test-IsAdmin)) {
            Write-Host "[错误] 恢复 Windows SMHNR 需要管理员权限，请右键以「管理员身份运行」PowerShell 后重试。" -ForegroundColor Red
            $ExitCode = 1
        } else {
            if (Test-Path $PolicyPath) {
                Remove-ItemProperty -Path $PolicyPath -Name $PolicyName -ErrorAction SilentlyContinue
            }
            ipconfig /flushdns | Out-Null
            Write-Host "[成功] 已恢复 Windows SMHNR 为系统默认设置并刷新 DNS 缓存。" -ForegroundColor Green
            $ExitCode = 0
        }
    }
    else {
        Write-Host "=================================================================" -ForegroundColor Cyan
        Write-Host "  VPS 代理防 DNS 泄露一键体检工具 (vps-sui-deploy-kit)" -ForegroundColor Cyan
        Write-Host "=================================================================" -ForegroundColor Cyan

        Write-Host ""
        Write-Host "=== 1. Windows SMHNR 与当前网卡 DNS ===" -ForegroundColor Cyan
        $smhnrVal = $null
        if (Test-Path $PolicyPath) {
            $smhnrVal = (Get-ItemProperty -Path $PolicyPath -Name $PolicyName -ErrorAction SilentlyContinue).$PolicyName
        }
        if ($smhnrVal -eq 1) {
            Write-Host "SMHNR（智能多宿主名称解析）：已关闭 (DisableSmartNameResolution=1) [双网卡推荐状态]" -ForegroundColor Green
        } else {
            Write-Host "SMHNR（智能多宿主名称解析）：系统默认/开启（单网卡开严格路由可忽略；双网卡建议执行 -DisableSMHNR）" -ForegroundColor Yellow
        }

        try {
            Get-DnsClientServerAddress -AddressFamily IPv4 -ErrorAction Stop |
                Where-Object { $_.ServerAddresses.Count -gt 0 } |
                Select-Object @{ Name = '网卡名称'; Expression = { $_.InterfaceAlias } },
                              @{ Name = 'DNS服务器'; Expression = { $_.ServerAddresses -join ', ' } } |
                Format-Table -AutoSize
        } catch {
            Write-Host "[提示] 读取网卡 DNS 列表失败：$($_.Exception.Message)" -ForegroundColor Yellow
        }

        Write-Host "=== 2. Clash Verge 当前生效配置快照 ===" -ForegroundColor Cyan
        $cfgPath = Find-ClashVergeConfig
        if (Test-Path $cfgPath) {
            $raw = Get-Content $cfgPath -Raw -Encoding UTF8
            $hasRespect = $raw -match '(?m)^\s*respect-rules:\s*true\b'
            $hasSniffer = $raw -match '(?m)^sniffer:\s*(#.*)?$'
            $hasCnFilter = $raw -match 'geosite:cn'
            $strictMatch = [regex]::Match($raw, '(?m)^\s*strict-route:\s*(true|false)\b')
            $strictVal = if ($strictMatch.Success) { $strictMatch.Groups[1].Value } else { '未检测到' }
            $hasTcp53 = $raw -match 'tcp://any:53'

            Write-Host ("配置文件路径：      " + $cfgPath)
            Write-Host ("respect-rules 分流：" + $(if ($hasRespect) { "已开启 [正常]" } else { "未开启 [请刷新订阅或重启 Clash Verge]" })) -ForegroundColor $(if ($hasRespect) { 'Green' } else { 'Red' })
            Write-Host ("sniffer 域名嗅探：  " + $(if ($hasSniffer) { "已开启 [正常]" } else { "未开启 [请刷新订阅或重启 Clash Verge]" })) -ForegroundColor $(if ($hasSniffer) { 'Green' } else { 'Yellow' })
            Write-Host ("国内免假IP白名单：  " + $(if ($hasCnFilter) { "已包含 geosite:cn [国内软件不卡顿]" } else { "未包含 geosite:cn" })) -ForegroundColor $(if ($hasCnFilter) { 'Green' } else { 'Yellow' })
            Write-Host ("strict-route 严格路由：" + $strictVal + "（单网卡建议 true，双网卡公司内网建议 false）")
            Write-Host ("tcp://any:53 劫持： " + $(if ($hasTcp53) { "已配置 [正常]" } else { "未配置 [建议在 TUN 设置填入 any:53,tcp://any:53]" })) -ForegroundColor $(if ($hasTcp53) { 'Green' } else { 'Yellow' })
        } else {
            Write-Host "[提示] 未在默认目录找到 Clash Verge 运行配置：$cfgPath" -ForegroundColor Yellow
        }

        Write-Host ""
        Write-Host "=== 3. 国内软件 vs AI 域名解析分流验证 ===" -ForegroundColor Cyan
        $dnsChecks = @(
            @{ Domain = 'short.weixin.qq.com'; Expect = 'RealIP'; Label = '微信（应返回真实国内 IP）' },
            @{ Domain = 'claude.ai';           Expect = 'FakeIP'; Label = 'Claude（应返回 198.18.x.x 假 IP）' },
            @{ Domain = 'api.anthropic.com';   Expect = 'FakeIP'; Label = 'Claude API（应返回 198.18.x.x 假 IP）' }
        )
        foreach ($item in $dnsChecks) {
            $res = Resolve-DnsName $item.Domain -Type A -DnsOnly -ErrorAction SilentlyContinue |
                Where-Object { $_.QueryType -eq 'A' } |
                Select-Object -First 1
            $ip = if ($res) { $res.IPAddress } else { '解析失败' }
            $isFake = ($ip -match '^198\.18\.')
            $ok = if ($item.Expect -eq 'FakeIP') { $isFake } else { (-not $isFake) -and ($ip -ne '解析失败') }
            $tag = if ($ok) { '[正常]' } else { '[需检查]' }
            Write-Host ("{0,-22} -> {1,-16} {2} {3}" -f $item.Domain, $ip, $tag, $item.Label) -ForegroundColor $(if ($ok) { 'Green' } else { 'Yellow' })
        }

        Write-Host ""
        Write-Host "=== 4. Claude 实际出口 IP 与地区检测 ===" -ForegroundColor Cyan
        $traceRes = Invoke-CurlSafe -CurlArgs @('-s', '--max-time', '10', 'https://claude.ai/cdn-cgi/trace')
        if ($traceRes.Success -and $traceRes.Output) {
            $traceLines = $traceRes.Output -split "`r?`n"
            $ipVal = (($traceLines | Where-Object { $_ -match '^ip=' } | Select-Object -First 1) -replace '^ip=', '').Trim()
            $locVal = (($traceLines | Where-Object { $_ -match '^loc=' } | Select-Object -First 1) -replace '^loc=', '').Trim()
            $coloVal = (($traceLines | Where-Object { $_ -match '^colo=' } | Select-Object -First 1) -replace '^colo=', '').Trim()
            Write-Host ("claude.ai 出口 IP：$ipVal | 识别地区：$locVal | Cloudflare 节点：$coloVal") -ForegroundColor Green
        } else {
            Write-Host "[警告] 无法连接 claude.ai（可能代理未开启或网络波动，curl 退出码：$($traceRes.ExitCode)）" -ForegroundColor Red
            $ExitCode = 1
        }

        Write-Host ""
        Write-Host "=== 5. 真实 DNS 泄露检测 (bash.ws) ===" -ForegroundColor Cyan
        $testId = Get-Random -Minimum 1000000 -Maximum 9999999
        for ($i = 1; $i -le 6; $i++) {
            Write-Host -NoNewline "`r正在发送随机海外域名探测包 ($i/6)..."
            $null = Invoke-CurlSafe -CurlArgs @('-s', '-o', 'NUL', '--connect-timeout', '2', '--max-time', '3', "http://${i}.${testId}.bash.ws/")
        }
        Write-Host "`r正在拉取 bash.ws 权威解析器报告...    "

        $reportRes = Invoke-CurlSafe -CurlArgs @('-s', '--max-time', '12', "https://bash.ws/dnsleak/test/${testId}?json")
        if (-not $reportRes.Success -or [string]::IsNullOrWhiteSpace($reportRes.Output)) {
            Write-Host "[警告] 拉取 bash.ws 报告失败（网络超时或接口波动），请稍后重试。" -ForegroundColor Red
            $ExitCode = 1
        } else {
            $items = $null
            try {
                $items = $reportRes.Output | ConvertFrom-Json
            } catch {
                Write-Host "[警告] bash.ws 返回内容不是有效 JSON，可能被网络拦截或接口异常。" -ForegroundColor Red
                $ExitCode = 1
            }

            if ($items) {
                $exitIp = ($items | Where-Object { $_.type -eq 'ip' } | Select-Object -First 1)
                $dnsItems = @($items | Where-Object { $_.type -eq 'dns' })

                if ($exitIp) {
                    Write-Host ("当前代理出口 IP：{0}（{1} / {2}）" -f $exitIp.ip, $exitIp.country_name, $exitIp.asn)
                }
                Write-Host ("实际发起解析的 DNS 服务器共 {0} 个：" -f $dnsItems.Count)
                if ($dnsItems.Count -gt 0) {
                    $dnsItems |
                        Select-Object @{ Name = 'DNS出口IP'; Expression = { $_.ip } },
                                      @{ Name = '所在国家/地区'; Expression = { $_.country_name } },
                                      @{ Name = '所属运营商(ASN)'; Expression = { $_.asn } } |
                        Format-Table -AutoSize
                }

                $cnLeaks = @($dnsItems | Where-Object { $_.country -in @('cn', 'hk', 'mo') })
                $twLeaks = @($dnsItems | Where-Object { $_.country -eq 'tw' -and ($exitIp -and $exitIp.country -ne 'tw') })

                if ($dnsItems.Count -eq 0) {
                    Write-Host "[警告] 未采集到任何 DNS 解析器记录，请检查网络连通性后重试。" -ForegroundColor Yellow
                    $ExitCode = 1
                } elseif ($cnLeaks.Count -gt 0) {
                    Write-Host ("[未通过] 检测到 {0} 个中国大陆/港澳 DNS 解析器，存在 DNS 泄露！" -f $cnLeaks.Count) -ForegroundColor Red
                    Write-Host "         排查建议：① 确认 Clash Verge 已重启生效；② 单网卡开严格路由，双网卡运行 -DisableSMHNR。" -ForegroundColor Yellow
                    $ExitCode = 2
                } elseif ($twLeaks.Count -gt 0) {
                    Write-Host ("[注意] 未发现中国大陆 DNS，但检测到 {0} 个台湾 DNS（与当前出口地区不一致），请检查物理网卡 DNS 与 SMHNR。" -f $twLeaks.Count) -ForegroundColor Yellow
                    $ExitCode = 2
                } else {
                    Write-Host "[通过] 未检测到中国大陆/港澳/台湾 DNS 泄露！全部海外查询均已通过海外加密 DNS 完成。" -ForegroundColor Green
                    Write-Host "       （注：同时看到 Google 和 Cloudflare 多个美国解析器属于正常多上游并发，非泄露。）" -ForegroundColor DarkGray
                    $ExitCode = 0
                }
            }
        }
    }
} catch {
    Write-Host ""
    Write-Host ("[异常] 脚本运行遇到意外错误：{0}" -f $_.Exception.Message) -ForegroundColor Red
    $ExitCode = 1
} finally {
    if (-not $NoPause) {
        Write-Host ""
        try {
            if ([Environment]::UserInteractive -and -not [Console]::IsInputRedirected) {
                $null = Read-Host "检测/操作已完成，按回车键关闭窗口"
            }
        } catch {}
    }
}

exit $ExitCode
