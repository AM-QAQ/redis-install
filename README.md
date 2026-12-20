# redis-install

<p align="center"><a href="#一一键安装脚本"><b>一键安装脚本</b></a> &nbsp;|&nbsp; <a href="#二手动安装"><b>手动安装</b></a>（<a href="#windows-安装">Windows</a> &nbsp;|&nbsp; <a href="#macos-安装">macOS</a> &nbsp;|&nbsp; <a href="#linux-安装">Linux</a>）</p>

## 一、一键安装脚本

### 方式 A：Docker 一键安装

Linux / macOS：

```bash
curl -fsSL https://raw.githubusercontent.com/<owner>/redis-install/main/scripts/install-docker.sh | bash
```

Windows（PowerShell）：

```powershell
irm https://raw.githubusercontent.com/<owner>/redis-install/main/scripts/install-docker.ps1 | iex
```

### 方式 B：原生一键安装

Windows（以**管理员身份**打开 PowerShell）：

```powershell
irm https://raw.githubusercontent.com/<owner>/redis-install/main/scripts/install.ps1 | iex
```

macOS：

```bash
curl -fsSL https://raw.githubusercontent.com/<owner>/redis-install/main/scripts/install.sh | bash
```

Linux：

```bash
curl -fsSL https://raw.githubusercontent.com/<owner>/redis-install/main/scripts/install.sh | sudo bash
```

> 将 `<owner>` 替换为发布后的 GitHub 用户名。

---

## 二、手动安装

### 下载安装包

| 系统 | 安装包 | 下载 |
| --- | --- | --- |
| Windows | x86_64（含 RedisService 服务） | [redis-windows-x86_64.zip](../../releases/latest/download/redis-windows-x86_64.zip) |
| Linux / macOS | 官方源码包 | [前往 Releases](../../releases/latest) |

> 安装包由 GitHub Actions 每周一北京时间 10:00 自动同步到 [Releases](../../releases/latest)。

---

## Windows 安装

Redis 官方不提供 Windows 原生安装包，这里使用社区维护、由官方源码编译并与官方版本同步的 [redis-windows](https://github.com/redis-windows/redis-windows) 移植版。

### 第 1 步：下载并解压

下载 `redis-windows-x86_64.zip`，解压后将文件夹移动并重命名为 `C:\redis`。

![Windows：解压后的 C:\redis 目录](assets/win-step1-extract.png)

### 第 2 步：注册为 Windows 服务并启动

以**管理员身份**打开命令提示符，运行：

```bat
cd /d C:\redis
RedisService.exe install --start-mode auto
net start Redis
```

![Windows：注册并启动 Redis 服务](assets/win-step2-service.png)

### 第 3 步：验证安装

```bat
redis-cli.exe
```

```text
127.0.0.1:6379> ping
```

返回 `PONG` 即安装成功。

![Windows：redis-cli 验证 Redis](assets/win-step3-cli.png)

---

## macOS 安装

### 第 1 步：安装 Homebrew 和 Redis

若尚未安装 Homebrew，先运行：

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

然后安装 Redis：

```bash
brew install redis
```

![macOS：使用 Homebrew 安装 Redis](assets/mac-step1-brew.png)

### 第 2 步：启动并验证

```bash
brew services start redis
redis-cli ping
```

返回 `PONG` 即安装成功。

![macOS：启动 Redis 并用 redis-cli 验证](assets/mac-step2-cli.png)

---

## Linux 安装

### 第 1 步：安装并启动 Redis

以 Ubuntu / Debian 为例：

```bash
sudo apt update
sudo apt install -y redis-server
sudo systemctl enable --now redis-server
```

![Linux：终端安装并启动 Redis](assets/linux-step1-install.png)

### 第 2 步：验证安装

```bash
redis-cli ping
```

返回 `PONG` 即安装成功。

![Linux：redis-cli 验证 Redis](assets/linux-step2-cli.png)
