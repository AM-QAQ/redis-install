#!/usr/bin/env bash
# Redis Docker 一键安装（Linux / macOS）
# 远程执行: curl -fsSL https://raw.githubusercontent.com/<owner>/redis-install/main/scripts/install-docker.sh | bash
# 可选环境变量: REDIS_PORT REDIS_PASSWORD REDIS_IMAGE REDIS_DOCKER_DIR DOCKER_MIRROR
main() {
  set -euo pipefail

  REDIS_PORT="${REDIS_PORT:-6379}"
  REDIS_PASSWORD="${REDIS_PASSWORD:-}"
  IMAGE="${REDIS_IMAGE:-redis:8.12}"
  WORKDIR="${REDIS_DOCKER_DIR:-$HOME/redis-docker}"

  info() { printf '\033[1;32m[Redis]\033[0m %s\n' "$*"; }
  die()  { printf '\033[1;31m[Redis] 错误:\033[0m %s\n' "$*" >&2; exit 1; }

  command -v docker >/dev/null 2>&1 || die "未检测到 docker。请先安装 Docker：参见 docker-install 仓库（https://github.com/<owner>/docker-install）"
  docker compose version >/dev/null 2>&1 || die "未检测到 docker compose。请先安装 Docker Compose：参见 docker-install 仓库（https://github.com/<owner>/docker-install）"
  docker info >/dev/null 2>&1 || die "Docker 未运行或当前用户无权限。请先启动 Docker（macOS 请打开 Docker Desktop），Linux 可执行: sudo usermod -aG docker $USER 后重新登录"

  # 可选：配置 Docker 国内镜像加速，例如 DOCKER_MIRROR=https://docker.m.daocloud.io
  if [ -n "${DOCKER_MIRROR:-}" ] && [ "$(uname -s)" = "Linux" ] && command -v sudo >/dev/null 2>&1; then
    info "配置 Docker 镜像加速: $DOCKER_MIRROR"
    sudo mkdir -p /etc/docker
    printf '{\n  "registry-mirrors": ["%s"]\n}\n' "$DOCKER_MIRROR" | sudo tee /etc/docker/daemon.json >/dev/null
    sudo systemctl restart docker 2>/dev/null || true
  fi

  info "创建工作目录: $WORKDIR"
  mkdir -p "$WORKDIR/data"
  {
    echo "REDIS_PORT=$REDIS_PORT"
    echo "REDIS_PASSWORD=$REDIS_PASSWORD"
    echo "REDIS_IMAGE=$IMAGE"
  } > "$WORKDIR/.env"
  cat > "$WORKDIR/docker-compose.yml" <<'EOF'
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
EOF

  info "拉取镜像并启动容器: $IMAGE"
  ( cd "$WORKDIR" && docker compose up -d )

  info "等待 Redis 启动..."
  ok=0
  for _ in $(seq 1 45); do
    if grep -q PONG <<< "$(docker exec redis sh -c 'redis-cli -a "${REDIS_PASSWORD:-}" --no-auth-warning ping 2>/dev/null' || true)"; then ok=1; break; fi
    sleep 2
  done
  state="$(docker inspect -f '{{.State.Status}}' redis 2>/dev/null || echo unknown)"
  [ "$state" = "running" ] || die "容器未运行（状态: $state），请查看日志: docker logs redis"
  [ "$ok" = "1" ] || info "容器已运行，但服务仍在初始化，稍后再试连接"

  cat <<EOF

==================== Redis (Docker) 安装完成 ====================
  容器状态 : $state
  工作目录 : $WORKDIR   （数据保存在 $WORKDIR/data）
  地址     : 127.0.0.1:$REDIS_PORT
  密码     : ${REDIS_PASSWORD:-（未设置）}

  进入命令行: docker exec -it redis redis-cli

  停止 / 启动: cd "$WORKDIR" && docker compose stop | docker compose start
==================================================================
EOF
}
main "$@"
