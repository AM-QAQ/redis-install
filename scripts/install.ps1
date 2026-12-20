# Redis 原生一键安装（Windows，使用社区维护的 Windows 移植版 redis-windows，与 Redis 官方版本同步）
# 远程执行（以管理员身份打开 PowerShell）: irm https://raw.githubusercontent.com/<owner>/redis-install/main/scripts/install.ps1 | iex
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
  $password = if ($env:REDIS_PASSWORD) { $env:REDIS_PASSWORD } else { '' }

  $version = $env:REDIS_VERSION
  if (-not $version) {
    try {
      $rel = Invoke-RestMethod -Uri 'https://api.github.com/repos/redis-windows/redis-windows/releases/latest' -UseBasicParsing
      $version = $rel.tag_name -replace '^v', ''
    } catch { $version = '8.12.2' }
  }

  $zip = Join-Path $env:TEMP "Redis-$version-Windows-x64-msys2-with-Service.zip"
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

  if (Get-Service -Name 'Redis' -ErrorAction SilentlyContinue) {
    Info '检测到已有 Redis 服务，先停止并移除'
    Stop-Service -Name 'Redis' -Force -ErrorAction SilentlyContinue
    if (Test-Path (Join-Path $redisHome 'RedisService.exe')) {
      & (Join-Path $redisHome 'RedisService.exe') uninstall | Out-Null
    }
    Start-Sleep -Seconds 2
  }

  Info "解压到 $redisHome"
  $stage = Join-Path $env:TEMP 'redis-extract'
  if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
  Expand-Archive -Path $zip -DestinationPath $stage -Force
  $inner = $stage
  if (-not (Test-Path (Join-Path $stage 'redis-server.exe'))) {
    $d = Get-ChildItem $stage -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'redis-server.exe') } | Select-Object -First 1
    if ($d) { $inner = $d.FullName }
  }
  if (-not (Test-Path $redisHome)) { New-Item -ItemType Directory -Path $redisHome | Out-Null }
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
  } finally { Pop-Location }
  if ((Get-Service -Name 'Redis' -ErrorAction SilentlyContinue) -and ((Get-Service -Name 'Redis').Status -ne 'Running')) {
    Start-Service -Name 'Redis'
  }

  $cli = Join-Path $redisHome 'redis-cli.exe'
  $ok = $false
  for ($i = 0; $i -lt 20; $i++) {
    if ($password) { $pong = & $cli -a $password --no-auth-warning ping 2>$null } else { $pong = & $cli ping 2>$null }
    if ("$pong".Trim() -eq 'PONG') { $ok = $true; break }
    Start-Sleep -Seconds 1
  }
  if (-not $ok) { Die 'Redis 未能启动，请检查服务: sc query Redis' }

  $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
  if (($machinePath -split ';') -notcontains $redisHome) {
    [Environment]::SetEnvironmentVariable('Path', ($machinePath.TrimEnd(';') + ';' + $redisHome), 'Machine')
    Info "已将 $redisHome 加入系统 PATH（新开的终端生效）"
  }

  & (Join-Path $redisHome 'redis-server.exe') --version
  Write-Host ''
  Write-Host '==================== Redis 安装完成 ===================='
  Write-Host "  安装目录 : $redisHome"
  Write-Host '  地址     : 127.0.0.1:6379'
  if ($password) { Write-Host "  密码     : $password" } else { Write-Host '  密码     : （未设置）' }
  Write-Host '  服务     : Redis（开机自动启动）'
  Write-Host ''
  Write-Host '  测试     : redis-cli ping   （返回 PONG 即正常，请新开一个终端）'
  Write-Host '========================================================'
}
