# 首次安装 Redis（Docker Desktop）
& {
  $ErrorActionPreference = 'Stop'
  function New-Password {
    $buf = New-Object byte[] 18
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($buf) } finally { $rng.Dispose() }
    'Aa7!' + [Convert]::ToBase64String($buf)
  }
  $port = if ($env:REDIS_PORT) { $env:REDIS_PORT } else { '6379' }
  $image = if ($env:REDIS_IMAGE) { $env:REDIS_IMAGE } else { 'redis:8.12' }
  $work = if ($env:REDIS_DOCKER_DIR) { $env:REDIS_DOCKER_DIR } else { Join-Path $HOME 'redis-docker' }
  $password = if ($env:REDIS_PASSWORD) { $env:REDIS_PASSWORD } else { New-Password }
  if ($port -notmatch '^[1-9][0-9]{0,4}\z' -or [int]$port -gt 65535) { throw '端口应为 1 到 65535' }
  if ($image -notmatch '^[a-z0-9._/:@-]+\z') { throw '镜像名无效' }
  if ($password -notmatch '^[a-z0-9_@%+=!.,:/-]+\z') { throw '自定义密码请使用字母、数字或 _@%+=!.,:/-' }

  if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { throw '请先安装 Docker Desktop：https://github.com/AM-QAQ/docker-install' }
  docker compose version *> $null
  if ($LASTEXITCODE) { throw '请先安装 Docker Compose' }
  docker info *> $null
  if ($LASTEXITCODE) { throw '请启动 Docker Desktop，等待启动完成后再试' }
  if (Test-Path -LiteralPath $work) { throw "已有目录 $work，已停止以保留原有配置。" }
  $names = docker ps -a --format '{{.Names}}'
  if ($LASTEXITCODE) { throw '无法检查容器' }
  $volumes = docker volume ls -q
  if ($LASTEXITCODE) { throw '无法检查数据卷' }
  if ($names -contains 'redis' -or $volumes -contains 'am-redis_data') { throw '已有 Redis 容器或数据卷，已停止，未覆盖。' }
  if ([Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners().Port -contains [int]$port) {
    throw "端口 $port 已被占用，请先检查原来的安装。"
  }
  Write-Host "正在下载 $image，首次下载可能需要几分钟..."
  if (-not (docker image ls -q $image)) {
    docker pull $image
    if ($LASTEXITCODE) { throw '镜像下载失败，请检查网络后重试' }
  }

  New-Item -ItemType Directory -Path $work | Out-Null
  Push-Location -LiteralPath $work
  try {
    @("REDIS_PORT=$port", "REDIS_IMAGE=$image", "REDIS_PASSWORD=$password") | Set-Content -LiteralPath .env -Encoding ASCII
    @'
name: am-redis
services:
  redis:
    image: ${REDIS_IMAGE:?}
    container_name: redis
    restart: unless-stopped
    ports:
      - "127.0.0.1:${REDIS_PORT:?}:6379"
    volumes:
      - data:/data
    environment:
      REDISCLI_AUTH: ${REDIS_PASSWORD:?}
    command: ["redis-server", "--appendonly", "yes", "--requirepass", "${REDIS_PASSWORD:?}"]
volumes:
  data:
'@ | Set-Content -LiteralPath docker-compose.yml -Encoding ASCII
    docker compose -p am-redis --env-file .env -f docker-compose.yml up -d --no-recreate
    if ($LASTEXITCODE) { throw "启动失败，请检查 $port 端口是否被占用。配置保存在 $work" }
  } finally { Pop-Location }

  Write-Host '正在验证连接...'
  for ($i = 0; $i -lt 60; $i++) {
    $ErrorActionPreference = 'Continue'
    $result = docker exec redis sh -c 'redis-cli ping' 2>$null
    $ErrorActionPreference = 'Stop'
    if ($LASTEXITCODE -eq 0 -and "$result".Trim() -eq 'PONG') {
      Write-Host "Redis 安装成功！地址 127.0.0.1:$port，用户 default"
      Write-Host "密码：$password（请保存，仅供自己使用）"
      Write-Host "配置与密码保存在 $work\.env"
      return
    }
    Start-Sleep -Seconds 2
  }
  throw "连接验证未通过。请运行 docker logs redis 查看原因。配置保存在 $work"
}
