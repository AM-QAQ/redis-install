#!/usr/bin/env bash
# 首次安装。可选环境变量：REDIS_PORT、REDIS_IMAGE、REDIS_DOCKER_DIR、REDIS_PASSWORD
main() {
  set -euo pipefail
  umask 077
  die() { echo "[Redis] $*" >&2; exit 1; }
  port="${REDIS_PORT:-6379}"
  image="${REDIS_IMAGE:-redis:8.12}"
  work="${REDIS_DOCKER_DIR:-$HOME/redis-docker}"
  password="${REDIS_PASSWORD:-}"
  [[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] && [ "$port" -le 65535 ] || die "端口应为 1 到 65535"
  [[ "$image" =~ ^[a-zA-Z0-9._/:@-]+$ ]] || die "镜像名无效"
  if [ -z "$password" ]; then
    password="Aa7!$(od -An -N18 -tx1 /dev/urandom | tr -d ' \n')"
    [ "${#password}" -eq 40 ] || die "无法生成密码"
  fi
  [[ "$password" =~ ^[A-Za-z0-9_@%+=!.,:/-]+$ ]] || die "自定义密码请使用字母、数字或 _@%+=!.,:/-"

  docker compose version >/dev/null 2>&1 || die "请先安装 Docker 和 Compose：https://github.com/AM-QAQ/docker-install"
  docker info >/dev/null 2>&1 || die "请启动 Docker Desktop，Linux 请确认当前用户有 Docker 权限"
  [ ! -e "$work" ] || die "已有目录 $work，已停止以保留原有配置。"
  names=$(docker ps -a --format '{{.Names}}')
  volumes=$(docker volume ls -q)
  if grep -Fxq redis <<<"$names" || grep -Fxq am-redis_data <<<"$volumes"; then
    die "已有 Redis 容器或数据卷，已停止，未覆盖。"
  fi
  if (: >/dev/tcp/127.0.0.1/$port) 2>/dev/null; then
    die "端口 $port 已被占用，请先检查原来的安装。"
  fi
  echo "正在下载 $image，首次下载可能需要几分钟..."
  docker image inspect "$image" >/dev/null 2>&1 || docker pull "$image" || die "镜像下载失败，请检查网络后重试"
  mkdir -p "$(dirname "$work")"
  mkdir "$work"
  cd "$work"
  cat > .env <<EOF
REDIS_PORT=$port
REDIS_IMAGE=$image
REDIS_PASSWORD=$password
EOF
  cat > docker-compose.yml <<'YAML'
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
YAML
  docker compose -p am-redis --env-file .env -f docker-compose.yml up -d --no-recreate ||
    die "启动失败，请检查 $port 端口是否被占用。配置保存在 $work"
  echo "正在验证连接..."
  for ((i=0; i<60; i++)); do
    if result=$(docker exec redis sh -c 'redis-cli ping' 2>/dev/null) && [ "$result" = "PONG" ]; then
      echo "Redis 安装成功！地址 127.0.0.1:$port，用户 default"
      echo "密码：$password（请保存，仅供自己使用）"
      echo "配置与密码保存在 $work/.env"
      return 0
    fi
    sleep 2
  done
  die "连接验证未通过。请运行 docker logs redis 查看原因。配置保存在 $work"
}
main "$@"
