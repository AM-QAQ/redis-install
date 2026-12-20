#!/usr/bin/env bash
# Redis 首次安装。不会替换系统镜像源或覆盖已有安装。
main() {
  set -euo pipefail
  die() { echo "[Redis] $*" >&2; exit 1; }
  existing() { die "已有 Redis 程序、配置或数据，已停止。请先检查原来的安装。"; }
  command -v redis-server >/dev/null 2>&1 && existing
  for file in /etc/redis /var/lib/redis /etc/redis.conf /opt/homebrew/var/redis /usr/local/var/redis /opt/homebrew/etc/redis-server.conf /usr/local/etc/redis-server.conf; do
    [ ! -e "$file" ] || existing
  done
  if (: > /dev/tcp/127.0.0.1/6379) 2>/dev/null; then
    die "端口 6379 已被占用，请确认是否装过 Redis"
  fi
  password="${REDIS_PASSWORD:-}"
  [[ "$password" =~ ^[a-zA-Z0-9_@%+=!.,:/-]*$ ]] || die "密码格式不支持"
  set_password() {
    [ -n "$password" ] || return 0
    [ -f "$1" ] || die "找不到 Redis 配置文件"
    printf '\nrequirepass %s\n' "$password" >> "$1"
  }

  case "$(uname -s)" in
    Darwin)
      [ "$(id -u)" -ne 0 ] || die "请在 Mac 终端直接运行，不要加 sudo"
      if [ -x /opt/homebrew/bin/brew ]; then eval "$(/opt/homebrew/bin/brew shellenv)"
      elif [ -x /usr/local/bin/brew ]; then eval "$(/usr/local/bin/brew shellenv)"; fi
      if ! command -v brew >/dev/null 2>&1; then
        echo "正在安装 Homebrew，请按提示输入 Mac 登录密码并按回车。"
        installer=$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
        /bin/bash -c "$installer" </dev/tty
        if [ -x /opt/homebrew/bin/brew ]; then eval "$(/opt/homebrew/bin/brew shellenv)"
        else eval "$(/usr/local/bin/brew shellenv)"; fi
      fi
      prefix=$(brew --prefix)
      if ! grep -q 'brew shellenv' "$HOME/.zprofile" 2>/dev/null; then
        printf '\neval "$(%s/bin/brew shellenv)"\n' "$prefix" >> "$HOME/.zprofile"
      fi
      [ ! -d "$prefix/opt/redis" ] || existing
      brew install redis
      set_password "$prefix/etc/redis.conf"
      brew services start redis
      ;;
    Linux)
      [ "$(id -u)" -eq 0 ] || die "请按教程使用 sudo bash"
      [ -d /run/systemd/system ] || die "需要 systemd 管理服务，请改用 Docker 安装"
      . /etc/os-release
      case "$ID" in
        ubuntu|debian)
          export DEBIAN_FRONTEND=noninteractive
          apt-get update
          apt-get install -y redis-server
          set_password /etc/redis/redis.conf
          unit=redis-server
          ;;
        rhel|rocky|almalinux|fedora|centos)
          manager=dnf
          command -v dnf >/dev/null 2>&1 || manager=yum
          "$manager" install -y redis
          if [ -f /etc/redis/redis.conf ]; then set_password /etc/redis/redis.conf
          else set_password /etc/redis.conf; fi
          unit=redis
          ;;
        *) die "当前发行版暂不支持，请改用 Docker 安装" ;;
      esac
      systemctl enable --now "$unit"
      if [ -n "$password" ]; then systemctl restart "$unit"; fi
      ;;
    *) die "请按教程选择对应系统的命令" ;;
  esac

  echo "正在验证连接..."
  for ((i=0; i<30; i++)); do
    if [ -n "$password" ]; then export REDISCLI_AUTH="$password"; fi
    if answer=$(redis-cli ping 2>/dev/null) && [ "$answer" = PONG ]; then
      echo "Redis 安装成功！已收到 PONG。"
      return 0
    fi
    sleep 2
  done
  die "连接验证未通过。Mac 请运行 brew services list，Linux 请运行 systemctl status ${unit:-redis-server}。"
}
main "$@"
