🚀 详细步骤：VPS + Caddy + FRP HTTPS 穿透指南
阶段一：公网 VPS 配置（frps & Caddy）
本阶段目标：部署 FRP 服务端 (frps) 和 Caddy Web 服务器，并配置 Caddy 负责处理 HTTPS 证书和转发。

步骤 1.1：安装 FRP 服务端 (frps) 和 Caddy
Bash

# SSH 连接到您的 VPS

# 1. 下载并解压 FRP (请替换为最新的版本号)

# 这里使用 v0.65.0 (2025-09-25 最新版本)

wget https://github.com/fatedier/frp/releases/download/v0.65.0/frp_0.65.0_linux_amd64.tar.gz
tar -zxvf frp_0.65.0_linux_amd64.tar.gz
cd frp_0.65.0_linux_amd64/

# 2. 复制 frps 到系统路径并清理

sudo cp frps /usr/local/bin/
sudo mkdir /etc/frp
sudo cp frps.toml /etc/frp/

# 3. 安装 Caddy (以 Debian/Ubuntu 为例)

# Caddy 官方推荐使用其自己的 apt/yum 源安装

sudo apt install -y debian-keyring debian-archive-keyring apt-transport-https
curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | sudo gpg --dearmor -o /usr/share/keyrings/caddy-archive-keyring.gpg
curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' | sudo tee /etc/apt/sources.list.d/caddy-stable.list
sudo apt update
sudo apt install caddy
步骤 1.2：配置 FRP 服务端 (frps.toml)
我们将配置 frps 监听一个自定义端口（例如 7000）用于客户端连接，并关闭其 HTTP/HTTPS 虚拟主机端口，因为证书管理和 HTTPS 监听将交给 Caddy 处理。

编辑 /etc/frp/frps.toml：

Ini, TOML

# /etc/frp/frps.toml

bindPort = 7000 # frpc 客户端连接到此端口

# Vhost 相关的配置我们在此处保持关闭或不设置，让 Caddy 处理公网流量

authenticationMethod = "token"
token = "YOUR_SECURE_TOKEN_HERE" # 替换为你的安全口令

# 启用仪表板（可选，用于监控）

# dashboard = { addr = "0.0.0.0", port = 7500, user = "admin", password = "admin_password" }

步骤 1.3：配置 Caddy
Caddy 将监听标准的 HTTPS 端口 443，自动获取证书，并将流量反向代理到 frps 运行的内网穿透端口（例如 8080）。

编辑 /etc/caddy/Caddyfile：

Code snippet

# /etc/caddy/Caddyfile

# 替换为您的实际域名

app.yourdomain.com { # Caddy 会自动为您处理 HTTPS 证书 (Let's Encrypt)

    # 将所有流量反向代理到 frps 准备的“隧道”端口。
    # 我们约定 frps 监听 8080 端口来接收 Caddy 的转发流量
    reverse_proxy 127.0.0.1:8080 {
        # 必须设置 Host 头，frpc/frps 才能知道将流量转发给哪个内网客户端
        header_up Host {host}

        # 可选：如果你在内网服务中需要客户端真实 IP
        header_up X-Forwarded-For {remote_host}
    }

    # 日志配置 (可选)
    log {
        output file /var/log/caddy/app.log
        format console
    }

}

# Caddy 还会自动监听 80 端口，并强制将 HTTP 重定向到 HTTPS。

步骤 1.4：配置 FRP/Caddy 的转发端口约定
由于 Caddy 要将流量转发给 frps，我们需要在 frps 上新增一个监听端口来接收 Caddy 的转发流量。

注意： FRP 官方的 Vhost 端口（vhost_http_port）默认是 80，我们不能使用 80，因为 80 和 443 现在都被 Caddy 占用了。我们约定使用本地的 8080 端口。

修改 /etc/frp/frps.toml，添加如下配置：

Ini, TOML

# /etc/frp/frps.toml (在原有基础上新增)

...

# 新增一个 Vhost HTTP 端口，用于接收 Caddy 转发过来的 HTTP/S 流量。

# Caddy 将会把 app.yourdomain.com 的流量转发到这个端口。

vhostHttpPort = 8080
步骤 1.5：启动服务
Bash

# 启动 frps

sudo systemctl enable frps
sudo systemctl start frps

# 启动 Caddy

sudo systemctl enable caddy
sudo systemctl start caddy

# 检查状态

sudo systemctl status frps
sudo systemctl status caddy
注意： Caddy 启动时可能会尝试获取证书，如果您的域名解析（A 记录）还没有生效，Caddy 可能会失败，请确保域名解析正确。

阶段二：内网机器配置（frpc）
本阶段目标：配置内网客户端 (frpc) 连接到 VPS 上的 frps，并告知 frps 如何处理特定域名的流量。

步骤 2.1：安装 FRP 客户端 (frpc)
在您的内网机器上：

Bash

# 1. 下载并解压 FRP (请替换为最新的版本号)

# 这里使用 v0.65.0 (2025-09-25 最新版本)，与 frps 版本保持一致

wget https://github.com/fatedier/frp/releases/download/v0.65.0/frp_0.65.0_linux_amd64.tar.gz
tar -zxvf frp_0.65.0_linux_amd64.tar.gz
cd frp_0.65.0_linux_amd64/

# 2. 复制 frpc 到系统路径并清理

sudo cp frpc /usr/local/bin/
sudo mkdir /etc/frp
sudo cp frpc.toml /etc/frp/
步骤 2.2：配置 FRP 客户端 (frpc.toml)
这个配置文件将告诉 frpc 去连接哪个 frps，以及它要穿透哪个服务。

编辑 /etc/frp/frpc.toml：

Ini, TOML

# /etc/frp/frpc.toml

serverAddr = "YOUR_VPS_PUBLIC_IP" # 替换为你的 VPS 公网 IP 或域名
serverPort = 7000 # 对应 frps.toml 中的 bindPort

auth {
token = "YOUR_SECURE_TOKEN_HERE" # 对应 frps.toml 中的 token
}

[[proxies]]
name = "my-springboot-app" # 代理名称，可自定义
type = "http" # 虽然我们最终是 HTTPS，但 frps 接收到的是 Caddy 转发过来的“解密后”的 HTTP 流量，所以这里使用 http
localIP = "127.0.0.1"
localPort = 8080 # 替换为您的内网服务（Spring Boot/Nginx）实际监听的端口

[proxies.proxy_extension]

# 必须设置这个 vhost 域名，frps 才能识别并转发

hostHeaderRewrite = "app.yourdomain.com"
步骤 2.3：启动客户端
Bash

# 启动 frpc

sudo systemctl enable frpc
sudo systemctl start frpc

# 检查状态

sudo systemctl status frpc
