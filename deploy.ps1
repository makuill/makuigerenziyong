# 学习通刷课 · 本地一键部署
param([string]$Root = '')

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

if (-not $Root) {
    if ($PSScriptRoot) { $Root = $PSScriptRoot }
    else { $Root = Split-Path -Parent $MyInvocation.MyCommand.Path }
}

$scriptPath = Join-Path $Root '学习通刷课.user.js'
if (-not (Test-Path -LiteralPath $scriptPath)) {
    Write-Host "[错误] 找不到脚本文件：$scriptPath" -ForegroundColor Red
    Read-Host "按回车键退出"
    exit 1
}

# 检测 Tampermonkey（Edge 默认用户配置）
$tm = Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data\Default\Extensions\iikmkjmpaadaobahmlepeloendndfphd'
if (-not (Test-Path -LiteralPath $tm)) {
    Write-Host "[提示] 在 Edge 默认用户配置中没有检测到 Tampermonkey（篡改猴）扩展。" -ForegroundColor Yellow
    Write-Host "       请先在 edge://extensions 中安装并启用它，再运行本脚本。" -ForegroundColor Yellow
    Write-Host ""
}

# 选一个空闲端口
$port = 0
foreach ($p in 18321..18380) {
    try {
        $probe = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $p)
        $probe.Start()
        $probe.Stop()
        $port = $p
        break
    } catch { }
}
if ($port -eq 0) {
    Write-Host "[错误] 找不到可用端口，请稍后重试。" -ForegroundColor Red
    Read-Host "按回车键退出"
    exit 1
}

$serverCode = @'
param([string]$path, [int]$port)
$bytes = [IO.File]::ReadAllBytes($path)
$listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $port)
$listener.Start()
$deadline = (Get-Date).AddMinutes(10)
while ((Get-Date) -lt $deadline) {
    if (-not $listener.Pending()) { Start-Sleep -Milliseconds 80; continue }
    try {
        $client = $listener.AcceptTcpClient()
        $stream = $client.GetStream()
        $stream.ReadTimeout = 3000
        $reader = New-Object System.IO.StreamReader($stream, [System.Text.Encoding]::ASCII, $false, 8192, $true)
        $null = $reader.ReadLine()
        while ($true) {
            $line = $reader.ReadLine()
            if ([string]::IsNullOrEmpty($line)) { break }
        }
        $header = "HTTP/1.1 200 OK`r`nContent-Type: text/javascript; charset=utf-8`r`nContent-Length: $($bytes.Length)`r`nCache-Control: no-store`r`nConnection: close`r`n`r`n"
        $hb = [System.Text.Encoding]::ASCII.GetBytes($header)
        $stream.Write($hb, 0, $hb.Length)
        $stream.Write($bytes, 0, $bytes.Length)
        $stream.Flush()
        $client.Close()
    } catch { }
}
$listener.Stop()
'@

$job = Start-Job -ScriptBlock ([scriptblock]::Create($serverCode)) -ArgumentList $scriptPath, $port

# 等待本地服务就绪
$ready = $false
for ($i = 0; $i -lt 60; $i++) {
    try {
        $c = New-Object System.Net.Sockets.TcpClient
        $c.Connect('127.0.0.1', $port)
        $c.Close()
        $ready = $true
        break
    } catch { Start-Sleep -Milliseconds 150 }
}
if (-not $ready) {
    Write-Host "[错误] 本地服务启动失败。" -ForegroundColor Red
    Stop-Job $job -ErrorAction SilentlyContinue
    Remove-Job $job -Force -ErrorAction SilentlyContinue
    Read-Host "按回车键退出"
    exit 1
}

$url = "http://127.0.0.1:$port/xuexitong-ai.user.js"

$edgePaths = @(
    (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe'),
    (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe'),
    (Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\Application\msedge.exe')
)
$edge = $edgePaths | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
if ($edge) {
    Start-Process -FilePath $edge -ArgumentList @($url)
} else {
    Start-Process $url
}

Write-Host ""
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "  学习通刷课（本地版）· 一键部署" -ForegroundColor Cyan
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "安装地址：$url"
Write-Host "1. 已在 Edge 打开 Tampermonkey 安装页"
Write-Host "2. 在页面中点击【安装】按钮"
Write-Host "3. 看到安装成功后，回到学习通页面刷新即可（右上角出现按钮）"
Write-Host ""
Write-Host "提示：如果 Edge 没有自动打开，请手动把上面的地址粘贴到地址栏。"
Write-Host ""
Read-Host "安装完成后，按回车键关闭本窗口（会同时停止本地服务）"
Stop-Job $job -ErrorAction SilentlyContinue
Remove-Job $job -Force -ErrorAction SilentlyContinue
