# Redis 原生一键安装（Windows，使用社区维护的 Windows 移植版 redis-windows，与 Redis 官方版本同步）
# 远程执行（以管理员身份打开 PowerShell）: irm https://raw.githubusercontent.com/AM-QAQ/redis-install/main/scripts/install.ps1 | iex
# 可选环境变量: $env:REDIS_VERSION（默认自动获取最新版）  $env:REDIS_DOWNLOAD_URL  $env:REDIS_HOME（默认 C:\redis）  $env:REDIS_PASSWORD（默认不设密码）
& {
  $ErrorActionPreference = 'Stop'
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

  function Info($m) { Write-Host "[Redis] $m" -ForegroundColor Green }
  function Die($m)  { Write-Host "[Redis] 错误: $m" -ForegroundColor Red; throw $m }

  $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
  if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Die '请以管理员身份打开 PowerShell 后再运行本脚本'
  }
  $redisHome = if ($env:REDIS_HOME) { $env:REDIS_HOME } else { 'C:\redis' }
  if ((Get-Service -Name 'Redis*' -ErrorAction SilentlyContinue) -or
      (Get-Command redis-server.exe -ErrorAction SilentlyContinue) -or (Test-Path -LiteralPath $redisHome)) {
    Die '检测到 Redis 服务或目录，已停止。请先检查原来的安装。'
  }
  if ([Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners().Port -contains 6379) {
    Die '端口 6379 已被占用，请确认是否装过 Redis。'
  }
  $ProgressPreference = 'SilentlyContinue'
  $tempDir = Join-Path $env:TEMP ([guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tempDir | Out-Null

  $password = if ($env:REDIS_PASSWORD) { $env:REDIS_PASSWORD } else { '' }

  if ($password -and $password -notmatch '^[a-z0-9_@%+=!.,:/-]+\z') { Die '密码格式不支持' }
  $version = $env:REDIS_VERSION
  if (-not $version) {
    try {
      $rel = Invoke-RestMethod -Uri 'https://api.github.com/repos/redis-windows/redis-windows/releases/latest' -UseBasicParsing
      $version = $rel.tag_name -replace '^v', ''
    } catch { $version = '8.12.2' }
  }

  $zip = Join-Path $tempDir "Redis-$version-Windows-x64-msys2-with-Service.zip"
  if ($env:REDIS_DOWNLOAD_URL) {
    $urls = @($env:REDIS_DOWNLOAD_URL)
  } else {
    $urls = @(
      "https://github.com/redis-windows/redis-windows/releases/download/$version/Redis-$version-Windows-x64-msys2-with-Service.zip",
      "https://github.com/redis-windows/redis-windows/releases/download/8.12.2/Redis-8.12.2-Windows-x64-msys2-with-Service.zip"
    )
  }
  $downloaded = (Test-Path $zip) -and ((Get-Item $zip).Length -gt 1MB)
  if (-not $downloaded) {
    foreach ($u in $urls) {
      try {
        Info "下载 $u"
        Invoke-WebRequest -Uri $u -OutFile $zip -UseBasicParsing
        if ((Get-Item $zip).Length -gt 1MB) { $downloaded = $true; break }
      } catch { Write-Host '[Redis] 下载失败，尝试下一个地址' -ForegroundColor Yellow }
    }
  }
  if (-not $downloaded) { Die '安装包下载失败' }

  Info "解压到 $redisHome"
  $stage = Join-Path $tempDir 'files'
  Expand-Archive -Path $zip -DestinationPath $stage -Force
  $inner = $stage
  if (-not (Test-Path (Join-Path $stage 'redis-server.exe'))) {
    $d = Get-ChildItem $stage -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'redis-server.exe') } | Select-Object -First 1
    if ($d) { $inner = $d.FullName }
  }
  if (-not (Test-Path (Join-Path $inner 'RedisService.exe'))) { Die '安装包缺少 RedisService.exe' }
  New-Item -ItemType Directory -Path $redisHome | Out-Null
  Copy-Item -Path (Join-Path $inner '*') -Destination $redisHome -Recurse -Force
  New-Item -ItemType Directory -Force -Path (Join-Path $redisHome 'data') | Out-Null

  if ($password) {
    Info '设置访问密码'
    $conf = Join-Path $redisHome 'redis.conf'
    $lines = @()
    if (Test-Path $conf) { $lines = Get-Content $conf | Where-Object { $_ -notmatch '^\s*#?\s*requirepass\s' } }
    $lines += "requirepass $password"
    $lines | Set-Content -Path $conf -Encoding ASCII
  }

  Info '注册 Windows 服务 Redis（开机自动启动）'
  Push-Location $redisHome
  try {
    $svcArgs = @('install', '--start-mode', 'auto', '--dir', (Join-Path $redisHome 'data'))
    if (Test-Path (Join-Path $redisHome 'redis.conf')) { $svcArgs += @('-c', (Join-Path $redisHome 'redis.conf')) }
    & (Join-Path $redisHome 'RedisService.exe') @svcArgs
    if ($LASTEXITCODE) { Die "注册 Redis 服务失败" }
  } finally { Pop-Location }
  if ((Get-Service -Name 'Redis' -ErrorAction SilentlyContinue) -and ((Get-Service -Name 'Redis').Status -ne 'Running')) {
    Start-Service -Name 'Redis'
  }

  $cli = Join-Path $redisHome 'redis-cli.exe'
  $ok = $false
  for ($i = 0; $i -lt 20; $i++) {
    $ErrorActionPreference = 'Continue'
    if ($password) { $pong = & $cli -a $password --no-auth-warning ping 2>$null } else { $pong = & $cli ping 2>$null }
    $ErrorActionPreference = 'Stop'
    if ($LASTEXITCODE -eq 0 -and "$pong".Trim() -eq 'PONG') { $ok = $true; break }
    Start-Sleep -Seconds 1
  }
  if (-not $ok) { Die 'Redis 未能启动，请运行 Get-Service Redis 检查服务' }

  $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
  if (($machinePath -split ';') -notcontains $redisHome) {
    [Environment]::SetEnvironmentVariable('Path', ($machinePath.TrimEnd(';') + ';' + $redisHome), 'Machine')
    Info "已将 $redisHome 加入系统 PATH（新开的终端生效）"
  }

  Write-Host 'Redis 安装成功！已收到 PONG。'
  if ((Split-Path -Parent $tempDir) -eq $env:TEMP.TrimEnd('\') -and (Split-Path -Leaf $tempDir) -match '^[a-f0-9]{32}$') {
    Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
  }
}
