<#
.SYNOPSIS
    Windows DNS leak checker and SMHNR toggle helper for vps-sui-deploy-kit.

.DESCRIPTION
    Modes:
      -Check         (Default, read-only) Inspects Claude exit IP, runs bash.ws DNS leak test,
                     checks Windows SMHNR registry policy, and inspects Clash Verge TUN/DNS settings.
      -DisableSMHNR  (Admin required) Disables Windows Smart Multi-Homed Name Resolution (SMHNR)
                     for dual-NIC office setups where Clash strict-route must stay off.
      -RestoreSMHNR  (Admin required) Removes the DisableSmartNameResolution policy value.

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
    [switch]$RestoreSMHNR
)

$ErrorActionPreference = 'Stop'
$PolicyPath = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'
$PolicyName = 'DisableSmartNameResolution'

function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if ($DisableSMHNR) {
    if (-not (Test-IsAdmin)) {
        Write-Error "Administrator privileges are required to run -DisableSMHNR. Re-open PowerShell as Administrator."
        exit 1
    }
    New-Item -Path $PolicyPath -Force | Out-Null
    Set-ItemProperty -Path $PolicyPath -Name $PolicyName -Type DWord -Value 1
    ipconfig /flushdns | Out-Null
    Write-Host "[OK] Windows SMHNR disabled ($PolicyPath\$PolicyName = 1) and DNS cache flushed." -ForegroundColor Green
    Write-Host "[TIP] Re-run with -Check to verify zero DNS leaks." -ForegroundColor Cyan
    exit 0
}

if ($RestoreSMHNR) {
    if (-not (Test-IsAdmin)) {
        Write-Error "Administrator privileges are required to run -RestoreSMHNR. Re-open PowerShell as Administrator."
        exit 1
    }
    if (Test-Path $PolicyPath) {
        Remove-ItemProperty -Path $PolicyPath -Name $PolicyName -ErrorAction SilentlyContinue
    }
    ipconfig /flushdns | Out-Null
    Write-Host "[OK] Windows SMHNR restored to default and DNS cache flushed." -ForegroundColor Green
    exit 0
}

# Default: read-only check
Write-Host "=== 1. Windows SMHNR & Active Adapters ===" -ForegroundColor Cyan
$smhnrVal = $null
if (Test-Path $PolicyPath) {
    $smhnrVal = (Get-ItemProperty -Path $PolicyPath -Name $PolicyName -ErrorAction SilentlyContinue).$PolicyName
}
if ($smhnrVal -eq 1) {
    Write-Host "SMHNR Policy: DISABLED (DisableSmartNameResolution=1) [GOOD for dual-NIC]" -ForegroundColor Green
} else {
    Write-Host "SMHNR Policy: DEFAULT/ENABLED (not disabled)" -ForegroundColor Yellow
}
Get-DnsClientServerAddress -AddressFamily IPv4 |
    Where-Object { $_.ServerAddresses.Count -gt 0 } |
    Select-Object InterfaceAlias, @{ Name = 'DNS'; Expression = { $_.ServerAddresses -join ', ' } } |
    Format-Table -AutoSize

Write-Host "=== 2. Clash Verge Active Config Snapshot ===" -ForegroundColor Cyan
$cfgPath = Join-Path $env:APPDATA 'io.github.clash-verge-rev.clash-verge-rev\clash-verge.yaml'
if (Test-Path $cfgPath) {
    $raw = Get-Content $cfgPath -Raw -Encoding UTF8
    $hasRespect = $raw -match '(?m)^\s*respect-rules:\s*true\b'
    $hasSniffer = $raw -match '(?m)^sniffer:\s*$'
    $strictMatch = [regex]::Match($raw, '(?m)^\s*strict-route:\s*(true|false)\b')
    $strictVal = if ($strictMatch.Success) { $strictMatch.Groups[1].Value } else { 'unknown' }
    $hasTcp53 = $raw -match 'tcp://any:53'
    Write-Host ("Config:         " + $cfgPath)
    Write-Host ("respect-rules:  " + $hasRespect)
    Write-Host ("sniffer block:  " + $hasSniffer)
    Write-Host ("strict-route:   " + $strictVal)
    Write-Host ("tcp://any:53:   " + $hasTcp53)
} else {
    Write-Host "Clash Verge runtime config not found at $cfgPath" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "=== 3. Claude Exit IP & Region Check ===" -ForegroundColor Cyan
try {
    $traceLines = (curl.exe -sS --max-time 10 https://claude.ai/cdn-cgi/trace) -split "`r?`n"
    $ipLine = ($traceLines | Where-Object { $_ -match '^ip=' } | Select-Object -First 1)
    $locLine = ($traceLines | Where-Object { $_ -match '^loc=' } | Select-Object -First 1)
    $coloLine = ($traceLines | Where-Object { $_ -match '^colo=' } | Select-Object -First 1)
    Write-Host ("claude.ai trace -> $ipLine | $locLine | $coloLine")
} catch {
    Write-Host "Failed to query claude.ai trace: $_" -ForegroundColor Red
}

Write-Host ""
Write-Host "=== 4. Real DNS Leak Test (bash.ws) ===" -ForegroundColor Cyan
$testId = Get-Random -Minimum 1000000 -Maximum 9999999
$prevEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
1..6 | ForEach-Object {
    & curl.exe -s -o NUL --max-time 5 "http://$_.${testId}.bash.ws/" 2>$null
}
$leakJson = (& curl.exe -sS --max-time 10 "https://bash.ws/dnsleak/test/${testId}?json" 2>&1) -join "`n"
$ErrorActionPreference = $prevEap
$items = $leakJson | ConvertFrom-Json
$exitIp = ($items | Where-Object { $_.type -eq 'ip' } | Select-Object -First 1)
$dnsItems = @($items | Where-Object { $_.type -eq 'dns' })
$conclusion = ($items | Where-Object { $_.type -eq 'conclusion' } | Select-Object -First 1).ip

if ($exitIp) {
    Write-Host ("Exit IP:    {0} ({1}, {2})" -f $exitIp.ip, $exitIp.country_name, $exitIp.asn)
}
Write-Host ("Resolvers:  {0} detected" -f $dnsItems.Count)
$dnsItems | Select-Object ip, country_name, asn | Format-Table -AutoSize

$cnLeaks = @($dnsItems | Where-Object { $_.country -in @('cn', 'hk', 'mo') })
Write-Host ("bash.ws verdict: " + $conclusion)
if ($cnLeaks.Count -gt 0) {
    Write-Host ("[WARN] Detected {0} CN/HK/MO DNS resolver(s)! Reload Clash Verge and check strict-route (single-NIC) or -DisableSMHNR (dual-NIC)." -f $cnLeaks.Count) -ForegroundColor Red
    exit 2
} else {
    Write-Host "[PASS] No CN/HK/MO DNS resolvers detected." -ForegroundColor Green
    exit 0
}
