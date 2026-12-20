#!/usr/bin/env bash
# Redis 原生一键安装（Linux / macOS）
# Linux : curl -fsSL https://raw.githubusercontent.com/<owner>/redis-install/main/scripts/install.sh | sudo bash
# macOS : curl -fsSL https://raw.githubusercontent.com/<owner>/redis-install/main/scripts/install.sh | bash
# 可选环境变量: REDIS_PASSWORD（默认不设密码）  USE_MIRROR=0 关闭国内镜像加速（默认开启，使用清华 TUNA 镜像）
main() {
  set -euo pipefail

  REDIS_PASSWORD="${REDIS_PASSWORD:-}"
  USE_MIRROR="${USE_MIRROR:-1}"

  info() { printf '\033[1;32m[Redis]\033[0m %s\n' "$*"; }
  die()  { printf '\033[1;31m[Redis] 错误:\033[0m %s\n' "$*" >&2; exit 1; }

  install_linux() {
    local sudo_cmd=""
    if [ "$(id -u)" -ne 0 ]; then
      command -v sudo >/dev/null 2>&1 || die "请使用 root 运行，或先安装 sudo"
      sudo_cmd="sudo"
    fi
    # shellcheck disable=SC1091
    . /etc/os-release
    case "${ID:-} ${ID_LIKE:-}" in
      *debian*|*ubuntu*)
        if [ "$USE_MIRROR" = "1" ]; then
          info "将 Ubuntu/Debian 软件源切换为清华 TUNA 镜像"
          $sudo_cmd sed -i -E 's@(https?://)([a-zA-Z0-9.-]*\.)?(archive|security|ports)\.ubuntu\.com@\1mirrors.tuna.tsinghua.edu.cn@g; s@(https?://)deb\.debian\.org@\1mirrors.tuna.tsinghua.edu.cn@g; s@(https?://)security\.debian\.org@\1mirrors.tuna.tsinghua.edu.cn@g' /etc/apt/sources.list 2>/dev/null || true
          $sudo_cmd find /etc/apt/sources.list.d -maxdepth 1 -type f \( -name '*.list' -o -name '*.sources' \) -exec sed -i -E 's@(https?://)([a-zA-Z0-9.-]*\.)?(archive|security|ports)\.ubuntu\.com@\1mirrors.tuna.tsinghua.edu.cn@g; s@(https?://)deb\.debian\.org@\1mirrors.tuna.tsinghua.edu.cn@g; s@(https?://)security\.debian\.org@\1mirrors.tuna.tsinghua.edu.cn@g' {} + 2>/dev/null || true
        fi
        info "安装 redis-server"
        $sudo_cmd apt-get update
        $sudo_cmd env DEBIAN_FRONTEND=noninteractive apt-get install -y redis-server
        if [ -n "$REDIS_PASSWORD" ]; then
          info "设置访问密码"
          $sudo_cmd sed -i -E "s/^[#[:space:]]*requirepass .*/requirepass $REDIS_PASSWORD/" /etc/redis/redis.conf
          if ! grep -qE "^requirepass " /etc/redis/redis.conf; then
            echo "requirepass $REDIS_PASSWORD" | $sudo_cmd tee -a /etc/redis/redis.conf >/dev/null
          fi
        fi
        $sudo_cmd systemctl enable redis-server >/dev/null 2>&1 || true
        $sudo_cmd systemctl restart redis-server
        ;;
      *rhel*|*fedora*|*centos*|*rocky*|*almalinux*)
        info "安装 redis"
        if command -v dnf >/dev/null 2>&1; then $sudo_cmd dnf install -y redis; else $sudo_cmd yum install -y redis; fi
        if [ -n "$REDIS_PASSWORD" ] && [ -f /etc/redis/redis.conf ]; then
          $sudo_cmd sed -i -E "s/^[#[:space:]]*requirepass .*/requirepass $REDIS_PASSWORD/" /etc/redis/redis.conf
        fi
        $sudo_cmd systemctl enable --now redis
        ;;
      *)
        die "暂不支持的 Linux 发行版: ${ID:-unknown}（支持 Ubuntu / Debian / RHEL 系）"
        ;;
    esac
  }

  install_macos() {
    [ "$(id -u)" -ne 0 ] || die "macOS 请不要用 sudo 运行本脚本"
    if [ "$USE_MIRROR" = "1" ]; then
      export HOMEBREW_API_DOMAIN="https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api"
      export HOMEBREW_BOTTLE_DOMAIN="https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles"
      export HOMEBREW_BREW_GIT_REMOTE="https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git"
      export HOMEBREW_CORE_GIT_REMOTE="https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/homebrew-core.git"
      export HOMEBREW_PIP_INDEX_URL="https://pypi.tuna.tsinghua.edu.cn/simple"
    fi
    export HOMEBREW_NO_AUTO_UPDATE=1
    export NONINTERACTIVE=1

    if ! command -v brew >/dev/null 2>&1; then
      info "安装 Homebrew"
      /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" </dev/null
    fi
    if [ -x /opt/homebrew/bin/brew ]; then eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [ -x /usr/local/bin/brew ]; then eval "$(/usr/local/bin/brew shellenv)"; fi
    command -v brew >/dev/null 2>&1 || die "Homebrew 安装失败"

    info "安装 redis"
    brew install redis
    if [ -n "$REDIS_PASSWORD" ]; then
      local conf
      conf="$(brew --prefix)/etc/redis.conf"
      info "设置访问密码"
      sed -i '' -E "s/^[#[:space:]]*requirepass .*/requirepass $REDIS_PASSWORD/" "$conf"
      if ! grep -qE "^requirepass " "$conf"; then echo "requirepass $REDIS_PASSWORD" >> "$conf"; fi
    fi
    brew services restart redis >/dev/null 2>&1 || brew services start redis
    local prefix
    prefix="$(brew --prefix)"
    if ! grep -q 'brew shellenv' "$HOME/.zprofile" 2>/dev/null; then
      printf 'eval "$(%s/bin/brew shellenv)"\n' "$prefix" >> "$HOME/.zprofile"
    fi
  }

  case "$(uname -s)" in
    Linux)  install_linux ;;
    Darwin) install_macos ;;
    *) die "不支持的系统: $(uname -s)（Windows 请使用 scripts/install.ps1）" ;;
  esac

  info "等待 Redis 启动..."
  local _
  for _ in $(seq 1 20); do
    if [ -n "$REDIS_PASSWORD" ]; then
      if grep -q PONG <<< "$(redis-cli -a "$REDIS_PASSWORD" --no-auth-warning ping 2>/dev/null || true)"; then break; fi
    else
      if grep -q PONG <<< "$(redis-cli ping 2>/dev/null || true)"; then break; fi
    fi
    sleep 1
  done
  redis-server --version || true

  cat <<EOF

==================== Redis 安装完成 ====================
  地址   : 127.0.0.1:6379
  密码   : ${REDIS_PASSWORD:-（未设置）}

  测试   : redis-cli ping        （返回 PONG 即正常）
  进入   : redis-cli
========================================================
EOF
}
main "$@"
