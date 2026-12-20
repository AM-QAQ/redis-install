# Redis Docker 一键安装（Windows）
# 远程执行: irm https://raw.githubusercontent.com/<owner>/redis-install/main/scripts/install-docker.ps1 | iex
# 可选环境变量见下方默认值；如需 Docker 镜像加速，请在 Docker Desktop 设置中配置
& {
  $ErrorActionPreference = 'Stop'
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

  function Info($m) { Write-Host "[Redis] $m" -ForegroundColor Green }
  function Die($m)  { Write-Host "[Redis] 错误: $m" -ForegroundColor Red; throw $m }

  $port = if ($env:REDIS_PORT) { $env:REDIS_PORT } else { '6379' }
  $password = if ($env:REDIS_PASSWORD) { $env:REDIS_PASSWORD } else { '' }
  $image = if ($env:REDIS_IMAGE) { $env:REDIS_IMAGE } else { 'redis:8.12' }
  $workdir = if ($env:REDIS_DOCKER_DIR) { $env:REDIS_DOCKER_DIR } else { Join-Path $HOME 'redis-docker' }

  if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Die '未检测到 docker。请先安装 Docker Desktop：参见 docker-install 仓库（https://github.com/<owner>/docker-install）'
  }
  docker compose version *> $null
  if ($LASTEXITCODE -ne 0) { Die '未检测到 docker compose。请先安装 Docker Desktop：参见 docker-install 仓库（https://github.com/<owner>/docker-install）' }
  docker info *> $null
  if ($LASTEXITCODE -ne 0) { Die 'Docker 未运行。请先启动 Docker Desktop，待其显示运行中后再执行本脚本' }

  Info "创建工作目录: $workdir"
  New-Item -ItemType Directory -Force -Path (Join-Path $workdir 'data') | Out-Null

  @("REDIS_PORT=$port", "REDIS_PASSWORD=$password", "REDIS_IMAGE=$image") | Set-Content -Path (Join-Path $workdir '.env') -Encoding ASCII

  @'
services:
  redis:
    image: ${REDIS_IMAGE:-redis:8.12}
    container_name: redis
    restart: unless-stopped
    ports:
      - "${REDIS_PORT:-6379}:6379"
    environment:
      REDIS_PASSWORD: ${REDIS_PASSWORD:-}
    command:
      - /bin/sh
      - -c
      - |
        if [ -n "${REDIS_PASSWORD}" ]; then
          exec redis-server --appendonly yes --requirepass "${REDIS_PASSWORD}"
        else
          exec redis-server --appendonly yes
        fi
    volumes:
      - ./data:/data
'@ | Set-Content -Path (Join-Path $workdir 'docker-compose.yml') -Encoding ASCII

  Info "拉取镜像并启动容器"
  Push-Location $workdir
  try {
    docker compose up -d
    if ($LASTEXITCODE -ne 0) { Die 'docker compose up 失败' }
  } finally { Pop-Location }

  Info '等待 Redis 启动...'
  $ok = $false
  for ($i = 0; $i -lt 45; $i++) {
    $pong = docker exec redis redis-cli -a "$password" --no-auth-warning ping 2>$null
    if ("$pong".Trim() -eq 'PONG') { $ok = $true }
    if ($ok) { break }
    Start-Sleep -Seconds 2
  }
  $state = (docker inspect -f '{{.State.Status}}' redis 2>$null)
  if ($state -ne 'running') { Die "容器未运行（状态: $state），请查看日志: docker logs redis" }
  if (-not $ok) { Info '容器已运行，但服务仍在初始化，稍后再试连接' }

  Write-Host ''
  Write-Host '==================== Redis (Docker) 安装完成 ===================='
  Write-Host "  容器状态 : $state"
  Write-Host "  工作目录 : $workdir   （数据保存在 $workdir\data）"
  Write-Host "  地址     : 127.0.0.1:$port"
  if ($password) { Write-Host "  密码     : $password" } else { Write-Host '  密码     : （未设置）' }
  Write-Host ''
  Write-Host '  进入命令行: docker exec -it redis redis-cli'
  Write-Host ''
  Write-Host "  停止 / 启动: cd $workdir; docker compose stop   或   docker compose start"
  Write-Host '=================================================================='
}
