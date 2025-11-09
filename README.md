# FRP + Caddy 自动化部署脚本

一套解耦、可复用的内网穿透部署脚本，支持纯 FRP 和 Caddy + FRP 两种模式。

## 📋 目录

- [特性](#特性)
- [架构说明](#架构说明)
- [快速开始](#快速开始)
- [使用场景](#使用场景)
- [详细说明](#详细说明)
- [配置示例](#配置示例)
- [常见问题](#常见问题)

## ✨ 特性

- **完全解耦**：可独立使用 FRP，也可集成 Caddy 实现 HTTPS
- **自动化部署**：一键安装配置，无需手动操作
- **智能配置**：自动生成配置文件，支持环境变量定制
- **开箱即用**：自动配置 systemd 服务和防火墙规则
- **多场景支持**：HTTP/HTTPS/TCP 等多种穿透模式

## 🏗️ 架构说明

### 模式 1：纯 FRP（直接暴露端口）

```
用户 → VPS:80/443 → frps → frpc → 内网服务
```

**适用场景**：
- 不需要 HTTPS 证书管理
- 使用自签名证书
- 非 HTTP 协议（如 TCP、UDP）

### 模式 2：Caddy + FRP（自动 HTTPS）

```
用户 → Caddy:443 (HTTPS) → frps:8080 → frpc → 内网服务
```

**适用场景**：
- 需要自动 HTTPS 证书
- 多域名管理
- 需要反向代理功能（负载均衡、IP 白名单等）

## 🚀 快速开始

### 场景 1：只需要内网穿透（纯 FRP）

#### 1. 在 VPS 上安装 FRP 服务端

```bash
# 下载脚本
wget https://raw.githubusercontent.com/your-repo/frp-caddy/main/install-frps.sh
chmod +x install-frps.sh

# 设置环境变量（可选）
export AUTH_TOKEN="your_secure_token_here"
export DASHBOARD_PASSWORD="admin_password"  # 启用管理面板

# 运行安装脚本
sudo ./install-frps.sh
```

#### 2. 在内网机器上安装 FRP 客户端

```bash
# 下载脚本
wget https://raw.githubusercontent.com/your-repo/frp-caddy/main/install-frpc.sh
chmod +x install-frpc.sh

# 设置环境变量
export SERVER_ADDR="your.vps.ip"
export AUTH_TOKEN="your_secure_token_here"  # 与服务端一致
export CUSTOM_DOMAIN="app.yourdomain.com"   # HTTP 代理需要
export LOCAL_PORT="8080"                    # 本地服务端口

# 运行安装脚本
sudo ./install-frpc.sh
```

### 场景 2：需要 HTTPS 证书管理（Caddy + FRP）

#### 1. 在 VPS 上安装 Caddy + FRP

```bash
# 下载脚本
wget https://raw.githubusercontent.com/your-repo/frp-caddy/main/install-caddy-frps.sh
chmod +x install-caddy-frps.sh

# 设置环境变量（单个域名）
export DOMAINS="app.yourdomain.com"          # 必需：你的域名
export EMAIL="your-email@example.com"        # 可选：Let's Encrypt 邮箱
export AUTH_TOKEN="your_secure_token_here"   # 可选：自动生成

# 或者多个域名（用逗号或空格分隔）
export DOMAINS="app.yourdomain.com,api.yourdomain.com,admin.yourdomain.com"
# 或
export DOMAINS="app.yourdomain.com api.yourdomain.com admin.yourdomain.com"

# 运行安装脚本
sudo ./install-caddy-frps.sh
```

#### 2. 在内网机器上安装 FRP 客户端

```bash
# 与场景 1 相同
export SERVER_ADDR="your.vps.ip"
export AUTH_TOKEN="your_secure_token_here"
export CUSTOM_DOMAIN="app.yourdomain.com"
export LOCAL_PORT="8080"

sudo ./install-frpc.sh
```

## 📖 详细说明

### 脚本说明

#### `install-frps.sh` - FRP 服务端安装脚本

独立使用 FRP，直接暴露 80/443 端口。

**环境变量**：

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `FRP_VERSION` | `0.65.0` | FRP 版本号 |
| `SERVICE_NAME` | `frps` | systemd 服务名称 |
| `BIND_PORT` | `7000` | 客户端连接端口 |
| `VHOST_HTTP_PORT` | `80` | HTTP 虚拟主机端口 |
| `VHOST_HTTPS_PORT` | `443` | HTTPS 虚拟主机端口 |
| `AUTH_TOKEN` | 自动生成 | 认证 Token |
| `DASHBOARD_PORT` | `7500` | 管理面板端口 |
| `DASHBOARD_PASSWORD` | 空（禁用） | 管理面板密码 |

**示例**：

```bash
# 自定义端口
export BIND_PORT=7000
export VHOST_HTTP_PORT=8080
export VHOST_HTTPS_PORT=8443
export AUTH_TOKEN="my_secure_token"
export DASHBOARD_PASSWORD="admin123"

sudo ./install-frps.sh
```

#### `install-frpc.sh` - FRP 客户端安装脚本

在内网机器上安装，连接到 FRP 服务端。

**环境变量**：

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `FRP_VERSION` | `0.65.0` | FRP 版本号 |
| `SERVICE_NAME` | `frpc` | systemd 服务名称 |
| `SERVER_ADDR` | **必需** | FRP 服务端地址 |
| `SERVER_PORT` | `7000` | FRP 服务端端口 |
| `AUTH_TOKEN` | **必需** | 认证 Token（与服务端一致） |
| `PROXY_NAME` | `web-service` | 代理名称 |
| `PROXY_TYPE` | `http` | 代理类型（http/https/tcp） |
| `LOCAL_IP` | `127.0.0.1` | 本地服务 IP |
| `LOCAL_PORT` | `8080` | 本地服务端口 |
| `CUSTOM_DOMAIN` | 空 | 自定义域名（HTTP/HTTPS 需要） |
| `REMOTE_PORT` | `6000` | 远程端口（TCP 需要） |

**示例**：

```bash
# HTTP 代理
export SERVER_ADDR="1.2.3.4"
export AUTH_TOKEN="my_secure_token"
export PROXY_TYPE="http"
export CUSTOM_DOMAIN="app.example.com"
export LOCAL_PORT="3000"

sudo ./install-frpc.sh

# TCP 代理（SSH）
export SERVER_ADDR="1.2.3.4"
export AUTH_TOKEN="my_secure_token"
export PROXY_TYPE="tcp"
export PROXY_NAME="ssh"
export LOCAL_PORT="22"
export REMOTE_PORT="6000"

sudo ./install-frpc.sh
```

#### `install-caddy-frps.sh` - Caddy + FRP 集成安装脚本

在 VPS 上同时安装 Caddy 和 FRP，实现自动 HTTPS。

**环境变量**：

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `FRP_VERSION` | `0.65.0` | FRP 版本号 |
| `SERVICE_NAME` | `frps` | systemd 服务名称 |
| `DOMAINS` | **必需** | 域名（支持多个，用空格或逗号分隔） |
| `EMAIL` | 空 | Let's Encrypt 邮箱 |
| `BIND_PORT` | `7000` | FRP 客户端连接端口 |
| `VHOST_HTTP_PORT` | `8080` | FRP Vhost 端口（内部） |
| `AUTH_TOKEN` | 自动生成 | 认证 Token |

**示例**：

```bash
# 单个域名
export DOMAINS="app.example.com"
export EMAIL="admin@example.com"
export AUTH_TOKEN="my_secure_token"
sudo ./install-caddy-frps.sh

# 多个域名（逗号分隔）
export DOMAINS="app.example.com,api.example.com,admin.example.com"
export EMAIL="admin@example.com"
sudo ./install-caddy-frps.sh

# 多个域名（空格分隔）
export DOMAINS="app.example.com api.example.com admin.example.com"
export EMAIL="admin@example.com"
sudo ./install-caddy-frps.sh
```

### 配置文件位置

- **FRP 服务端配置**：`/etc/frp/frps.toml`
- **FRP 客户端配置**：`/etc/frp/frpc.toml`
- **Caddy 配置**：`/etc/caddy/Caddyfile`
- **FRP 日志**：`/var/log/frp/`
- **Caddy 日志**：`/var/log/caddy/`

### 常用命令

```bash
# FRP 服务端
systemctl status frps      # 查看状态
systemctl restart frps     # 重启服务
journalctl -u frps -f      # 查看日志

# FRP 客户端
systemctl status frpc      # 查看状态
systemctl restart frpc     # 重启服务
journalctl -u frpc -f      # 查看日志

# Caddy
systemctl status caddy     # 查看状态
systemctl restart caddy    # 重启服务
journalctl -u caddy -f     # 查看日志
caddy reload --config /etc/caddy/Caddyfile  # 重载配置
```

## 📝 配置示例

### 多服务穿透

编辑 `/etc/frp/frpc.toml`：

```toml
# Web 应用
[[proxies]]
name = "web-app"
type = "http"
localIP = "127.0.0.1"
localPort = 3000
customDomains = ["app.example.com"]

# API 服务
[[proxies]]
name = "api"
type = "http"
localIP = "127.0.0.1"
localPort = 8080
customDomains = ["api.example.com"]

# SSH 穿透
[[proxies]]
name = "ssh"
type = "tcp"
localIP = "127.0.0.1"
localPort = 22
remotePort = 6000
```

### Caddy 多域名配置

编辑 `/etc/caddy/Caddyfile`：

```
app.example.com {
    reverse_proxy localhost:8080 {
        header_up Host {host}
    }
}

api.example.com {
    reverse_proxy localhost:8080 {
        header_up Host {host}
    }
}
```

## ❓ 常见问题

### 1. 如何选择使用哪种模式？

- **纯 FRP**：适合不需要 HTTPS 或使用自签名证书的场景
- **Caddy + FRP**：适合需要自动 HTTPS 证书管理的场景

### 2. 域名解析如何配置？

将域名的 A 记录指向 VPS 的公网 IP：

```
app.example.com  →  A  →  1.2.3.4
```

### 3. 如何查看生成的 Token？

```bash
cat /etc/frp/token.txt
```

### 4. 系统中已有 FRP 服务怎么办？

使用 `SERVICE_NAME` 环境变量自定义服务名，避免冲突：

```bash
# 服务端（使用自定义服务名）
export SERVICE_NAME="frps-new"
export AUTH_TOKEN="my_token"
sudo ./install-frps.sh

# 客户端（使用自定义服务名）
export SERVICE_NAME="frpc-app1"
export SERVER_ADDR="1.2.3.4"
export AUTH_TOKEN="my_token"
export CUSTOM_DOMAIN="app.example.com"
sudo ./install-frpc.sh

# 管理自定义服务
systemctl status frps-new
systemctl status frpc-app1
journalctl -u frps-new -f
journalctl -u frpc-app1 -f
```

脚本会检测服务是否已存在，如果存在会提示是否覆盖。

### 5. 如何添加多个客户端？

每个客户端使用相同的 `SERVER_ADDR` 和 `AUTH_TOKEN`，但使用不同的 `PROXY_NAME` 和 `CUSTOM_DOMAIN`。

### 6. 防火墙端口没有自动开放怎么办？

手动开放端口：

```bash
# UFW
sudo ufw allow 7000/tcp
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp

# firewalld
sudo firewall-cmd --permanent --add-port=7000/tcp
sudo firewall-cmd --permanent --add-service=http
sudo firewall-cmd --permanent --add-service=https
sudo firewall-cmd --reload
```

### 7. Caddy 证书申请失败？

确保：
1. 域名解析正确指向 VPS
2. 80 和 443 端口未被占用
3. 防火墙已开放 80 和 443 端口

查看 Caddy 日志：
```bash
journalctl -u caddy -n 100
```

### 8. 如何更新 FRP 版本？

修改环境变量后重新运行安装脚本：

```bash
export FRP_VERSION="0.66.0"
sudo ./install-frps.sh
```

### 9. 如何卸载？

```bash
# 停止服务
sudo systemctl stop frps frpc caddy
sudo systemctl disable frps frpc caddy

# 删除文件
sudo rm -f /usr/local/bin/frps /usr/local/bin/frpc
sudo rm -rf /etc/frp
sudo rm -f /etc/systemd/system/frps.service
sudo rm -f /etc/systemd/system/frpc.service

# 卸载 Caddy（Debian/Ubuntu）
sudo apt remove caddy
```

## 📚 参考资料

- [FRP 官方文档](https://github.com/fatedier/frp)
- [Caddy 官方文档](https://caddyserver.com/docs/)
- [Let's Encrypt](https://letsencrypt.org/)

## 📄 许可证

MIT License

## 🤝 贡献

欢迎提交 Issue 和 Pull Request！
