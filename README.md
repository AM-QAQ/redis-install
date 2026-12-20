# Redis 安装教程

**只选一种方式。** 第一次安装，选下方的系统，复制命令一键安装。想手动操作就展开图文步骤。已经装好 Docker 的用户也可以选 [Docker 安装](#docker-安装)。

[Windows](#windows) · [macOS](#macos) · [Linux](#linux) · [安装遇到问题](#安装遇到问题)

适合个人电脑首次安装。已装过的用户请先按图文步骤末尾的方法验证。配图仅供参考。

## Windows

适用于 Intel / AMD 64 位电脑。Windows 版使用社区维护的 [redis-windows](https://github.com/redis-windows/redis-windows)。

按 `Win + S`，搜索 `PowerShell`，选择 **以管理员身份运行 → 是**。复制下面的命令，粘贴到窗口并按回车。

```powershell
irm https://raw.githubusercontent.com/AM-QAQ/redis-install/main/scripts/install.ps1 | iex
```

看到 **「Redis 安装成功」** 就完成了。

<details>
<summary>想手动安装？展开 Windows 图文步骤</summary>

### 1. 下载并解压

下载 [Redis 压缩包（Intel / AMD 64 位）](../../releases/latest/download/redis-windows-x86_64.zip)，右键选择 **全部提取**。打开解压后的文件夹，找到里面有 `RedisService.exe` 的那一层。

把**这一层文件夹**移到 C 盘根目录，改名为 `redis`。确认文件路径是 `C:\redis\RedisService.exe`。

![Windows：解压后的 C:\redis 目录](assets/win-step1-extract.png)

### 2. 启动服务

按 `Win + S` 搜索 `cmd`，选择 **以管理员身份运行 → 是**，逐行执行。

```bat
cd /d C:\redis
RedisService.exe install --start-mode auto
net start Redis
```

![Windows：注册并启动 Redis 服务](assets/win-step2-service.png)

### 3. 验证

在同一个窗口运行 `redis-cli.exe`，再输入 `ping` 并回车。看到 **`PONG`** 就成功了。

![Windows：redis-cli 验证 Redis](assets/win-step3-cli.png)

</details>

## macOS

按 `Command + 空格`，输入「终端」并回车。首次运行会按需安装 Homebrew。如需密码，输入电脑登录密码并回车，输入时屏幕不会显示字符。

```bash
curl -fsSL https://raw.githubusercontent.com/AM-QAQ/redis-install/main/scripts/install.sh | bash
```

看到 **「Redis 安装成功」** 就完成了。

<details>
<summary>想手动安装？展开 macOS 图文步骤</summary>

先在终端运行 `brew --version`。如果显示版本号，直接继续。如果提示 `command not found`，展开下面的步骤。

<details>
<summary>安装 Homebrew</summary>

复制到终端，按提示输入 Mac 登录密码并按回车。输入密码时屏幕不会显示字符。

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

安装结束后，按终端中 **Next steps** 的提示复制并执行包含 `brew shellenv` 的命令，再运行 `brew --version`。

</details>

在终端安装 Redis。

```bash
brew install redis
```

![macOS：使用 Homebrew 安装 Redis](assets/mac-step1-brew.png)

启动后验证。

```bash
brew services start redis
redis-cli ping
```

看到 **`PONG`** 就成功了。

![macOS：启动 Redis 并用 redis-cli 验证](assets/mac-step2-cli.png)

</details>

## Linux

Ubuntu 或 Debian，需使用 systemd。打开终端（Ubuntu 可按 `Ctrl + Alt + T`）。如需密码，输入电脑登录密码并回车，输入时屏幕不会显示字符。

```bash
curl -fsSL https://raw.githubusercontent.com/AM-QAQ/redis-install/main/scripts/install.sh | sudo bash
```

看到 **「Redis 安装成功」** 就完成了。

<details>
<summary>想手动安装？展开 Linux 图文步骤</summary>

在 Ubuntu 或 Debian 的终端逐行运行。

```bash
sudo apt update
sudo apt install -y redis-server
sudo systemctl enable --now redis-server
```

![Linux：终端安装并启动 Redis](assets/linux-step1-install.png)

运行 `redis-cli ping`，看到 **`PONG`** 就成功了。

![Linux：redis-cli 验证 Redis](assets/linux-step2-cli.png)

</details>

## Docker 安装

只适用于已安装并启动 [Docker](https://github.com/AM-QAQ/docker-install) 的电脑。**如果前面已安装成功，请跳过。**

**Windows**　按 `Win + S` 搜索并打开 PowerShell。

```powershell
irm https://raw.githubusercontent.com/AM-QAQ/redis-install/main/scripts/install-docker.ps1 | iex
```

**macOS / Linux**　打开终端。

```bash
curl -fsSL https://raw.githubusercontent.com/AM-QAQ/redis-install/main/scripts/install-docker.sh | bash
```

看到 **「Redis 安装成功」** 后请保存密码。端口默认只对本机开放。

## 安装遇到问题

<details>
<summary>点击查看解决方法</summary>

**找不到 RedisService.exe**　检查 `C:\redis` 下面能否直接看到这个文件。如果仍是一层文件夹，请回到解压步骤。

**连接失败**　Windows 按 `Win + R`，输入 `services.msc`，找到 **Redis** 并点击 **启动**，再验证。

**提示目录已存在或端口被占用**　先检查是否已经安装。不要删除已有文件夹，也不要同时使用两种安装方式。

**脚本下载失败**　可展开对应系统的手动步骤。Linux 提示没有 `curl` 时，Ubuntu / Debian 可先运行 `sudo apt update && sudo apt install -y curl`。

</details>
